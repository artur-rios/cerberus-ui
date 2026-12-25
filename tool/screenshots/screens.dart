// The screens the screenshot harness draws.
//
// Every screen is the real `CerberusApp`, pumped by the suite's own
// `pumpCerberusApp` with the suite's fakes (`test/support/`): stores in
// memory, and an API that answers from `StubHttpAdapter` or
// `FakeSessionRepository`, so no capture reaches the network and a capture
// changes only when the app does. Each screen is brought to its state the way
// the screen tests bring it there.
import 'dart:async';

import 'package:cerberus_ui/app/router.dart';
import 'package:cerberus_ui/app/routes.dart';
import 'package:cerberus_ui/core/config/device_settings.dart';
import 'package:cerberus_ui/core/config/preferences.dart';
import 'package:cerberus_ui/core/network/http_client.dart';
import 'package:cerberus_ui/core/result/result.dart';
import 'package:cerberus_ui/core/session/session_controller.dart';
import 'package:cerberus_ui/core/session/session_notice.dart';
import 'package:cerberus_ui/core/storage/preferences_store.dart';
import 'package:cerberus_ui/core/storage/secure_store.dart';
import 'package:cerberus_ui/features/preferences/ui/settings_screen.dart';
import 'package:cerberus_ui/features/session/data/api_session_repository.dart';
import 'package:cerberus_ui/features/session/data/device_vault_repository.dart';
import 'package:cerberus_ui/features/session/data/session_repository.dart';
import 'package:cerberus_ui/features/session/ui/challenge_screen.dart';
import 'package:cerberus_ui/features/session/ui/sign_in_screen.dart';
import 'package:cerberus_ui/features/session/ui/sign_out_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../test/support/auth_payloads.dart';
import '../../test/support/fake_device_vault_repository.dart';
import '../../test/support/fake_session_repository.dart';
import '../../test/support/pump_app.dart';
import '../../test/support/recording_stores.dart';
import '../../test/support/stub_http_adapter.dart';

/// Pumps the app into a screen's state, its preferences held by
/// [preferences], and returns its container.
typedef OpenScreen = Future<ProviderContainer> Function(
  WidgetTester tester,
  RecordingPreferencesStore preferences,
);

/// One screen of the set: how it is reached, what the person does once it is
/// drawn, and what it must show.
class Screen {
  const Screen(
    this.name, {
    required this.open,
    this.act,
    this.settles = true,
    required this.expects,
    this.check,
  });

  /// The capture's name, as the file names it.
  final String name;

  /// Pumps the app and brings it to this screen.
  final OpenScreen open;

  /// What the person does before the shot, once the screen is drawn.
  final Future<void> Function(WidgetTester tester)? act;

  /// Whether the screen comes to rest. One showing work in progress animates
  /// for as long as it is shown, and is drawn after a fixed second instead.
  final bool settles;

  /// Texts the screen shows only in its state: each is looked for once the
  /// screen and its [act] are done, and a capture without one fails, so a
  /// wrong state is never drawn as if it were the screen.
  final List<String> expects;

  /// Facts of the layout that only the real fonts show, so that no widget
  /// test under `test/` can assert them (its font is about twice as wide as
  /// Geist). Given the window the screen was drawn in, it returns each fact
  /// that does not hold, in a sentence; it is asked once the shot is taken,
  /// and any answer fails the capture.
  final List<String> Function(WidgetTester tester, Size window)? check;
}

const _email = 'owner@example.com';
const _password = 'correct horse battery staple';

/// The session repository over [adapter]: the real one, its API answering
/// from memory.
SessionRepository _api(StubHttpAdapter adapter) => ApiSessionRepository.over(
  createHttpClient(
    baseUrl: Uri.parse('https://vault.example'),
    readToken: () async => null,
    adapter: adapter,
  ),
);

/// The app at sign-in, its API answering through [adapter].
Future<ProviderContainer> _signedOut(
  WidgetTester tester,
  RecordingPreferencesStore preferences, {
  StubHttpAdapter? adapter,
  SecureStore? secureStore,
}) => pumpCerberusApp(
  tester,
  preferences: preferences,
  secureStore: secureStore,
  overrides: [
    sessionRepositoryProvider.overrideWithValue(
      _api(adapter ?? StubHttpAdapter()),
    ),
  ],
);

