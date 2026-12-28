import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:cerberus_ui/app/router.dart';
import 'package:cerberus_ui/app/routes.dart';
import 'package:cerberus_ui/app/theme.dart';
import 'package:cerberus_ui/core/config/device_settings.dart';
import 'package:cerberus_ui/core/config/preferences.dart';
import 'package:cerberus_ui/core/session/session_controller.dart';
import 'package:cerberus_ui/core/session/session_notice.dart';
import 'package:cerberus_ui/core/session/session_state.dart';
import 'package:cerberus_ui/core/storage/preferences_store.dart';
import 'package:cerberus_ui/core/storage/secure_store.dart';
import 'package:cerberus_ui/features/session/data/device_vault_repository.dart';
import 'package:cerberus_ui/features/session/ui/sign_in_screen.dart';
import 'package:cerberus_ui/features/session/ui/sign_out_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/fake_device_vault_repository.dart';
import '../../../support/pump_app.dart';
import '../../../support/recording_stores.dart';
import '../../../support/window.dart';

class _OnlineOnlyDevice extends DeviceSettingsController {
  @override
  DeviceSettings build() =>
      const DeviceSettings(storageMode: StorageMode.onlineOnly);
}

String _location(ProviderContainer container) => container
    .read(routerProvider)
    .routerDelegate
    .currentConfiguration
    .uri
    .toString();

/// Pumps the application signed in, where the guard puts a signed-in user
/// while the protocol gate is closed.
Future<ProviderContainer> _signedIn(
  WidgetTester tester, {
  FakeDeviceVaultRepository? store,
  RecordingSecureStore? secureStore,
  RecordingPreferencesStore? preferences,
  bool onlineOnly = false,
}) async {
  final container = await pumpCerberusApp(
    tester,
    secureStore: secureStore,
    preferences: preferences,
    overrides: [
      deviceVaultRepositoryProvider.overrideWithValue(
        store ?? FakeDeviceVaultRepository(),
      ),
      if (onlineOnly)
        deviceSettingsProvider.overrideWith(_OnlineOnlyDevice.new),
    ],
  );
  if (preferences != null) {
    await container.read(preferencesProvider.notifier).restore();
  }
  await container
      .read(sessionProvider.notifier)
      .establish(token: 'token', accountId: 'acct-1');
  await tester.pumpAndSettle();
  return container;
}

Future<void> _tapSignOut(WidgetTester tester) async {
  await tester.tap(find.byKey(SignOutButton.button));
  await tester.pumpAndSettle();
}

/// The two windows every question is drawn in: a phone, where it is a
/// sheet, and a desktop, where it is a centred dialog.
const _phone = Size(360, 760);
const _desktop = Size(1440, 900);
const _windows = [_phone, _desktop];

