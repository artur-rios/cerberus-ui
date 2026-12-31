import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:cerberus_ui/app/router.dart';
import 'package:cerberus_ui/app/routes.dart';
import 'package:cerberus_ui/core/config/instance_config.dart';
import 'package:cerberus_ui/core/result/result.dart';
import 'package:cerberus_ui/core/session/session_controller.dart';
import 'package:cerberus_ui/core/session/session_state.dart';
import 'package:cerberus_ui/core/storage/preferences_store.dart';
import 'package:cerberus_ui/core/storage/secure_store.dart';
import 'package:cerberus_ui/features/instance/data/instance_repository.dart';
import 'package:cerberus_ui/features/instance/ui/instance_button.dart';
import 'package:cerberus_ui/features/instance/ui/instance_setup_screen.dart';
import 'package:cerberus_ui/features/instance/ui/instance_starting_screen.dart';
import 'package:cerberus_ui/features/session/ui/sign_in_screen.dart';
import 'package:cerberus_ui/shared/widgets/not_available_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_instance_repository.dart';
import '../../../support/notice.dart';
import '../../../support/pump_app.dart';
import '../../../support/recording_stores.dart';
import '../../../support/window.dart';

const _built = 'https://built.example';
const _chosen = 'https://chosen.example';
const _adopted = 'https://vault.example';

/// Starts the application as `main` starts it, with nothing adopted: at
/// setup, or checking the address the build names when [instance] is one.
Future<ProviderContainer> _start(
  WidgetTester tester,
  FakeInstanceRepository repository, {
  String instance = '',
  bool isWeb = false,
  PreferencesStore? preferences,
  SecureStore? secureStore,
  bool settle = true,
}) => pumpCerberusApp(
  tester,
  instance: instance,
  adopted: false,
  start: true,
  isWeb: isWeb,
  preferences: preferences,
  secureStore: secureStore,
  settle: settle,
  overrides: [instanceRepositoryProvider.overrideWithValue(repository)],
);

/// Pumps the application past setup, on [_adopted], and opens the setup
/// screen from sign-in, the way a user changes the instance later.
Future<ProviderContainer> _openFromSignIn(
  WidgetTester tester,
  FakeInstanceRepository repository, {
  bool isWeb = false,
  RecordingPreferencesStore? preferences,
  SecureStore? secureStore,
}) async {
  final container = await pumpCerberusApp(
    tester,
    isWeb: isWeb,
    preferences: preferences,
    secureStore: secureStore,
    overrides: [instanceRepositoryProvider.overrideWithValue(repository)],
  );
  await tester.tap(find.byKey(InstanceButton.button));
  await tester.pumpAndSettle();
  return container;
}

Future<void> _enter(WidgetTester tester, String address) async {
  await tester.enterText(find.byKey(InstanceSetupScreen.addressField), address);
  await tester.pump();
}

Future<void> _submit(WidgetTester tester, String address) async {
  await _enter(tester, address);
  await tester.tap(find.byKey(InstanceSetupScreen.submitButton));
  await tester.pumpAndSettle();
}

String _location(ProviderContainer container) => container
    .read(routerProvider)
    .routerDelegate
    .currentConfiguration
    .uri
    .toString();

String? _instance(ProviderContainer container) =>
    container.read(instanceConfigProvider)?.toString();

TextField _field(WidgetTester tester) =>
    tester.widget<TextField>(find.byKey(InstanceSetupScreen.addressField));

