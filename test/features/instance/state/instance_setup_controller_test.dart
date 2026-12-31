import 'dart:async';

import 'package:cerberus_ui/core/config/app_config.dart';
import 'package:cerberus_ui/core/config/device_settings.dart';
import 'package:cerberus_ui/core/config/instance_address.dart';
import 'package:cerberus_ui/core/config/instance_config.dart';
import 'package:cerberus_ui/core/result/result.dart';
import 'package:cerberus_ui/core/session/session_controller.dart';
import 'package:cerberus_ui/core/session/session_notice.dart';
import 'package:cerberus_ui/core/session/session_state.dart';
import 'package:cerberus_ui/core/storage/preferences_store.dart';
import 'package:cerberus_ui/core/storage/secure_store.dart';
import 'package:cerberus_ui/features/instance/data/api_instance_repository.dart';
import 'package:cerberus_ui/features/instance/data/instance_repository.dart';
import 'package:cerberus_ui/features/instance/state/instance_setup_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/adopted_instance.dart';
import '../../../support/fake_instance_repository.dart';
import '../../../support/health_payloads.dart';
import '../../../support/leak_recorder.dart';

const _token = 'TOKEN-MARKER';
const _first = 'https://first.example';
const _second = 'https://second.example';

InstanceAddress _address(String input) =>
    InstanceAddress.parse(input, allowPlainHttp: true).address!;

