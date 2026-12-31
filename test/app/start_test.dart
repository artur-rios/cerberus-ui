import 'dart:async';

import 'package:cerberus_ui/app/start.dart';
import 'package:cerberus_ui/core/config/app_config.dart';
import 'package:cerberus_ui/core/config/device_settings.dart';
import 'package:cerberus_ui/core/config/instance_config.dart';
import 'package:cerberus_ui/core/result/result.dart';
import 'package:cerberus_ui/core/session/session_controller.dart';
import 'package:cerberus_ui/core/session/session_state.dart';
import 'package:cerberus_ui/core/storage/preferences_store.dart';
import 'package:cerberus_ui/core/storage/secure_store.dart';
import 'package:cerberus_ui/features/instance/data/instance_repository.dart';
import 'package:cerberus_ui/features/instance/state/instance_setup_controller.dart';
import 'package:cerberus_ui/features/session/data/session_repository.dart';
import 'package:cerberus_ui/features/session/state/session_restore_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/adopted_instance.dart';
import '../support/fake_instance_repository.dart';
import '../support/fake_session_repository.dart';
import '../support/recording_stores.dart';

const _built = 'https://built.example';

/// A container at the point `main` reaches once the stores have been read.
/// [token] is what secure storage holds, [buildAddress] what the build names
/// and [adopted] the instance adopted on an earlier run.
ProviderContainer _container({
  required FakeInstanceRepository instances,
  required FakeSessionRepository sessions,
  String buildAddress = '',
  String? adopted,
  String? token,
  bool isWeb = false,
  PreferencesStore? preferences,
}) {
  final secureStore = RecordingSecureStore();
  if (token != null) secureStore.values[SecureKey.sessionToken] = token;
  final container = ProviderContainer(
    overrides: [
      appConfigProvider.overrideWithValue(
        AppConfig(apiBaseUrl: buildAddress, allowPlainHttp: false),
      ),
      isWebProvider.overrideWithValue(isWeb),
      secureStoreProvider.overrideWithValue(secureStore),
      preferencesStoreProvider.overrideWithValue(
        preferences ?? RecordingPreferencesStore(),
      ),
      instanceRepositoryProvider.overrideWithValue(instances),
      sessionRepositoryProvider.overrideWithValue(sessions),
      if (adopted != null) adoptedInstance(adopted),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

bool _held(ProviderContainer container) =>
    container.read(instanceSetupProvider).holdsStart ||
    container.read(sessionRestoreProvider).holdsStart;

/// Lets everything already scheduled run.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('beginStart', () {
    test('Given an instance adopted on an earlier run and a stored session '
        'When the application starts '
        'Then the session is verified, and the instance is not checked '
        'again (UC-05 step 1)', () async {
      final instances = FakeInstanceRepository(instanceUnreachable);
      final sessions = FakeSessionRepository()
        ..nextVerification = const Success(SessionVerification.protectionFound);
      final container = _container(
        instances: instances,
        sessions: sessions,
        buildAddress: _built,
        adopted: 'https://chosen.example',
        token: 'stored-token',
      );

      beginStart(container);
      await _settle();

      expect(instances.checked, isEmpty);
      expect(sessions.verifications, 1);
      expect(container.read(sessionProvider), isA<SignedIn>());
      expect(
        container.read(instanceConfigProvider).toString(),
        'https://chosen.example',
      );
    });

    test('Given no adopted instance, a ready build-time address and a '
        'stored session '
        'When the application starts '
        'Then the address is checked and adopted, the session is verified '
        'against it, and the start is held without a gap from the first '
        'check to the last answer (UC-01 AF-04, UC-05 step 2)', () async {
      final instances = FakeInstanceRepository()
        ..pendingReadiness = Completer();
      final sessions = FakeSessionRepository()
        ..pendingVerification = Completer();
      final container = _container(
        instances: instances,
        sessions: sessions,
        buildAddress: _built,
        token: 'stored-token',
      );
      final held = <bool>[];
      void record() => held.add(_held(container));
      container
        ..listen(instanceSetupProvider, (_, _) => record())
        ..listen(sessionRestoreProvider, (_, _) => record())
        ..listen(instanceConfigProvider, (_, _) => record());

      beginStart(container);
      expect(_held(container), isTrue);
      expect(sessions.verifications, 0);

      instances.pendingReadiness!.complete(const Success(null));
      await _settle();

      expect(container.read(instanceConfigProvider).toString(), _built);
      expect(sessions.verifications, 1);
      expect(_held(container), isTrue);
      expect(held, isNotEmpty);
      expect(held, everyElement(isTrue));

      sessions.pendingVerification!.complete(
        const Success(SessionVerification.protectionFound),
      );
      await _settle();

      expect(_held(container), isFalse);
      expect(container.read(sessionProvider), isA<SignedIn>());
    });

    test('Given no adopted instance and a build-time address that cannot '
        'be reached '
        'When the application starts '
        'Then nothing is adopted, the stored session is sent nowhere, and '
        'the start is released for setup (UC-01 AF-04, AF-02)', () async {
      final instances = FakeInstanceRepository(instanceUnreachable);
      final sessions = FakeSessionRepository();
      final container = _container(
        instances: instances,
        sessions: sessions,
        buildAddress: _built,
        token: 'stored-token',
      );

      beginStart(container);
      await _settle();

      expect(container.read(instanceConfigProvider), isNull);
      expect(sessions.verifications, 0);
      expect(_held(container), isFalse);
      expect(container.read(instanceSetupProvider), isA<InstanceSetupFailed>());
    });

    test('Given no adopted instance and no build-time address '
        'When the application starts '
        'Then nothing is checked, verified or held: setup is next '
        '(UC-01 step 2)', () async {
      final instances = FakeInstanceRepository();
      final sessions = FakeSessionRepository();
      final container = _container(
        instances: instances,
        sessions: sessions,
        token: 'stored-token',
      );

      beginStart(container);
      await _settle();

      expect(instances.checked, isEmpty);
      expect(sessions.verifications, 0);
      expect(_held(container), isFalse);
      expect(container.read(instanceConfigProvider), isNull);
    });

    test('Given the web, an address adopted during a visit, and a build '
        'that names an address '
        'When the page is reloaded '
        'Then the adopted address is gone and the build-time address is '
        'checked and used again (UC-01 AF-05)', () async {
      final visit = _container(
        instances: FakeInstanceRepository(),
        sessions: FakeSessionRepository(),
        buildAddress: _built,
        isWeb: true,
        preferences: MemoryPreferencesStore(),
      );
      await visit.read(instanceConfigProvider.notifier).restore();
      beginStart(visit);
      await _settle();
      await visit
          .read(instanceSetupProvider.notifier)
          .submit('https://chosen.example');
      await visit.read(instanceSetupProvider.notifier).confirmChange();
      expect(
        visit.read(instanceConfigProvider).toString(),
        'https://chosen.example',
      );

      // A reload is a new process: new memory, and so a new, empty store.
      final instances = FakeInstanceRepository();
      final reloaded = _container(
        instances: instances,
        sessions: FakeSessionRepository(),
        buildAddress: _built,
        isWeb: true,
        preferences: MemoryPreferencesStore(),
      );
      await reloaded.read(instanceConfigProvider.notifier).restore();
      expect(reloaded.read(instanceConfigProvider), isNull);

      beginStart(reloaded);
      await _settle();

      expect(instances.checked.single.toString(), _built);
      expect(reloaded.read(instanceConfigProvider).toString(), _built);
    });

    test('Given the web, an address adopted during a visit, and a build '
        'that names no address '
        'When the page is reloaded '
        'Then the adopted address is gone and nothing is adopted: setup is '
        'shown again (UC-01 AF-05)', () async {
      final visit = _container(
        instances: FakeInstanceRepository(),
        sessions: FakeSessionRepository(),
        isWeb: true,
        preferences: MemoryPreferencesStore(),
      );
      await visit
          .read(instanceSetupProvider.notifier)
          .submit('https://chosen.example');
      expect(visit.read(instanceConfigProvider), isNotNull);

      final instances = FakeInstanceRepository();
      final reloaded = _container(
        instances: instances,
        sessions: FakeSessionRepository(),
        isWeb: true,
        preferences: MemoryPreferencesStore(),
      );
      await reloaded.read(instanceConfigProvider.notifier).restore();
      beginStart(reloaded);
      await _settle();

      expect(instances.checked, isEmpty);
      expect(reloaded.read(instanceConfigProvider), isNull);
      expect(_held(reloaded), isFalse);
    });
  });
}