/// The app starting with a stored token, verified through [repository].
Future<ProviderContainer> _starting(
  WidgetTester tester,
  RecordingPreferencesStore preferences,
  FakeSessionRepository repository,
) => pumpCerberusApp(
  tester,
  preferences: preferences,
  secureStore: RecordingSecureStore()
    ..values[SecureKey.sessionToken] = 'stored-token',
  restoreSession: true,
  settle: false,
  overrides: [sessionRepositoryProvider.overrideWithValue(repository)],
);

/// The app signed in — where the guard puts a signed-in user while the
/// protocol gate is closed — and then at [at], when given.
Future<ProviderContainer> _signedIn(
  WidgetTester tester,
  RecordingPreferencesStore preferences, {
  String? at,
  bool isWeb = false,
  FakeDeviceVaultRepository? store,
}) async {
  final container = await pumpCerberusApp(
    tester,
    preferences: preferences,
    isWeb: isWeb,
    overrides: [
      sessionRepositoryProvider.overrideWithValue(_api(StubHttpAdapter())),
      deviceVaultRepositoryProvider.overrideWithValue(
        store ?? FakeDeviceVaultRepository(),
      ),
    ],
  );
  await container
      .read(sessionProvider.notifier)
      .establish(token: 'token', accountId: 'acct-1');
  await tester.pumpAndSettle();
  if (at != null) {
    container.read(routerProvider).go(at);
    await tester.pumpAndSettle();
  }
  return container;
}

/// The app holding a challenge for the authenticator app and email, at the
/// challenge screen, its API answering through [adapter].
Future<ProviderContainer> _challenged(
  WidgetTester tester,
  RecordingPreferencesStore preferences, {
  StubHttpAdapter? adapter,
}) async {
  final container = await _signedOut(tester, preferences, adapter: adapter);
  container
      .read(sessionProvider.notifier)
      .challenge(
        challengeToken: 'challenge-token',
        methods: const ['App', 'Email'],
      );
  container.read(routerProvider).go(Routes.challenge);
  await tester.pumpAndSettle();
  return container;
}