/// Expects the question keyed [key] in the form [window] gives it: a bottom
/// sheet on a phone, a centred dialog on a desktop.
void _expectQuestionFor(WidgetTester tester, Key key, Size window) {
  final question = find.byKey(key);
  expect(question, findsOneWidget);
  if (window == _phone) {
    expect(
      find.ancestor(of: question, matching: find.byType(BottomSheet)),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);
  } else {
    final dialog = find.descendant(
      of: question,
      matching: find.byType(AlertDialog),
      matchRoot: true,
    );
    expect(dialog, findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(tester.getCenter(dialog).dx, moreOrLessEquals(window.width / 2));
  }
}

/// Leaves the open question without choosing: by its barrier, above a
/// sheet or beside a dialog.
Future<void> _tapBarrier(WidgetTester tester) async {
  await tester.tapAt(const Offset(10, 10));
  await tester.pumpAndSettle();
}

/// Leaves the open question without choosing: by the system's back.
Future<void> _goBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void main() {
  group('SignOutButton', () {
    testWidgets('Given a signed-in user '
        'When the screen they land on is shown '
        'Then signing out is offered there (UC-06 step 1)', (tester) async {
      final container = await _signedIn(tester);

      expect(
        _location(container),
        Routes.unavailableFor(UnavailableReason.protocol),
      );
      expect(find.byKey(SignOutButton.button), findsOneWidget);
      expect(find.text('Sign out'), findsOneWidget);
    });

    testWidgets('Given the default mode '
        'When the user chooses to sign out '
        'Then they are asked whether to keep the vault, told the kept copy '
        'is ciphertext only, and cannot start a second sign-out (UC-06 '
        'step 2)', (tester) async {
      await _signedIn(tester);

      await _tapSignOut(tester);

      expect(find.byKey(SignOutButton.storageDialog), findsOneWidget);
      expect(find.textContaining('ciphertext only'), findsOneWidget);
      expect(
        tester.widget<TextButton>(find.byKey(SignOutButton.button)).onPressed,
        isNull,
      );
    });

    testWidgets('Given the question about the store '
        'When the user keeps the vault '
        'Then sign-in is presented, the session is gone and the store stays '
        '(UC-06 steps 3-7)', (tester) async {
      final store = FakeDeviceVaultRepository(pendingEdits: 1);
      final container = await _signedIn(tester, store: store);
      await _tapSignOut(tester);

      await tester.tap(find.byKey(SignOutButton.keepButton));
      await tester.pumpAndSettle();

      expect(_location(container), Routes.signIn);
      expect(find.byType(SignInScreen), findsOneWidget);
      expect(container.read(sessionProvider), const SignedOut());
      expect(store.removals, 0);
    });

    testWidgets('Given the question about the store and nothing pending '
        'When the user removes the vault '
        'Then sign-in is presented and the store is gone (UC-06 step 6)', (
      tester,
    ) async {
      final store = FakeDeviceVaultRepository();
      final container = await _signedIn(tester, store: store);
      await _tapSignOut(tester);

      await tester.tap(find.byKey(SignOutButton.removeButton));
      await tester.pumpAndSettle();

      expect(_location(container), Routes.signIn);
      expect(store.removals, 1);
    });

    testWidgets('Given three offline edits never uploaded '
        'When the user removes the vault '
        'Then the system states that three edits would be lost and asks '
        'again (UC-06 AF-01)', (tester) async {
      final store = FakeDeviceVaultRepository(pendingEdits: 3);
      final container = await _signedIn(tester, store: store);
      await _tapSignOut(tester);

      await tester.tap(find.byKey(SignOutButton.removeButton));
      await tester.pumpAndSettle();

      expect(find.byKey(SignOutButton.lossDialog), findsOneWidget);
      expect(find.textContaining('3 edits made offline'), findsOneWidget);
      expect(container.read(sessionProvider), isA<SignedIn>());
    });

    testWidgets('Given the warning that edits would be lost '
        'When the user confirms '
        'Then the store is removed and sign-in is presented (UC-06 AF-01)', (
      tester,
    ) async {
      final store = FakeDeviceVaultRepository(pendingEdits: 1);
      final container = await _signedIn(tester, store: store);
      await _tapSignOut(tester);
      await tester.tap(find.byKey(SignOutButton.removeButton));
      await tester.pumpAndSettle();

      expect(find.textContaining('1 edit made offline'), findsOneWidget);
      await tester.tap(find.byKey(SignOutButton.confirmRemovalButton));
      await tester.pumpAndSettle();

      expect(_location(container), Routes.signIn);
      expect(store.removals, 1);
    });

    testWidgets('Given the warning that edits would be lost '
        'When the user declines '
        'Then the store is kept and sign-in is presented (UC-06 AF-01)', (
      tester,
    ) async {
      final store = FakeDeviceVaultRepository(pendingEdits: 2);
      final container = await _signedIn(tester, store: store);
      await _tapSignOut(tester);
      await tester.tap(find.byKey(SignOutButton.removeButton));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(SignOutButton.declineRemovalButton));
      await tester.pumpAndSettle();

      expect(_location(container), Routes.signIn);
      expect(store.removals, 0);
      expect(store.pendingEdits, 2);
    });

    testWidgets('Given the question about the store '
        'When the user cancels '
        'Then they stay signed in where they were', (tester) async {
      final container = await _signedIn(tester);
      await _tapSignOut(tester);

      await tester.tap(find.byKey(SignOutButton.cancelButton));
      await tester.pumpAndSettle();

      expect(find.byKey(SignOutButton.storageDialog), findsNothing);
      expect(container.read(sessionProvider), isA<SignedIn>());
      expect(
        tester.widget<TextButton>(find.byKey(SignOutButton.button)).onPressed,
        isNotNull,
      );
    });

    testWidgets('Given an online-only device '
        'When the user chooses to sign out '
        'Then nothing is asked and sign-in is presented (UC-06 AF-02)', (
      tester,
    ) async {
      final store = FakeDeviceVaultRepository(exists: false);
      final container = await _signedIn(tester, store: store, onlineOnly: true);

      await _tapSignOut(tester);

      expect(find.byKey(SignOutButton.storageDialog), findsNothing);
      expect(_location(container), Routes.signIn);
      expect(store.removals, 0);
    });

    testWidgets('Given a token secure storage cannot delete '
        'When the user signs out '
        'Then sign-in is still presented, and reports that the token was not '
        'deleted (UC-06 AF-03)', (tester) async {
      final secureStore = RecordingSecureStore();
      final container = await _signedIn(
        tester,
        secureStore: secureStore,
        onlineOnly: true,
      );
      secureStore.deleteFailure = const SecureStoreUnavailableException('x');

      await _tapSignOut(tester);

      expect(_location(container), Routes.signIn);
      expect(
        find.byKey(SignInScreen.noticeFor(SessionNotice.tokenNotDeleted)),
        findsOneWidget,
      );
      expect(find.textContaining("couldn't delete"), findsOneWidget);
    });

    testWidgets('Given a store that cannot be removed '
        'When the user removes the vault '
        'Then sign-in is still presented, and says the encrypted copy is '
        'still on the device', (tester) async {
      final store = FakeDeviceVaultRepository()..removeFails = true;
      await _signedIn(tester, store: store);
      await _tapSignOut(tester);

      await tester.tap(find.byKey(SignOutButton.removeButton));
      await tester.pumpAndSettle();

      expect(
        find.byKey(SignInScreen.noticeFor(SessionNotice.vaultNotRemoved)),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(SignInScreen.dismissFor(SessionNotice.vaultNotRemoved)),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(SignInScreen.noticeFor(SessionNotice.vaultNotRemoved)),
        findsNothing,
      );
    });

    testWidgets('Given a signed-in user '
        'When the API rejects their token mid-session '
        'Then sign-in is presented without asking about the store, and says '
        'the session ended (UC-06 AF-04)', (tester) async {
      final store = FakeDeviceVaultRepository(pendingEdits: 1);
      final container = await _signedIn(tester, store: store);

      await container
          .read(sessionProvider.notifier)
          .end(cause: SessionEndCause.tokenRejected);
      await tester.pumpAndSettle();

      expect(_location(container), Routes.signIn);
      expect(find.byKey(SignOutButton.storageDialog), findsNothing);
      expect(find.byKey(SignInScreen.sessionEndedNotice), findsOneWidget);
      expect(store.removals, 0);
    });
  });

  group('The questions of SignOutButton', () {
    for (final window in _windows) {
      final width = window.width.round();
      for (final (way, leave) in [
        ('the barrier', _tapBarrier),
        ('the back button', _goBack),
      ]) {
        testWidgets('Given the storage question in a $width px window '
            'When it is left by $way '
            'Then signing out is cancelled', (tester) async {
          useWindow(tester, window);
          final store = FakeDeviceVaultRepository(pendingEdits: 1);
          final container = await _signedIn(tester, store: store);
          await _tapSignOut(tester);
          _expectQuestionFor(tester, SignOutButton.storageDialog, window);

          await leave(tester);

          expect(find.byKey(SignOutButton.storageDialog), findsNothing);
          expect(container.read(sessionProvider), isA<SignedIn>());
          expect(store.removals, 0);
          expect(
            tester
                .widget<TextButton>(find.byKey(SignOutButton.button))
                .onPressed,
            isNotNull,
            reason: 'signing out can be asked for again',
          );
        });
      }

      for (final (way, leave) in [
        ('the barrier', _tapBarrier),
        ('the back button', _goBack),
      ]) {
        testWidgets('Given the loss question in a $width px window '
            'When it is left without choosing, by $way '
            'Then nothing is removed', (tester) async {
          useWindow(tester, window);
          final store = FakeDeviceVaultRepository(pendingEdits: 2);
          final container = await _signedIn(tester, store: store);
          await _tapSignOut(tester);
          await tester.tap(find.byKey(SignOutButton.removeButton));
          await tester.pumpAndSettle();
          _expectQuestionFor(tester, SignOutButton.lossDialog, window);

          await leave(tester);

          // Leaving it is declining it, as before: signed out, vault kept.
          expect(find.byKey(SignOutButton.lossDialog), findsNothing);
          expect(_location(container), Routes.signIn);
          expect(store.removals, 0);
          expect(store.pendingEdits, 2);
        });
      }
    }

    testWidgets('Given the storage question on a phone '
        'When its sheet is dragged down '
        'Then signing out is cancelled', (tester) async {
      useWindow(tester, _phone);
      final store = FakeDeviceVaultRepository();
      final container = await _signedIn(tester, store: store);
      await _tapSignOut(tester);

      await tester.fling(
        find.text('Keep the vault on this device?'),
        const Offset(0, 600),
        2000,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(SignOutButton.storageDialog), findsNothing);
      expect(container.read(sessionProvider), isA<SignedIn>());
      expect(store.removals, 0);
    });

    testWidgets('Given a 360 px window '
        'When the storage question opens '
        'Then it is a sheet and its three choices are reachable at twice '
        'the text size', (tester) async {
      useWindow(tester, _phone);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _signedIn(tester);

      await _tapSignOut(tester);

      expect(tester.takeException(), isNull);
      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(
          of: sheet,
          matching: find.byKey(SignOutButton.storageDialog),
        ),
        findsOneWidget,
      );
      // Opened on the root navigator: nothing of the page stays tappable.
      expect(find.byKey(SignOutButton.button).hitTestable(), findsNothing);
      for (final (key, type) in [
        (SignOutButton.cancelButton, TextButton),
        (SignOutButton.removeButton, TextButton),
        (SignOutButton.keepButton, FilledButton),
      ]) {
        final choice = find.descendant(of: sheet, matching: find.byKey(key));
        expect(tester.widget(choice).runtimeType, type);
        await tester.ensureVisible(choice);
        await tester.pumpAndSettle();
        final rect = tester.getRect(choice);
        expect(rect.top, greaterThanOrEqualTo(0), reason: '$key');
        expect(rect.bottom, lessThanOrEqualTo(_phone.height), reason: '$key');
        expect(choice.hitTestable(), findsOneWidget, reason: '$key');
        expectTouchHigh(tester, choice);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('Given a 1440 px window '
        'When it opens '
        'Then it is a centred dialog', (tester) async {
      useWindow(tester, _desktop);
      await _signedIn(tester);

      await _tapSignOut(tester);

      _expectQuestionFor(tester, SignOutButton.storageDialog, _desktop);
      final dialog = tester.getRect(find.byType(AlertDialog));
      expect(dialog.center.dy, moreOrLessEquals(_desktop.height / 2));
      for (final key in [
        SignOutButton.cancelButton,
        SignOutButton.removeButton,
        SignOutButton.keepButton,
      ]) {
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byKey(key),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('Given a 1440 px window '
        'When the storage question opens '
        'Then its three choices are in one tidy arrangement', (tester) async {
      useWindow(tester, _desktop);
      await _signedIn(tester);

      await _tapSignOut(tester);

      final choices = [
        for (final key in [
          SignOutButton.cancelButton,
          SignOutButton.removeButton,
          SignOutButton.keepButton,
        ])
          tester.getRect(
            find.descendant(
              of: find.byType(AlertDialog),
              matching: find.byKey(key),
            ),
          ),
      ];
      final oneRow = choices.every(
        (choice) => choice.center.dy == choices.first.center.dy,
      );
      if (!oneRow) {
        // Stacked: one column, as wide as each other, none over another.
        for (final choice in choices.skip(1)) {
          expect(choice.left, choices.first.left, reason: '$choices');
          expect(choice.right, choices.first.right, reason: '$choices');
        }
        for (var i = 1; i < choices.length; i++) {
          expect(
            choices[i].top,
            greaterThanOrEqualTo(choices[i - 1].bottom),
            reason: '$choices',
          );
        }
      }
    });

    for (final window in _windows) {
      testWidgets('Given the dark theme on a light platform '
          'in a ${window.width.round()} px window '
          'When a question opens '
          'Then its surface is dark', (tester) async {
        useWindow(tester, window);
        tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.light;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await _signedIn(
          tester,
          preferences: RecordingPreferencesStore()
            ..values[PreferenceKey.themeMode] = 'dark',
        );

        await _tapSignOut(tester);

        final question = find.byKey(SignOutButton.storageDialog);
        _expectQuestionFor(tester, SignOutButton.storageDialog, window);
        expect(Theme.of(tester.element(question)).brightness, Brightness.dark);
        final surface = window == _phone
            ? tester
                  .widget<Material>(
                    find
                        .descendant(
                          of: find.byType(BottomSheet),
                          matching: find.byType(Material),
                        )
                        .first,
                  )
                  .color
            : tester
                  .widget<Material>(
                    find
                        .descendant(
                          of: find.byType(AlertDialog),
                          matching: find.byType(Material),
                        )
                        .first,
                  )
                  .color;
        expect(
          surface,
          window == _phone
              ? darkTheme.bottomSheetTheme.modalBackgroundColor
              : darkTheme.dialogTheme.backgroundColor,
        );
        expect(surface, BifrostColors.of(tester.element(question)).surface);
      });
    }
  });
}