/// A container running UC-01 through the real instance configuration and the
/// real session, over the leak recorder's stores. The readiness checks are
/// answered by [repository], or through the recorder's transport by the real
/// one when none is given. [adopted] is the instance adopted on an earlier
/// run, and [buildAddress] the one the build names.
ProviderContainer _container(
  LeakRecorder leaks, {
  InstanceRepository? repository,
  String buildAddress = '',
  bool allowPlainHttp = false,
  String? adopted,
  bool isWeb = false,
}) {
  final container = ProviderContainer(
    overrides: [
      appConfigProvider.overrideWithValue(
        AppConfig(apiBaseUrl: buildAddress, allowPlainHttp: allowPlainHttp),
      ),
      isWebProvider.overrideWithValue(isWeb),
      secureStoreProvider.overrideWithValue(leaks.secureStore),
      preferencesStoreProvider.overrideWithValue(leaks.preferences),
      instanceRepositoryProvider.overrideWithValue(
        repository ??
            ApiInstanceRepository(
              clientFor: (address) =>
                  probeClientFor(address)..httpClientAdapter = leaks.adapter,
              delete: () async {},
            ),
      ),
      if (adopted != null) adoptedInstance(adopted),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

InstanceSetupController _setup(ProviderContainer container) =>
    container.read(instanceSetupProvider.notifier);

InstanceSetupState _state(ProviderContainer container) =>
    container.read(instanceSetupProvider);

String? _adopted(ProviderContainer container) =>
    container.read(instanceConfigProvider)?.toString();

Future<void> _signIn(ProviderContainer container) => container
    .read(sessionProvider.notifier)
    .establish(token: _token, accountId: 'acct-1');

void main() {
  group('InstanceSetupController — main flow', () {
    test('Given a new application '
        'When nothing has been entered '
        'Then setup waits for the user and holds no start', () {
      final container = _container(
        LeakRecorder(),
        repository: FakeInstanceRepository(),
      );

      expect(_state(container), const InstanceSetupIdle());
      expect(_state(container).holdsStart, isFalse);
    });

    test('Given no instance and a ready one at the address entered '
        'When the address is submitted '
        'Then its readiness is checked, it is adopted, and it is kept in '
        'preferences (UC-01 steps 3–6)', () async {
      final leaks = LeakRecorder();
      final repository = FakeInstanceRepository();
      final container = _container(leaks, repository: repository);

      await _setup(container).submit(' $_first/ ');

      expect(repository.checked, [_address(_first)]);
      expect(_adopted(container), _first);
      expect(leaks.preferences.writes, [
        'cerberus.config.instanceAddress=$_first',
      ]);
      expect(_state(container), InstanceSetupAdopted(_address(_first)));
      expect((_state(container) as InstanceSetupAdopted).kept, isTrue);
    });

    test('Given an address whose readiness has not been answered yet '
        'When it is submitted '
        'Then setup is checking it, nothing is adopted, and no start is '
        'held: the user is on the setup screen', () async {
      final repository = FakeInstanceRepository()
        ..pendingReadiness = Completer();
      final container = _container(LeakRecorder(), repository: repository);

      final submitting = _setup(container).submit(_first);

      expect(
        _state(container),
        InstanceSetupChecking(_address(_first), atStart: false),
      );
      expect(_state(container).holdsStart, isFalse);
      expect(_adopted(container), isNull);

      repository.pendingReadiness!.complete(const Success(null));
      await submitting;
      expect(_adopted(container), _first);
    });

    test('Given a check that is still running '
        'When another address is submitted '
        'Then it is ignored: one check at a time', () async {
      final repository = FakeInstanceRepository()
        ..pendingReadiness = Completer();
      final container = _container(LeakRecorder(), repository: repository);
      final submitting = _setup(container).submit(_first);

      await _setup(container).submit(_second);

      expect(repository.checked, [_address(_first)]);
      repository.pendingReadiness!.complete(const Success(null));
      await submitting;
      expect(_adopted(container), _first);
    });

    test('Given a debug build, which allows plain HTTP '
        'When an http address is submitted '
        'Then it is checked and adopted like any other (FR-CF-02)', () async {
      final repository = FakeInstanceRepository();
      final container = _container(
        LeakRecorder(),
        repository: repository,
        allowPlainHttp: true,
      );

      await _setup(container).submit('http://localhost:5000');

      expect(_adopted(container), 'http://localhost:5000');
    });

    test('Given a stored session token and an address being adopted '
        'When the flow runs through the real repository '
        'Then the readiness request carries no token, and the token '
        'reaches no request, preference or log line (UC-01 leak rule, '
        'FR-PV-04)', () async {
      final leaks = LeakRecorder();
      leaks.secureStore.values[SecureKey.sessionToken] = _token;
      leaks.adapter.on('GET', readyPath, instanceReady());
      final container = _container(leaks, buildAddress: _first);

      await _setup(container).checkBuildDefault();

      expect(_adopted(container), _first);
      final request = leaks.adapter.requests.single;
      expect('${request.uri}', '$_first/health/ready');
      expect(request.headers.keys, isNot(contains('Authorization')));
      leaks.expectNoLeak(_token);
      expect(leaks.preferences.writes, [
        'cerberus.config.instanceAddress=$_first',
      ]);
      expect(leaks.secureStore.writes, isEmpty);
      expect(leaks.logLines.join('\n'), isNot(contains('first.example')));
    });

    test('Given an adopted address '
        'When the screen has moved on '
        'Then setup waits for the user again', () async {
      final container = _container(
        LeakRecorder(),
        repository: FakeInstanceRepository(),
      );
      await _setup(container).submit(_first);

      _setup(container).done();

      expect(_state(container), const InstanceSetupIdle());
      expect(_adopted(container), _first);
    });

    test('Given preference storage that cannot be written '
        'When a ready address is submitted '
        'Then it is adopted for this run and setup says it was not '
        'kept', () async {
      final leaks = LeakRecorder();
      leaks.preferences.writeFailure = Exception('PATH-MARKER');
      final container = _container(leaks, repository: FakeInstanceRepository());

      await _setup(container).submit(_first);

      expect(_adopted(container), _first);
      expect(
        _state(container),
        isA<InstanceSetupAdopted>().having((s) => s.kept, 'kept', isFalse),
      );
    });
  });

  group('InstanceSetupController — an address that is refused (AF-01)', () {
    test('Given a release build '
        'When an address that is not a well-formed HTTPS URL is submitted '
        'Then it is refused with what is wrong with it, and no request is '
        'attempted (UC-01 AF-01)', () async {
      const refused = <String, InstanceAddressProblem>{
        '': InstanceAddressProblem.malformed,
        'vault.example': InstanceAddressProblem.malformed,
        'https://': InstanceAddressProblem.malformed,
        'http://vault.example': InstanceAddressProblem.plainHttpNotAllowed,
        'ftp://vault.example': InstanceAddressProblem.unsupportedScheme,
        'https://vault.example/?tenant=1':
            InstanceAddressProblem.unexpectedParts,
        'https://owner:secret@vault.example':
            InstanceAddressProblem.unexpectedParts,
      };

      for (final MapEntry(key: input, value: problem) in refused.entries) {
        final leaks = LeakRecorder();
        final repository = FakeInstanceRepository();
        final container = _container(leaks, repository: repository);

        await _setup(container).submit(input);

        expect(_state(container), InstanceSetupInvalid(problem), reason: input);
        expect(repository.checked, isEmpty, reason: input);
        expect(_adopted(container), isNull, reason: input);
        expect(leaks.preferences.writes, isEmpty, reason: input);
      }
    });

    test('Given a refused address '
        'When the user edits the field '
        'Then the refusal is cleared', () async {
      final container = _container(
        LeakRecorder(),
        repository: FakeInstanceRepository(),
      );
      await _setup(container).submit('vault.example');

      _setup(container).edited();

      expect(_state(container), const InstanceSetupIdle());
    });
  });

  group('InstanceSetupController — an instance that is not ready', () {
    test('Given an instance that cannot be reached '
        'When its address is submitted '
        'Then setup reports it unreachable and adopts nothing '
        '(UC-01 AF-02)', () async {
      final leaks = LeakRecorder();
      final container = _container(
        leaks,
        repository: FakeInstanceRepository(instanceUnreachable),
      );

      await _setup(container).submit(_first);

      expect(
        _state(container),
        InstanceSetupFailed(_address(_first), InstanceSetupFailure.unreachable),
      );
      expect(_adopted(container), isNull);
      expect(leaks.preferences.writes, isEmpty);
    });

    test('Given an instance reported unreachable '
        'When the user retries and it is now ready '
        'Then the same address is checked again and adopted '
        '(UC-01 AF-02)', () async {
      final repository = FakeInstanceRepository(instanceUnreachable);
      final container = _container(LeakRecorder(), repository: repository);
      await _setup(container).submit(_first);
      repository.readiness = const Success(null);

      await _setup(container).retry();

      expect(repository.checked, [_address(_first), _address(_first)]);
      expect(_adopted(container), _first);
    });

    test('Given an instance that answers but is not ready '
        'When its address is submitted '
        'Then setup reports it unavailable and adopts nothing '
        '(UC-01 AF-03)', () async {
      final leaks = LeakRecorder();
      final container = _container(
        leaks,
        repository: FakeInstanceRepository(instanceNotReady),
      );

      await _setup(container).submit(_first);

      expect(
        _state(container),
        InstanceSetupFailed(_address(_first), InstanceSetupFailure.notReady),
      );
      expect(_adopted(container), isNull);
      expect(leaks.preferences.writes, isEmpty);
    });

    test(
      'Given a reported failure '
      'When the user edits the field '
      'Then the report is cleared, and a retry has nothing to retry',
      () async {
        final repository = FakeInstanceRepository(instanceNotReady);
        final container = _container(LeakRecorder(), repository: repository);
        await _setup(container).submit(_first);

        _setup(container).edited();
        await _setup(container).retry();

        expect(_state(container), const InstanceSetupIdle());
        expect(repository.checked, hasLength(1));
      },
    );
  });

  group('InstanceSetupController — the build\'s address (AF-04)', () {
    test('Given a build-time address that is ready '
        'When the application starts '
        'Then the start is held while it is checked, and it is adopted and '
        'kept without the user entering anything (UC-01 AF-04)', () async {
      final leaks = LeakRecorder();
      final repository = FakeInstanceRepository()
        ..pendingReadiness = Completer();
      final container = _container(
        leaks,
        repository: repository,
        buildAddress: _first,
      );

      final starting = _setup(container).checkBuildDefault();

      expect(
        _state(container),
        InstanceSetupChecking(_address(_first), atStart: true),
      );
      expect(_state(container).holdsStart, isTrue);
      expect(_adopted(container), isNull);

      repository.pendingReadiness!.complete(const Success(null));
      await starting;

      expect(repository.checked, [_address(_first)]);
      expect(_adopted(container), _first);
      expect(leaks.preferences.writes, [
        'cerberus.config.instanceAddress=$_first',
      ]);
      expect(_state(container), const InstanceSetupIdle());
    });

    test('Given a build-time address that is ready '
        'When it is adopted at start '
        'Then what follows the start begins before the hold is released, '
        'so nothing is shown in between (UC-01 AF-04, UC-05)', () async {
      final container = _container(
        LeakRecorder(),
        repository: FakeInstanceRepository(),
        buildAddress: _first,
      );
      final seen = <String>[];

      await _setup(container).checkBuildDefault(
        whenAdopted: () => seen.add(
          '${_adopted(container)} held=${_state(container).holdsStart}',
        ),
      );

      expect(seen, ['$_first held=true']);
      expect(_state(container).holdsStart, isFalse);
    });

    test('Given a build-time address that cannot be reached '
        'When the application starts '
        'Then nothing is adopted and setup holds that address with the '
        'unreachable report, for the setup screen to present '
        '(UC-01 AF-04, AF-02)', () async {
      final leaks = LeakRecorder();
      final container = _container(
        leaks,
        repository: FakeInstanceRepository(instanceUnreachable),
        buildAddress: _first,
      );
      var followed = false;

      await _setup(container)
          .checkBuildDefault(whenAdopted: () => followed = true);

      expect(
        _state(container),
        InstanceSetupFailed(_address(_first), InstanceSetupFailure.unreachable),
      );
      expect(_state(container).holdsStart, isFalse);
      expect(_adopted(container), isNull);
      expect(leaks.preferences.writes, isEmpty);
      expect(followed, isFalse);
    });

    test('Given a build-time address that answers but is not ready '
        'When the application starts '
        'Then nothing is adopted and setup holds that address with the '
        'unavailable report (UC-01 AF-04, AF-03)', () async {
      final container = _container(
        LeakRecorder(),
        repository: FakeInstanceRepository(instanceNotReady),
        buildAddress: _first,
      );

      await _setup(container).checkBuildDefault();

      expect(
        _state(container),
        InstanceSetupFailed(_address(_first), InstanceSetupFailure.notReady),
      );
      expect(_adopted(container), isNull);
    });

    test('Given a build-time address that failed its check at start, and a '
        'stored session token '
        'When the user retries and it is ready '
        'Then it is adopted and the start goes on from where it stopped, '
        'with the stored session untouched (UC-01 AF-04)', () async {
      final leaks = LeakRecorder();
      leaks.secureStore.values[SecureKey.sessionToken] = _token;
      final repository = FakeInstanceRepository(instanceUnreachable);
      final container = _container(
        leaks,
        repository: repository,
        buildAddress: _first,
      );
      var followed = 0;
      await _setup(container).checkBuildDefault(whenAdopted: () => followed++);
      repository.readiness = const Success(null);

      await _setup(container).retry();

      expect(_adopted(container), _first);
      expect(followed, 1);
      expect(leaks.secureStore.values[SecureKey.sessionToken], _token);
      expect(_state(container), InstanceSetupAdopted(_address(_first)));
    });

    test('Given a build-time address that failed its check at start, and a '
        'stored session token '
        'When the user enters another address instead '
        'Then the token is deleted before that instance is adopted: it was '
        'issued by another one, and the start does not go on with it '
        '(FR-PV-04)', () async {
      final leaks = LeakRecorder();
      leaks.secureStore.values[SecureKey.sessionToken] = _token;
      final repository = FakeInstanceRepository(instanceUnreachable);
      final container = _container(
        leaks,
        repository: repository,
        buildAddress: _first,
      );
      var followed = 0;
      await _setup(container).checkBuildDefault(whenAdopted: () => followed++);
      repository.readiness = const Success(null);

      await _setup(container).submit(_second);

      expect(_adopted(container), _second);
      expect(leaks.secureStore.values, isEmpty);
      expect(followed, 0);
    });

    test('Given no build-time address '
        'When the application starts '
        'Then nothing is checked and setup waits for the user '
        '(UC-01 step 2)', () async {
      final repository = FakeInstanceRepository();
      final container = _container(LeakRecorder(), repository: repository);
      var followed = false;

      await _setup(container)
          .checkBuildDefault(whenAdopted: () => followed = true);

      expect(repository.checked, isEmpty);
      expect(_state(container), const InstanceSetupIdle());
      expect(followed, isFalse);
    });

    test('Given an instance adopted on an earlier run '
        'When the build-time address would be checked '
        'Then it is not: the adopted instance stands, unchecked and '
        'unchanged', () async {
      final leaks = LeakRecorder();
      final repository = FakeInstanceRepository(instanceUnreachable);
      final container = _container(
        leaks,
        repository: repository,
        buildAddress: _first,
        adopted: _second,
      );

      await _setup(container).checkBuildDefault();

      expect(repository.checked, isEmpty);
      expect(_adopted(container), _second);
      expect(_state(container), const InstanceSetupIdle());
      expect(leaks.preferences.writes, isEmpty);
    });

    test('Given a ready build-time address and preference storage that '
        'cannot be written '
        'When the application starts '
        'Then the address is adopted for this run all the same: the build '
        'names it again at the next start', () async {
      final leaks = LeakRecorder();
      leaks.preferences.writeFailure = Exception('unwritable');
      final container = _container(
        leaks,
        repository: FakeInstanceRepository(),
        buildAddress: _first,
      );
      var followed = false;

      await _setup(container)
          .checkBuildDefault(whenAdopted: () => followed = true);

      expect(_adopted(container), _first);
      expect(followed, isTrue);
      expect(_state(container), const InstanceSetupIdle());
    });
  });

  group('InstanceSetupController — changing the instance (AF-06)', () {
    test('Given an adopted instance and a session '
        'When a different, ready address is submitted '
        'Then setup asks for confirmation, and until it is given nothing '
        'has changed (UC-01 AF-06)', () async {
      final leaks = LeakRecorder();
      final repository = FakeInstanceRepository();
      final container = _container(
        leaks,
        repository: repository,
        adopted: _first,
      );
      await _signIn(container);

      await _setup(container).submit(_second);

      expect(repository.checked, [_address(_second)]);
      expect(
        _state(container),
        InstanceSetupConfirmingChange(_address(_second)),
      );
      expect(_adopted(container), _first);
      expect(container.read(sessionProvider), isA<SignedIn>());
      expect(leaks.secureStore.values[SecureKey.sessionToken], _token);
      expect(repository.removals, 0);
      expect(leaks.preferences.writes, isEmpty);
    });

    test('Given a change of instance awaiting confirmation on a desktop or '
        'Android device '
        'When the user confirms '
        'Then the user is signed out, the device\'s vault copy is removed, '
        'and the new instance is adopted and kept (UC-01 AF-06)', () async {
      final leaks = LeakRecorder();
      final repository = FakeInstanceRepository();
      final container = _container(
        leaks,
        repository: repository,
        adopted: _first,
      );
      await _signIn(container);
      await _setup(container).submit(_second);

      await _setup(container).confirmChange();

      expect(container.read(sessionProvider), const SignedOut());
      expect(leaks.secureStore.values, isEmpty);
      expect(repository.removals, 1);
      expect(_adopted(container), _second);
      expect(leaks.preferences.writes, [
        'cerberus.config.instanceAddress=$_second',
      ]);
      expect(_state(container), InstanceSetupAdopted(_address(_second)));
      // The user asked for this: sign-in is not told the session "ended".
      expect(container.read(sessionNoticeProvider), isEmpty);
    });

    test('Given a change of instance awaiting confirmation on the web '
        'When the user confirms '
        'Then the user is signed out and the new instance adopted; there '
        'is no vault copy to remove (UC-01 AF-06)', () async {
      final repository = FakeInstanceRepository();
      final container = _container(
        LeakRecorder(),
        repository: repository,
        adopted: _first,
        isWeb: true,
      );
      await _signIn(container);
      await _setup(container).submit(_second);

      await _setup(container).confirmChange();

      expect(container.read(sessionProvider), const SignedOut());
      expect(repository.removals, 0);
      expect(_adopted(container), _second);
    });

    test('Given a change of instance awaiting confirmation '
        'When the user declines '
        'Then nothing changes: the instance, the session and the vault '
        'copy stay (UC-01 AF-06)', () async {
      final leaks = LeakRecorder();
      final repository = FakeInstanceRepository();
      final container = _container(
        leaks,
        repository: repository,
        adopted: _first,
      );
      await _signIn(container);
      await _setup(container).submit(_second);

      _setup(container).cancelChange();

      expect(_state(container), const InstanceSetupIdle());
      expect(_adopted(container), _first);
      expect(container.read(sessionProvider), isA<SignedIn>());
      expect(repository.removals, 0);
      expect(leaks.preferences.writes, isEmpty);
    });

    test('Given an adopted instance '
        'When a different address is submitted that is refused, unreachable '
        'or not ready '
        'Then the same checks apply and the adopted instance stands '
        '(UC-01 AF-06)', () async {
      final repository = FakeInstanceRepository(instanceUnreachable);
      final container = _container(
        LeakRecorder(),
        repository: repository,
        adopted: _first,
      );

      await _setup(container).submit('second.example');
      expect(
        _state(container),
        const InstanceSetupInvalid(InstanceAddressProblem.malformed),
      );

      await _setup(container).submit(_second);
      expect(
        _state(container),
        InstanceSetupFailed(
          _address(_second),
          InstanceSetupFailure.unreachable,
        ),
      );

      repository.readiness = instanceNotReady;
      await _setup(container).submit(_second);
      expect(
        _state(container),
        InstanceSetupFailed(_address(_second), InstanceSetupFailure.notReady),
      );

      expect(_adopted(container), _first);
      expect(repository.removals, 0);
    });

    test('Given a confirmed change of instance '
        'When the device\'s vault copy cannot be removed '
        'Then the new instance is not adopted: the copy belongs to the '
        'previous one, which stands (UC-01 AF-06)', () async {
      final leaks = LeakRecorder();
      final repository = FakeInstanceRepository()..removeFails = true;
      final container = _container(
        leaks,
        repository: repository,
        adopted: _first,
      );
      await _setup(container).submit(_second);

      await _setup(container).confirmChange();

      expect(
        _state(container),
        InstanceSetupFailed(
          _address(_second),
          InstanceSetupFailure.vaultNotRemoved,
        ),
      );
      expect(_adopted(container), _first);
      expect(leaks.preferences.writes, isEmpty);
    });

    test('Given an adopted instance and a session '
        'When the same address is submitted again '
        'Then it is adopted without a question, and the session and the '
        'vault copy stay: the instance did not change', () async {
      final leaks = LeakRecorder();
      final repository = FakeInstanceRepository();
      final container = _container(
        leaks,
        repository: repository,
        adopted: _first,
      );
      await _signIn(container);

      await _setup(container).submit('$_first/');

      expect(_state(container), InstanceSetupAdopted(_address(_first)));
      expect(container.read(sessionProvider), isA<SignedIn>());
      expect(leaks.secureStore.values[SecureKey.sessionToken], _token);
      expect(repository.removals, 0);
    });

    test('Given an adopted instance, no session, and secure storage that '
        'is unavailable '
        'When a change of instance is confirmed '
        'Then there was no session to end, so sign-in is told nothing '
        'about one', () async {
      final leaks = LeakRecorder();
      leaks.secureStore.failure = const SecureStoreUnavailableException('x');
      final container = _container(
        leaks,
        repository: FakeInstanceRepository(),
        adopted: _first,
      );
      await _setup(container).submit(_second);

      await _setup(container).confirmChange();

      expect(_adopted(container), _second);
      expect(container.read(sessionNoticeProvider), isEmpty);
    });

    test('Given no change awaiting confirmation '
        'When a change is confirmed or declined '
        'Then nothing happens', () async {
      final repository = FakeInstanceRepository();
      final container = _container(
        LeakRecorder(),
        repository: repository,
        adopted: _first,
      );

      await _setup(container).confirmChange();
      _setup(container).cancelChange();

      expect(_state(container), const InstanceSetupIdle());
      expect(_adopted(container), _first);
      expect(repository.removals, 0);
    });
  });
}