void main() {
  group('InstanceSetupScreen — main flow', () {
    testWidgets('Given no build-time address and none stored '
        'When the application starts '
        'Then the setup screen asks for the instance address, with nothing '
        'to submit yet (UC-01 steps 1–2)', (tester) async {
      final repository = FakeInstanceRepository();
      final container = await _start(tester, repository);

      expect(_location(container), Routes.setup);
      expect(find.byType(InstanceSetupScreen), findsOneWidget);
      expect(_field(tester).controller!.text, isEmpty);
      expect(
        tester
            .widget<FilledButton>(find.byKey(InstanceSetupScreen.submitButton))
            .onPressed,
        isNull,
      );
      // Nothing is adopted, so there is nothing to go back to.
      expect(find.byKey(InstanceSetupScreen.cancelButton), findsNothing);
      expect(find.byKey(InstanceSetupScreen.currentInstance), findsNothing);
      expect(repository.checked, isEmpty);
    });

    testWidgets('Given the setup screen '
        'When the user enters the address of a ready instance and connects '
        'Then the instance is adopted and kept, and the sign-in screen is '
        'presented (UC-01 steps 3–7)', (tester) async {
      final preferences = RecordingPreferencesStore();
      final repository = FakeInstanceRepository();
      final container = await _start(
        tester,
        repository,
        preferences: preferences,
      );

      await _submit(tester, _chosen);

      expect(repository.checked.single.toString(), _chosen);
      expect(_instance(container), _chosen);
      expect(preferences.writes, ['cerberus.config.instanceAddress=$_chosen']);
      expect(_location(container), Routes.signIn);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('Given an address being checked '
        'When the instance has not answered yet '
        'Then the screen shows that it is checking, and the address cannot '
        'be edited or submitted again (loading)', (tester) async {
      final repository = FakeInstanceRepository()
        ..pendingReadiness = Completer();
      final container = await _start(tester, repository);

      await _enter(tester, _chosen);
      await tester.tap(find.byKey(InstanceSetupScreen.submitButton));
      await tester.pump();

      expect(find.byKey(InstanceSetupScreen.progress), findsOneWidget);
      expect(find.byKey(InstanceSetupScreen.submitButton), findsNothing);
      expect(_field(tester).enabled, isFalse);
      expect(_instance(container), isNull);

      repository.pendingReadiness!.complete(const Success(null));
      await tester.pumpAndSettle();
      expect(_location(container), Routes.signIn);
    });

    testWidgets('Given the setup screen in a phone-sized window '
        'When a failure is shown '
        'Then nothing overflows (NFR-12)', (tester) async {
      useWindow(tester, const Size(360, 760));
      await _start(tester, FakeInstanceRepository(instanceUnreachable));

      await _submit(tester, _chosen);

      expect(find.byKey(InstanceSetupScreen.retryButton), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('InstanceSetupScreen — an address that is refused (AF-01)', () {
    testWidgets('Given the setup screen '
        'When the user submits something that is not a well-formed URL '
        'Then it is rejected inline on the field and no request is '
        'attempted (UC-01 AF-01)', (tester) async {
      final repository = FakeInstanceRepository();
      final container = await _start(tester, repository);

      await _submit(tester, 'chosen.example');

      expect(
        _field(tester).decoration!.errorText,
        'Enter a full address, such as https://cerberus.example.com.',
      );
      expect(repository.checked, isEmpty);
      expect(_instance(container), isNull);
      expect(_location(container), Routes.setup);
    });

    testWidgets('Given a release build '
        'When the user submits a plain HTTP address '
        'Then it is rejected inline on the field and no request is '
        'attempted (UC-01 AF-01)', (tester) async {
      final repository = FakeInstanceRepository();
      final container = await _start(tester, repository);

      await _submit(tester, 'http://chosen.example');

      expect(
        _field(tester).decoration!.errorText,
        'The address must begin with https://. Plain HTTP is not accepted.',
      );
      expect(repository.checked, isEmpty);
      expect(_instance(container), isNull);
    });

    testWidgets('Given an address with another scheme, or with a user name, '
        'a query or a fragment '
        'When it is submitted '
        'Then the field says what is wrong with it (UC-01 AF-01)', (
      tester,
    ) async {
      final repository = FakeInstanceRepository();
      await _start(tester, repository);

      await _submit(tester, 'ftp://chosen.example');
      expect(
        _field(tester).decoration!.errorText,
        'The address must begin with https://.',
      );

      await _submit(tester, 'https://owner@chosen.example/?a=1');
      expect(
        _field(tester).decoration!.errorText,
        'Enter the address alone, without a user name, a query or a fragment.',
      );
      expect(repository.checked, isEmpty);
    });

    testWidgets('Given an address rejected on the field '
        'When the user edits it '
        'Then the rejection goes', (tester) async {
      await _start(tester, FakeInstanceRepository());
      await _submit(tester, 'chosen.example');

      await _enter(tester, 'https://chosen.example');

      expect(_field(tester).decoration!.errorText, isNull);
    });
  });

  group('InstanceSetupScreen — an instance that is not ready', () {
    testWidgets('Given an instance that cannot be reached '
        'When the user connects '
        'Then the screen reports it unreachable and offers a retry, and the '
        'address is not adopted (UC-01 AF-02)', (tester) async {
      final preferences = RecordingPreferencesStore();
      final repository = FakeInstanceRepository(instanceUnreachable);
      final container = await _start(
        tester,
        repository,
        preferences: preferences,
      );

      await _submit(tester, _chosen);

      expect(find.text('Instance unreachable'), findsOneWidget);
      expectNotice(
        tester,
        find.byKey(InstanceSetupScreen.failureMessage),
        BifrostTone.error.icon,
      );
      expect(find.byKey(InstanceSetupScreen.retryButton), findsOneWidget);
      expect(_instance(container), isNull);
      expect(preferences.writes, isEmpty);
      expect(_location(container), Routes.setup);
      expect(_field(tester).controller!.text, _chosen);
    });

    testWidgets('Given an instance reported unreachable '
        'When the user retries and it is now ready '
        'Then the same address is checked again and adopted, and sign-in is '
        'presented (UC-01 AF-02)', (tester) async {
      final repository = FakeInstanceRepository(instanceUnreachable);
      final container = await _start(tester, repository);
      await _submit(tester, _chosen);
      repository.readiness = const Success(null);

      await tester.tap(find.byKey(InstanceSetupScreen.retryButton));
      await tester.pumpAndSettle();

      expect(repository.checked.map((a) => '$a'), [_chosen, _chosen]);
      expect(_instance(container), _chosen);
      expect(_location(container), Routes.signIn);
    });

    testWidgets('Given an instance that answers but is not ready '
        'When the user connects '
        'Then the screen reports that the instance is unavailable right '
        'now, naming no internal dependency, and the address is not '
        'adopted (UC-01 AF-03)', (tester) async {
      final preferences = RecordingPreferencesStore();
      final repository = FakeInstanceRepository(instanceNotReady);
      final container = await _start(
        tester,
        repository,
        preferences: preferences,
      );

      await _submit(tester, _chosen);

      expect(find.text('Instance unavailable'), findsOneWidget);
      final message = tester.widget<Text>(
        find.byKey(InstanceSetupScreen.failureMessage),
      );
      expect(
        message.data,
        'The instance at this address is not available right now. Try again '
        'later, or check the address.',
      );
      for (final dependency in [
        'database',
        'identity',
        'Heimdall',
        'restore',
      ]) {
        expect(message.data, isNot(contains(dependency)));
      }
      expect(find.byKey(InstanceSetupScreen.retryButton), findsNothing);
      expect(_instance(container), isNull);
      expect(preferences.writes, isEmpty);
      expect(_location(container), Routes.setup);
    });

    testWidgets('Given a reported failure '
        'When it appears '
        'Then a screen reader is told (NFR-13)', (tester) async {
      await _start(tester, FakeInstanceRepository(instanceNotReady));

      await _submit(tester, _chosen);

      await expectAnnounced(
        tester,
        find.byKey(InstanceSetupScreen.failureMessage),
      );
    });

    testWidgets('Given a reported failure '
        'When the user edits the address '
        'Then the report goes: it was about another address', (tester) async {
      await _start(tester, FakeInstanceRepository(instanceNotReady));
      await _submit(tester, _chosen);

      await _enter(tester, 'https://other.example');

      expect(find.byKey(InstanceSetupScreen.failureMessage), findsNothing);
    });
  });

  group('InstanceSetupScreen — the build\'s address (AF-04)', () {
    testWidgets('Given a build-time address that is ready '
        'When the application starts '
        'Then the setup screen is never shown: the address is checked, '
        'adopted and kept, and sign-in is presented (UC-01 AF-04)', (
      tester,
    ) async {
      final preferences = RecordingPreferencesStore();
      final repository = FakeInstanceRepository()
        ..pendingReadiness = Completer();
      final container = await _start(
        tester,
        repository,
        instance: _built,
        preferences: preferences,
        settle: false,
      );

      expect(find.byType(InstanceStartingScreen), findsOneWidget);
      expect(find.byType(InstanceSetupScreen), findsNothing);
      expect(repository.checked.single.toString(), _built);

      repository.pendingReadiness!.complete(const Success(null));
      await tester.pumpAndSettle();

      expect(find.byType(InstanceSetupScreen), findsNothing);
      expect(_instance(container), _built);
      expect(preferences.writes, ['cerberus.config.instanceAddress=$_built']);
      expect(_location(container), Routes.signIn);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('Given a build-time address that cannot be reached '
        'When the application starts '
        'Then the setup screen is presented pre-filled with that address, '
        'reporting it unreachable with a retry, and it is not adopted '
        '(UC-01 AF-04, AF-02)', (tester) async {
      final repository = FakeInstanceRepository(instanceUnreachable);
      final container = await _start(tester, repository, instance: _built);

      expect(_location(container), Routes.setup);
      expect(_field(tester).controller!.text, _built);
      expect(find.text('Instance unreachable'), findsOneWidget);
      expect(_instance(container), isNull);

      repository.readiness = const Success(null);
      await tester.tap(find.byKey(InstanceSetupScreen.retryButton));
      await tester.pumpAndSettle();

      expect(_instance(container), _built);
      expect(_location(container), Routes.signIn);
    });

    testWidgets('Given a build-time address that answers but is not ready '
        'When the application starts '
        'Then the setup screen is presented pre-filled with that address, '
        'reporting it unavailable, and it is not adopted '
        '(UC-01 AF-04, AF-03)', (tester) async {
      final repository = FakeInstanceRepository(instanceNotReady);
      final container = await _start(tester, repository, instance: _built);

      expect(_location(container), Routes.setup);
      expect(_field(tester).controller!.text, _built);
      expect(find.text('Instance unavailable'), findsOneWidget);
      expect(_instance(container), isNull);
    });
  });

  group('InstanceSetupScreen — the web (AF-05)', () {
    testWidgets('Given the web and an address adopted during a visit '
        'When the page is reloaded and the build names an address '
        'Then the adopted address is gone, the build-time address is used '
        'again, and nothing was written to the browser (UC-01 AF-05)', (
      tester,
    ) async {
      // The web's stores are memory (`platform_storage_web.dart`); a
      // recording one stands in for the visit's, to show what it was given.
      final visitStore = RecordingPreferencesStore();
      final visit = await _start(
        tester,
        FakeInstanceRepository(),
        isWeb: true,
        preferences: visitStore,
      );
      await _submit(tester, _chosen);
      expect(_instance(visit), _chosen);
      await tester.pumpWidget(const SizedBox());

      // A reload is a new process: nothing of the visit's memory is left.
      final repository = FakeInstanceRepository();
      final reloaded = await _start(
        tester,
        repository,
        instance: _built,
        isWeb: true,
        preferences: MemoryPreferencesStore(),
      );

      expect(repository.checked.single.toString(), _built);
      expect(_instance(reloaded), _built);
      expect(_location(reloaded), Routes.signIn);
    });

    testWidgets('Given the web and an address adopted during a visit '
        'When the page is reloaded and the build names no address '
        'Then the adopted address is gone and the setup screen is shown '
        '(UC-01 AF-05)', (tester) async {
      final visit = await _start(
        tester,
        FakeInstanceRepository(),
        isWeb: true,
        preferences: MemoryPreferencesStore(),
      );
      await _submit(tester, _chosen);
      expect(_instance(visit), _chosen);
      await tester.pumpWidget(const SizedBox());

      final reloaded = await _start(
        tester,
        FakeInstanceRepository(),
        isWeb: true,
        preferences: MemoryPreferencesStore(),
      );

      expect(_instance(reloaded), isNull);
      expect(_location(reloaded), Routes.setup);
      expect(_field(tester).controller!.text, isEmpty);
    });
  });

  group('InstanceSetupScreen — changing the instance (AF-06)', () {
    testWidgets('Given an adopted instance '
        'When the user opens the setup screen later '
        'Then it shows the instance in use, pre-filled, and a way back that '
        'changes nothing (UC-01 AF-06)', (tester) async {
      final repository = FakeInstanceRepository();
      final container = await _openFromSignIn(tester, repository);

      expect(find.byType(InstanceSetupScreen), findsOneWidget);
      expect(_field(tester).controller!.text, _adopted);
      expect(find.text('Cerberus is using $_adopted.'), findsOneWidget);

      await tester.tap(find.byKey(InstanceSetupScreen.cancelButton));
      await tester.pumpAndSettle();

      expect(_location(container), Routes.signIn);
      expect(_instance(container), _adopted);
      expect(repository.checked, isEmpty);
    });

    testWidgets('Given an adopted instance and a session, on a desktop or '
        'Android device '
        'When the user connects to a different, ready instance and confirms '
        'Then the question says the user will be signed out and the '
        'device\'s vault copy removed, and on confirmation both happen, the '
        'new instance is adopted and kept, and sign-in is presented '
        '(UC-01 AF-06)', (tester) async {
      final preferences = RecordingPreferencesStore();
      final secureStore = RecordingSecureStore();
      final repository = FakeInstanceRepository();
      final container = await pumpCerberusApp(
        tester,
        preferences: preferences,
        secureStore: secureStore,
        overrides: [instanceRepositoryProvider.overrideWithValue(repository)],
      );
      await container
          .read(sessionProvider.notifier)
          .establish(token: 'session-token', accountId: 'acct-1');
      await tester.pumpAndSettle();
      expect(find.byType(NotAvailableScreen), findsOneWidget);
      container.read(routerProvider).go(Routes.setup);
      await tester.pumpAndSettle();

      await _submit(tester, _chosen);

      expect(find.byKey(InstanceSetupScreen.changeDialog), findsOneWidget);
      expect(
        find.text(
          'You will be signed out, and the copy of your vault kept on this '
          'device will be removed, because it belongs to the instance '
          'Cerberus is using now.',
        ),
        findsOneWidget,
      );
      expect(_instance(container), _adopted);
      expect(container.read(sessionProvider), isA<SignedIn>());
      expect(repository.removals, 0);

      await tester.tap(find.byKey(InstanceSetupScreen.confirmChangeButton));
      await tester.pumpAndSettle();

      expect(container.read(sessionProvider), const SignedOut());
      expect(secureStore.values, isEmpty);
      expect(repository.removals, 1);
      expect(_instance(container), _chosen);
      expect(preferences.writes, ['cerberus.config.instanceAddress=$_chosen']);
      expect(_location(container), Routes.signIn);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('Given a change of instance awaiting confirmation '
        'When the user declines '
        'Then the instance, the session and the vault copy stay, and the '
        'setup screen is still there (UC-01 AF-06)', (tester) async {
      final preferences = RecordingPreferencesStore();
      final repository = FakeInstanceRepository();
      final container = await _openFromSignIn(
        tester,
        repository,
        preferences: preferences,
      );
      await _submit(tester, _chosen);

      await tester.tap(find.byKey(InstanceSetupScreen.cancelChangeButton));
      await tester.pumpAndSettle();

      expect(find.byKey(InstanceSetupScreen.changeDialog), findsNothing);
      expect(find.byType(InstanceSetupScreen), findsOneWidget);
      expect(_instance(container), _adopted);
      expect(repository.removals, 0);
      expect(preferences.writes, isEmpty);
    });

    testWidgets('Given an adopted instance on the web '
        'When the user connects to a different, ready instance and confirms '
        'Then the question speaks of signing out only, and no vault copy is '
        'removed: the web keeps none (UC-01 AF-06)', (tester) async {
      final repository = FakeInstanceRepository();
      final container = await _openFromSignIn(tester, repository, isWeb: true);

      await _submit(tester, _chosen);

      expect(
        find.text(
          'You will be signed out of the instance Cerberus is using now.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(InstanceSetupScreen.confirmChangeButton));
      await tester.pumpAndSettle();

      expect(repository.removals, 0);
      expect(_instance(container), _chosen);
      expect(_location(container), Routes.signIn);
    });

    testWidgets('Given an adopted instance '
        'When the user enters a different address that is refused, '
        'unreachable or not ready '
        'Then the same checks apply, nothing is asked, and the adopted '
        'instance stands (UC-01 AF-06)', (tester) async {
      final repository = FakeInstanceRepository(instanceUnreachable);
      final container = await _openFromSignIn(tester, repository);

      await _submit(tester, 'http://chosen.example');
      expect(_field(tester).decoration!.errorText, isNotNull);
      expect(repository.checked, isEmpty);

      await _submit(tester, _chosen);
      expect(find.text('Instance unreachable'), findsOneWidget);

      repository.readiness = instanceNotReady;
      await _submit(tester, 'https://other.example');
      expect(find.text('Instance unavailable'), findsOneWidget);

      expect(find.byKey(InstanceSetupScreen.changeDialog), findsNothing);
      expect(_instance(container), _adopted);
    });

    testWidgets('Given a confirmed change of instance '
        'When the device\'s vault copy cannot be removed '
        'Then the screen says the instance was not changed, and the '
        'previous one stands (UC-01 AF-06)', (tester) async {
      final repository = FakeInstanceRepository()..removeFails = true;
      final container = await _openFromSignIn(tester, repository);
      await _submit(tester, _chosen);

      await tester.tap(find.byKey(InstanceSetupScreen.confirmChangeButton));
      await tester.pumpAndSettle();

      expect(find.text('Instance not changed'), findsOneWidget);
      expect(_instance(container), _adopted);
      expect(find.byType(InstanceSetupScreen), findsOneWidget);
    });
  });

  group('InstanceSetupScreen — an address that cannot be kept', () {
    testWidgets('Given preference storage that cannot be written '
        'When a ready address is adopted '
        'Then the screen says the address is used for this run and was not '
        'saved, and goes on to sign-in when the user continues', (
      tester,
    ) async {
      final preferences = RecordingPreferencesStore()
        ..writeFailure = Exception('unwritable');
      final container = await _start(
        tester,
        FakeInstanceRepository(),
        preferences: preferences,
      );

      await _submit(tester, _chosen);

      expect(find.byKey(InstanceSetupScreen.notKeptNotice), findsOneWidget);
      expect(find.text('This address can\'t be saved'), findsOneWidget);
      expect(_instance(container), _chosen);
      expect(_location(container), Routes.setup);

      await tester.ensureVisible(
        find.byKey(InstanceSetupScreen.continueButton),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(InstanceSetupScreen.continueButton));
      await tester.pumpAndSettle();

      expect(_location(container), Routes.signIn);
    });
  });
}