/// The screens, each at three widths and in both themes.
final List<Screen> screens = <Screen>[
  // No instance: every address leads to setup, which is still the
  // pending-feature page.
  Screen(
    'setup',
    open: (tester, preferences) =>
        pumpCerberusApp(tester, instance: '', preferences: preferences),
    expects: const ['This screen is not available in this version yet.'],
  ),
  // A stored session being verified: the answer is held back.
  Screen(
    'starting',
    open: (tester, preferences) => _starting(
      tester,
      preferences,
      FakeSessionRepository()..pendingVerification = Completer(),
    ),
    settles: false,
    expects: const ['Checking your session…'],
  ),
  Screen(
    'starting-failed',
    open: (tester, preferences) => _starting(
      tester,
      preferences,
      FakeSessionRepository()
        ..nextVerification = const Failure(
          message: 'The instance could not be reached.',
          kind: FailureKind.unreachable,
        ),
    ),
    expects: const ['Connection lost', 'The instance could not be reached.'],
  ),
  Screen(
    'sign-in',
    open: _signedOut,
    expects: const ['Signing in does not unlock your vault.'],
  ),
  // The three ways a session's end is reported, at once.
  Screen(
    'sign-in-notices',
    open: (tester, preferences) async {
      final container = await _signedOut(tester, preferences);
      final notices = container.read(sessionNoticeProvider.notifier);
      for (final notice in SessionNotice.values) {
        notices.post(notice);
      }
      await tester.pumpAndSettle();
      return container;
    },
    expects: const [
      'Your session ended.',
      "couldn't delete the session token",
      "couldn't be removed",
    ],
    check: _signInAboveTheFold,
  ),
  // No answer from the instance: a lost connection, with its retry.
  Screen(
    'sign-in-failed',
    open: _signedOut,
    act: _signIn,
    expects: const ['Connection lost', 'The instance could not be reached.'],
  ),
  Screen(
    'sign-in-refused',
    open: (tester, preferences) => _signedOut(
      tester,
      preferences,
      adapter: StubHttpAdapter()
        ..on('POST', loginPath, loginRefused(401, 'authentication_required')),
    ),
    act: _signIn,
    expects: const ['authentication_required'],
  ),
  // The login completed, and secure storage cannot keep its session.
  Screen(
    'sign-in-not-kept',
    open: (tester, preferences) => _signedOut(
      tester,
      preferences,
      adapter: StubHttpAdapter()..on('POST', loginPath, loginCompleted()),
      secureStore: RecordingSecureStore()
        ..failure = const SecureStoreUnavailableException('unavailable'),
    ),
    act: _signIn,
    expects: const ["This session can't be kept"],
    check: _notKeptButtonsShareARow,
  ),
  Screen(
    'challenge',
    open: _challenged,
    expects: const ['Your authenticator app', 'A code sent to your email'],
  ),
  // A refused code: the API's reason, and signing in again.
  Screen(
    'challenge-failed',
    open: (tester, preferences) => _challenged(
      tester,
      preferences,
      adapter: StubHttpAdapter()..on('POST', challengePath, challengeRefused()),
    ),
    act: (tester) async {
      await tester.enterText(find.byKey(ChallengeScreen.codeField), '123456');
      await tester.pump();
      await _tap(tester, find.byKey(ChallengeScreen.submitButton));
    },
    expects: const [
      'authentication_required',
      'You can enter another code, or sign in again.',
    ],
  ),
  // Where a signed-in user lands while the protocol gate is closed: one
  // reason, with settings and signing out.
  Screen(
    'unavailable',
    open: _signedIn,
    expects: const ['security review', 'Sign out'],
  ),
  Screen(
    'not-found',
    open: (tester, preferences) =>
        _signedIn(tester, preferences, at: '/no/such/route'),
    expects: const ['There is nothing at this address.'],
  ),
  Screen(
    'settings',
    open: (tester, preferences) =>
        _signedIn(tester, preferences, at: Routes.settings),
    expects: const ['Takes effect once the vault can be unlocked'],
  ),
  Screen(
    'settings-web',
    open: (tester, preferences) =>
        _signedIn(tester, preferences, at: Routes.settings, isWeb: true),
    expects: const ['These preferences last only for this visit.'],
  ),
  // The question signing out asks in the default mode, over the page the
  // user signs out from.
  Screen(
    'sign-out-storage',
    open: _signedIn,
    act: (tester) => _tap(tester, find.byKey(SignOutButton.button)),
    expects: const ['Keep the vault on this device?', 'ciphertext only'],
  ),
  // Removing the vault with offline edits never uploaded: asked again.
  Screen(
    'sign-out-loss',
    open: (tester, preferences) => _signedIn(
      tester,
      preferences,
      store: FakeDeviceVaultRepository(pendingEdits: 3),
    ),
    act: (tester) async {
      await _tap(tester, find.byKey(SignOutButton.button));
      await _tap(tester, find.byKey(SignOutButton.removeButton));
    },
    expects: const ['Lose offline edits?', '3 edits made offline'],
  ),
  // Choosing never for the auto-lock: the warning, over settings.
  Screen(
    'never-warning',
    open: (tester, preferences) =>
        _signedIn(tester, preferences, at: Routes.settings),
    act: (tester) async {
      await _tap(tester, find.byKey(SettingsScreen.autoLockSelector));
      // The item's label, not the item: the middle of a menu item is empty
      // space that only the menu's ink well answers.
      await _tap(
        tester,
        find.descendant(
          of: find.byKey(
            SettingsScreen.intervalItem(
              SettingsScreen.autoLockSelector,
              const PreferenceInterval.never(),
            ),
          ),
          matching: find.byType(Text),
        ),
      );
    },
    expects: const ['Never lock automatically?'],
  ),
];

/// The phone's width, the one window the checks below are about.
const double _phoneWidth = 360;

/// On a phone, with the three session notices showing, the Sign in button
/// ends above the window's bottom edge: the notices do not push it out of
/// sight.
List<String> _signInAboveTheFold(WidgetTester tester, Size window) {
  if (window.width != _phoneWidth) return const [];
  final button = tester.getRect(find.byKey(SignInScreen.submitButton));
  return [
    if (button.bottom > window.height)
      'With the three session notices showing, the Sign in button ends at '
          '${button.bottom} px, below the bottom edge of the '
          '${window.width.round()} x ${window.height.round()} window.',
  ];
}

/// On a phone, the two buttons of the session-not-kept notice, Cancel and
/// "Continue for now", share one row.
List<String> _notKeptButtonsShareARow(WidgetTester tester, Size window) {
  if (window.width != _phoneWidth) return const [];
  final cancel = tester.getRect(find.byKey(SignInScreen.discardButton));
  final keep = tester.getRect(find.byKey(SignInScreen.continueButton));
  return [
    if ((cancel.center.dy - keep.center.dy).abs() > 1)
      'The session-not-kept notice\'s buttons are on two rows in the '
          '${window.width.round()} px window: Cancel is centred at '
          '${cancel.center.dy} px, "Continue for now" at ${keep.center.dy} px.',
  ];
}

Future<void> _tap(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Fills in the sign-in form and submits it.
Future<void> _signIn(WidgetTester tester) async {
  await tester.enterText(find.byKey(SignInScreen.emailField), _email);
  await tester.enterText(find.byKey(SignInScreen.passwordField), _password);
  await tester.pump();
  await _tap(tester, find.byKey(SignInScreen.submitButton));
}

/// Pumps [screen] in the theme [mode], chosen the way a person chooses it:
/// on a device, stored in the preferences and restored as `main` restores
/// it; on the web, where nothing is stored, chosen for the visit. Then does
/// the screen's [Screen.act].
Future<void> openScreen(
  WidgetTester tester,
  Screen screen,
  ThemeMode mode,
) async {
  final preferences = RecordingPreferencesStore()
    ..values[PreferenceKey.themeMode] = mode.name;
  final container = await screen.open(tester, preferences);

  final controller = container.read(preferencesProvider.notifier);
  if (container.read(isWebProvider)) {
    final kept = await controller.setThemeMode(mode);
    if (!kept.isSuccess) throw StateError('The theme $mode was not kept.');
  } else {
    await controller.restore();
  }
  if (container.read(preferencesProvider).themeMode != mode) {
    throw StateError('The theme preference $mode did not apply.');
  }

  if (screen.settles) {
    await tester.pumpAndSettle();
  } else {
    // A second in frames, so the change of theme runs its animation to the
    // end, as it would on screen.
    for (var frame = 0; frame < 20; frame++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }
  await screen.act?.call(tester);
}

/// The texts of [screen]'s `expects` that are nowhere in the tree now. Call
/// it before the shot.
List<String> missingExpectations(Screen screen) => <String>[
  for (final text in screen.expects)
    if (find.textContaining(text, findRichText: true).evaluate().isEmpty) text,
];

/// Of [missing], the texts that are not further down the screen either: each
/// vertical scrollable is scrolled until the text is built and in view, or to
/// its end. Call it after the shot: it moves the screen.
Future<List<String>> stillMissing(
  WidgetTester tester,
  List<String> missing,
) async {
  final absent = <String>[];
  for (final text in missing) {
    final target = find.textContaining(text, findRichText: true);
    final scrollables = find
        .byType(Scrollable)
        .evaluate()
        .where(
          (element) =>
              axisDirectionToAxis(
                (element.widget as Scrollable).axisDirection,
              ) ==
              Axis.vertical,
        )
        .toList();
    for (final scrollable in scrollables) {
      if (target.evaluate().isNotEmpty) break;
      try {
        await tester.scrollUntilVisible(
          target,
          200,
          scrollable: find.byElementPredicate(
            (element) => identical(element, scrollable),
          ),
          maxScrolls: 40,
        );
      } on Object {
        // Not in this one, or it cannot scroll: the next one is tried.
      }
    }
    if (target.evaluate().isEmpty) absent.add(text);
  }
  return absent;
}
