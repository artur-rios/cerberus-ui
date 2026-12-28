import 'dart:async';
import 'dart:math' show max;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:cerberus_ui/app/router.dart';
import 'package:cerberus_ui/app/routes.dart';
import 'package:cerberus_ui/core/network/http_client.dart';
import 'package:cerberus_ui/core/result/result.dart';
import 'package:cerberus_ui/core/session/session_controller.dart';
import 'package:cerberus_ui/core/session/session_notice.dart';
import 'package:cerberus_ui/core/session/session_state.dart';
import 'package:cerberus_ui/core/storage/secure_store.dart';
import 'package:cerberus_ui/features/session/data/api_session_repository.dart';
import 'package:cerberus_ui/features/session/data/session_repository.dart';
import 'package:cerberus_ui/features/session/ui/challenge_screen.dart';
import 'package:cerberus_ui/features/session/ui/sign_in_screen.dart';
import 'package:cerberus_ui/shared/widgets/not_available_screen.dart';
import 'package:cerberus_ui/shared/widgets/notice_card.dart';
import 'package:cerberus_ui/shared/widgets/page_frame.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/auth_payloads.dart';
import '../../../support/fake_session_repository.dart';
import '../../../support/leak_recorder.dart';
import '../../../support/notice.dart';
import '../../../support/pump_app.dart';
import '../../../support/recording_stores.dart';
import '../../../support/stub_http_adapter.dart';
import '../../../support/window.dart';

const _email = 'owner@example.com';
const _password = 'PASSWORD-MARKER';

/// Pumps the application at sign-in, its API answering through [adapter].
Future<ProviderContainer> _pump(
  WidgetTester tester, {
  StubHttpAdapter? adapter,
  SessionRepository? repository,
  SecureStore? secureStore,
}) => pumpCerberusApp(
  tester,
  secureStore: secureStore,
  overrides: [
    sessionRepositoryProvider.overrideWithValue(
      repository ??
          ApiSessionRepository.over(
            createHttpClient(
              baseUrl: Uri.parse('https://vault.example'),
              readToken: () async => null,
              adapter: adapter ?? StubHttpAdapter(),
            ),
          ),
    ),
  ],
);

Future<void> _fillAndSubmit(WidgetTester tester) async {
  await tester.enterText(find.byKey(SignInScreen.emailField), _email);
  await tester.enterText(find.byKey(SignInScreen.passwordField), _password);
  await tester.pump();
  await tester.tap(find.byKey(SignInScreen.submitButton));
  await tester.pumpAndSettle();
}

String _location(ProviderContainer container) => container
    .read(routerProvider)
    .routerDelegate
    .currentConfiguration
    .uri
    .toString();

String _fieldText(WidgetTester tester, Key key) =>
    tester.widget<TextField>(find.byKey(key)).controller!.text;

/// Posts every session notice, and draws sign-in with them.
Future<void> _postEveryNotice(
  WidgetTester tester,
  ProviderContainer container,
) async {
  final notices = container.read(sessionNoticeProvider.notifier);
  for (final notice in SessionNotice.values) {
    notices.post(notice);
  }
  await tester.pumpAndSettle();
}

/// Signs in to a session secure storage cannot keep.
Future<void> _notKept(WidgetTester tester) async {
  await _pump(
    tester,
    adapter: StubHttpAdapter()..on('POST', loginPath, loginCompleted()),
    secureStore: RecordingSecureStore()
      ..failure = const SecureStoreUnavailableException('x'),
  );
  await _fillAndSubmit(tester);
}

/// The session-not-kept notice's card, and the row of its two buttons.
final _notKeptCard = find.ancestor(
  of: find.byKey(SignInScreen.continueButton),
  matching: find.byType(NoticeCard),
);
final _notKeptButtons = find.ancestor(
  of: find.byKey(SignInScreen.continueButton),
  matching: find.byType(OverflowBar),
);

/// The words of the session notice [notice].
Finder _noticeWords(SessionNotice notice) => find
    .descendant(
      of: find.byKey(SignInScreen.noticeFor(notice)),
      matching: find.byType(Text),
    )
    .first;

void main() {
  group('SignInScreen', () {
    testWidgets('Given an instance and no session '
        'When the application starts '
        'Then the sign-in form is shown, with the password concealed and '
        'nothing to submit yet', (tester) async {
      await _pump(tester);

      expect(find.byType(SignInScreen), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(SignInScreen.passwordField))
            .obscureText,
        isTrue,
      );
      expect(
        tester
            .widget<FilledButton>(find.byKey(SignInScreen.submitButton))
            .onPressed,
        isNull,
      );
    });

    testWidgets('Given credentials on their way '
        'When the API has not answered '
        'Then the screen shows it is loading and cannot be submitted again', (
      tester,
    ) async {
      final repository = FakeSessionRepository()..pending = Completer();
      await _pump(tester, repository: repository);

      await tester.enterText(find.byKey(SignInScreen.emailField), _email);
      await tester.enterText(find.byKey(SignInScreen.passwordField), _password);
      await tester.pump();
      await tester.tap(find.byKey(SignInScreen.submitButton));
      await tester.pump();

      expect(find.byKey(SignInScreen.progress), findsOneWidget);
      expect(find.byKey(SignInScreen.submitButton), findsNothing);
      expect(
        tester.widget<TextField>(find.byKey(SignInScreen.emailField)).enabled,
        isFalse,
      );

      repository.pending!.complete(
        const Failure(message: 'm', kind: FailureKind.serverError),
      );
      await tester.pumpAndSettle();
    });

    testWidgets('Given filled-in credentials '
        'When the password is submitted from the keyboard '
        'Then they are sent exactly as the submit button sends them', (
      tester,
    ) async {
      final repository = FakeSessionRepository()..pending = Completer();
      await _pump(tester, repository: repository);

      await tester.enterText(find.byKey(SignInScreen.emailField), _email);
      await tester.enterText(find.byKey(SignInScreen.passwordField), _password);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(repository.emails, [_email]);
      expect(find.byKey(SignInScreen.progress), findsOneWidget);

      repository.pending!.complete(
        const Failure(message: 'm', kind: FailureKind.serverError),
      );
      await tester.pumpAndSettle();
    });

    testWidgets('Given an email and no password '
        'When the password is submitted from the keyboard '
        'Then nothing is sent', (tester) async {
      final repository = FakeSessionRepository();
      await _pump(tester, repository: repository);

      await tester.enterText(find.byKey(SignInScreen.emailField), _email);
      await tester.enterText(find.byKey(SignInScreen.passwordField), '');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(repository.emails, isEmpty);
      expect(find.byKey(SignInScreen.progress), findsNothing);
    });

    testWidgets('Given credentials the API accepts '
        'When they are submitted '
        'Then the fields are cleared and the guard routes onward — with the '
        'protocol gate closed, to the statement that the vault is not '
        'available yet (UC-03 main flow, steps 6–7)', (tester) async {
      final leaks = LeakRecorder();
      leaks.adapter.on('POST', loginPath, loginCompleted(accountId: 'acct-1'));
      final container = await _pump(
        tester,
        adapter: leaks.adapter,
        secureStore: leaks.secureStore,
      );

      await tester.enterText(find.byKey(SignInScreen.emailField), _email);
      await tester.enterText(find.byKey(SignInScreen.passwordField), _password);
      await tester.pump();
      final fields = [
        tester.widget<TextField>(find.byKey(SignInScreen.emailField)),
        tester.widget<TextField>(find.byKey(SignInScreen.passwordField)),
      ];
      await tester.tap(find.byKey(SignInScreen.submitButton));
      await tester.pumpAndSettle();

      expect(
        container.read(sessionProvider),
        const SignedIn(accountId: 'acct-1'),
      );
      expect(
        _location(container),
        Routes.unavailableFor(UnavailableReason.protocol),
      );
      expect(find.byType(NotAvailableScreen), findsOneWidget);
      expect(fields.map((field) => field.controller!.text), ['', '']);
      leaks.expectOnlyIn(_password, {LeakChannel.request});
    });

    testWidgets('Given credentials the API rejects '
        'When they are submitted '
        'Then the API\'s generic message is shown, the password cleared and '
        'the email kept (UC-03 AF-01, FR-SE-05)', (tester) async {
      final adapter = StubHttpAdapter()
        ..on('POST', loginPath, loginRefused(401, 'authentication_required'));
      final container = await _pump(tester, adapter: adapter);

      await _fillAndSubmit(tester);

      expect(find.text('authentication_required'), findsOneWidget);
      expect(_fieldText(tester, SignInScreen.passwordField), isEmpty);
      expect(_fieldText(tester, SignInScreen.emailField), _email);
      expect(find.byKey(SignInScreen.retryButton), findsNothing);
      expect(container.read(sessionProvider), const SignedOut());
      expect(_location(container), Routes.signIn);
    });

    testWidgets('Given an authentication_required refusal '
        'When it is shown '
        'Then nothing about a pending closure is inferred: no cancellation is '
        'offered and nothing navigates (UC-03 AF-04, System Requirements '
        '§5.4)', (tester) async {
      final adapter = StubHttpAdapter()
        ..on('POST', loginPath, loginRefused(401, 'authentication_required'));
      final container = await _pump(tester, adapter: adapter);

      await _fillAndSubmit(tester);

      expect(find.text('authentication_required'), findsOneWidget);
      expect(
        find.textContaining(RegExp('clos', caseSensitive: false)),
        findsNothing,
      );
      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.byType(TextButton), findsNothing);
      expect(_location(container), Routes.signIn);
      expect(_location(container), isNot(contains(Routes.closureCancel)));
    });

    for (final (status, error) in [
      (403, 'authentication_forbidden'),
      (503, 'identity_unavailable'),
    ]) {
      testWidgets('Given the API refuses with $status $error '
          'When the credentials are submitted '
          'Then exactly the API\'s reason is shown and nothing more is offered '
          '(UC-03 AF-04, FR-DA-06)', (tester) async {
        final adapter = StubHttpAdapter()
          ..on('POST', loginPath, loginRefused(status, error));
        final container = await _pump(tester, adapter: adapter);

        await _fillAndSubmit(tester);

        expect(
          tester
              .widget<SelectableText>(find.byKey(SignInScreen.failureMessage))
              .data,
          error,
        );
        expect(find.byType(TextButton), findsNothing);
        expect(_fieldText(tester, SignInScreen.passwordField), _password);
        expect(_location(container), Routes.signIn);
        expect(container.read(sessionProvider), const SignedOut());
      });
    }

    testWidgets('Given an unreachable instance '
        'When the credentials are submitted '
        'Then a lost connection is shown with a retry, the fields are kept and '
        'no session is assumed (UC-03 AF-03)', (tester) async {
      final adapter = StubHttpAdapter();
      final container = await _pump(tester, adapter: adapter);

      await _fillAndSubmit(tester);

      expect(find.text('Connection lost'), findsOneWidget);
      expect(find.byKey(SignInScreen.retryButton), findsOneWidget);
      expect(_fieldText(tester, SignInScreen.emailField), _email);
      expect(_fieldText(tester, SignInScreen.passwordField), _password);
      expect(container.read(sessionProvider), const SignedOut());
    });

    testWidgets('Given a lost connection '
        'When the retry is tapped and the API answers '
        'Then the session is established (UC-03 AF-03)', (tester) async {
      final adapter = StubHttpAdapter();
      final container = await _pump(tester, adapter: adapter);
      await _fillAndSubmit(tester);
      adapter.on('POST', loginPath, loginCompleted(accountId: 'acct-1'));

      await tester.tap(find.byKey(SignInScreen.retryButton));
      await tester.pumpAndSettle();

      expect(adapter.requests, hasLength(2));
      expect(
        container.read(sessionProvider),
        const SignedIn(accountId: 'acct-1'),
      );
    });

    testWidgets('Given a sign-in the API challenges '
        'When the credentials are submitted '
        'Then the challenge screen follows, the fields are cleared and no '
        'token is stored (UC-03 AF-02)', (tester) async {
      final secure = RecordingSecureStore();
      final adapter = StubHttpAdapter()
        ..on('POST', loginPath, loginChallenged());
      final container = await _pump(
        tester,
        adapter: adapter,
        secureStore: secure,
      );

      await _fillAndSubmit(tester);

      expect(_location(container), Routes.challenge);
      expect(find.byType(ChallengeScreen), findsOneWidget);
      expect(container.read(sessionProvider), isA<ChallengePending>());
      expect(secure.writes, isEmpty);
    });

    testWidgets('Given sign-in remembering a route the guard refused '
        'When the API answers with a second-factor challenge '
        'Then the challenge carries the remembered route on (UC-07 step 7)', (
      tester,
    ) async {
      final adapter = StubHttpAdapter()
        ..on('POST', loginPath, loginChallenged());
      final container = await _pump(tester, adapter: adapter);
      container.read(routerProvider).go(Routes.settings);
      await tester.pumpAndSettle();

      await _fillAndSubmit(tester);

      expect(
        _location(container),
        Routes.carrying(Routes.challenge, Routes.settings),
      );
      expect(find.byType(ChallengeScreen), findsOneWidget);
    });

    testWidgets('Given secure storage is unavailable '
        'When the API completes the login '
        'Then the screen says the session cannot be kept and asks, signing '
        'nobody in yet (UC-03 AF-05)', (tester) async {
      final leaks = LeakRecorder();
      leaks.secureStore.failure = const SecureStoreUnavailableException('x');
      leaks.adapter.on(
        'POST',
        loginPath,
        loginCompleted(token: 'TOKEN-MARKER'),
      );
      final container = await _pump(
        tester,
        adapter: leaks.adapter,
        secureStore: leaks.secureStore,
      );

      await _fillAndSubmit(tester);

      expect(find.text("This session can't be kept"), findsOneWidget);
      expect(find.byKey(SignInScreen.continueButton), findsOneWidget);
      expect(find.byKey(SignInScreen.discardButton), findsOneWidget);
      expect(container.read(sessionProvider), const SignedOut());
      expect(_fieldText(tester, SignInScreen.passwordField), isEmpty);
      leaks.expectNoLeak('TOKEN-MARKER');
    });

    testWidgets('Given a session that cannot be kept '
        'When the user continues for now '
        'Then the session exists for this run and the guard routes onward, '
        'with the token written nowhere (UC-03 AF-05)', (tester) async {
      final leaks = LeakRecorder();
      leaks.secureStore.failure = const SecureStoreUnavailableException('x');
      leaks.adapter.on(
        'POST',
        loginPath,
        loginCompleted(token: 'TOKEN-MARKER', accountId: 'acct-1'),
      );
      final container = await _pump(
        tester,
        adapter: leaks.adapter,
        secureStore: leaks.secureStore,
      );
      await _fillAndSubmit(tester);

      await tester.ensureVisible(find.byKey(SignInScreen.continueButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(SignInScreen.continueButton));
      await tester.pumpAndSettle();

      expect(
        container.read(sessionProvider),
        const SignedIn(accountId: 'acct-1'),
      );
      expect(find.byType(NotAvailableScreen), findsOneWidget);
      leaks.expectNoLeak('TOKEN-MARKER');
    });

    testWidgets('Given a session that cannot be kept '
        'When the user cancels '
        'Then nobody is signed in and the form is ready again (UC-03 AF-05)', (
      tester,
    ) async {
      final secure = RecordingSecureStore()
        ..failure = const SecureStoreUnavailableException('x');
      final adapter = StubHttpAdapter()
        ..on('POST', loginPath, loginCompleted());
      final container = await _pump(
        tester,
        adapter: adapter,
        secureStore: secure,
      );
      await _fillAndSubmit(tester);

      await tester.ensureVisible(find.byKey(SignInScreen.discardButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(SignInScreen.discardButton));
      await tester.pumpAndSettle();

      expect(container.read(sessionProvider), const SignedOut());
      expect(find.byKey(SignInScreen.continueButton), findsNothing);
      expect(_location(container), Routes.signIn);
    });

    group('when the stored session was rejected at start (UC-05 AF-02)', () {
      Future<(ProviderContainer, RecordingSecureStore)> start(
        WidgetTester tester,
        FakeSessionRepository repository,
      ) async {
        final secureStore = RecordingSecureStore()
          ..values[SecureKey.sessionToken] = 'stored-token';
        final container = await pumpCerberusApp(
          tester,
          secureStore: secureStore,
          restoreSession: true,
          overrides: [sessionRepositoryProvider.overrideWithValue(repository)],
        );
        return (container, secureStore);
      }

      FakeSessionRepository rejecting() => FakeSessionRepository()
        ..nextVerification = const Failure(
          message: 'authentication_required',
          kind: FailureKind.unauthenticated,
        );

      testWidgets('Given a stored token the API rejects '
          'When the application starts '
          'Then sign-in says the session ended, and the token is gone', (
        tester,
      ) async {
        final (container, secureStore) = await start(tester, rejecting());

        expect(_location(container), Routes.signIn);
        expect(find.byKey(SignInScreen.sessionEndedNotice), findsOneWidget);
        expect(
          find.text('Your session ended. Sign in again to continue.'),
          findsOneWidget,
        );
        expect(secureStore.values, isNot(contains(SecureKey.sessionToken)));
      });

      testWidgets('Given the session-ended notice '
          'When it is dismissed '
          'Then it is gone', (tester) async {
        await start(tester, rejecting());

        await tester.tap(find.byKey(SignInScreen.dismissNoticeButton));
        await tester.pumpAndSettle();

        expect(find.byKey(SignInScreen.sessionEndedNotice), findsNothing);
      });

      testWidgets('Given the session-ended notice '
          'When the user signs in again '
          'Then it is gone', (tester) async {
        final repository = rejecting()
          ..next = const Success(
            SignInCompleted(token: 'token', accountId: 'acct-1'),
          );
        await start(tester, repository);

        await _fillAndSubmit(tester);

        expect(find.byKey(SignInScreen.sessionEndedNotice), findsNothing);
      });

      testWidgets('Given no stored session '
          'When the application starts '
          'Then sign-in shows no notice (UC-05 AF-01)', (tester) async {
        final container = await pumpCerberusApp(
          tester,
          restoreSession: true,
          overrides: [
            sessionRepositoryProvider.overrideWithValue(
              FakeSessionRepository(),
            ),
          ],
        );

        expect(_location(container), Routes.signIn);
        expect(find.byKey(SignInScreen.sessionEndedNotice), findsNothing);
      });
    });
  });

  group('SignInScreen on a phone and across windows', () {
    final email = find.byKey(SignInScreen.emailField);
    final password = find.byKey(SignInScreen.passwordField);
    final submit = find.byKey(SignInScreen.submitButton);

    testWidgets('Given a phone 360 by 640 with its keyboard open and the text '
        'twice its size '
        'When the sign-in is drawn '
        'Then nothing overflows and each field and the submit button can be '
        'scrolled into what the keyboard leaves visible', (tester) async {
      usePhoneWithKeyboardAndLargeText(tester);
      await _pump(tester);

      expect(tester.takeException(), isNull);
      for (final control in [email, password, submit]) {
        await expectReachable(tester, control);
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('Given a password half typed in a phone-wide window '
        'When the window grows to a desktop and back '
        'Then the text and the focus are kept', (tester) async {
      useWindow(tester, const Size(360, 760));
      await _pump(tester);
      await tester.enterText(email, _email);
      await tester.enterText(password, 'PASSWO');
      await tester.pump();
      EditableTextState field() => tester.state<EditableTextState>(
        find.descendant(of: password, matching: find.byType(EditableText)),
      );
      final state = field();
      expect(state.widget.focusNode.hasFocus, isTrue);

      for (final size in const [Size(1440, 900), Size(360, 760)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();

        expect(field(), same(state), reason: '$size');
        expect(field().widget.focusNode.hasFocus, isTrue, reason: '$size');
        expect(_fieldText(tester, SignInScreen.passwordField), 'PASSWO');
        expect(_fieldText(tester, SignInScreen.emailField), _email);
      }
    });

    testWidgets('Given sign-in scrolled down in a phone-wide window, its '
        'three session notices shown and its keyboard open '
        'When the window grows to a desktop and back '
        'Then the page stays where it was scrolled', (tester) async {
      useWindow(tester, const Size(360, 760));
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await _postEveryNotice(tester, await _pump(tester));
      // The frame's own scroll view, the first of the page's: the fields
      // have theirs inside it.
      ScrollPosition page() => tester
          .state<ScrollableState>(
            find
                .descendant(
                  of: find.byType(PageFrame),
                  matching: find.byType(Scrollable),
                )
                .first,
          )
          .position;
      expect(page().pixels, 0);

      await tester.dragFrom(const Offset(180, 200), const Offset(0, -250));
      await tester.pumpAndSettle();
      final scrolled = page().pixels;
      expect(scrolled, greaterThan(0));

      for (final size in const [Size(1440, 900), Size(360, 760)]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();

        // Still taller than the window, so nothing forced the page back.
        expect(page().maxScrollExtent, greaterThan(scrolled), reason: '$size');
        expect(page().pixels, scrolled, reason: '$size');
      }
    });

    testWidgets('Given a phone '
        'When the page is drawn '
        'Then every control is at least 48 px high', (tester) async {
      useWindow(tester, const Size(360, 760));
      final container = await _pump(tester);
      final notices = container.read(sessionNoticeProvider.notifier);
      for (final notice in SessionNotice.values) {
        notices.post(notice);
      }
      await tester.pumpAndSettle();

      for (final control in [
        email,
        password,
        submit,
        for (final notice in SessionNotice.values)
          find.byKey(SignInScreen.dismissFor(notice)),
      ]) {
        expectTouchHigh(tester, control);
      }
    });

    testWidgets('Given a phone and a lost connection '
        'When the notice is drawn '
        'Then its retry is at least 48 px high', (tester) async {
      useWindow(tester, const Size(360, 760));
      await _pump(tester);
      await _fillAndSubmit(tester);

      expectTouchHigh(tester, find.byKey(SignInScreen.retryButton));
    });

    testWidgets('Given a phone and a session that cannot be kept '
        'When the notice is drawn '
        'Then both its buttons are at least 48 px high', (tester) async {
      useWindow(tester, const Size(360, 760));
      await _pump(
        tester,
        adapter: StubHttpAdapter()..on('POST', loginPath, loginCompleted()),
        secureStore: RecordingSecureStore()
          ..failure = const SecureStoreUnavailableException('x'),
      );
      await _fillAndSubmit(tester);

      expectTouchHigh(tester, find.byKey(SignInScreen.continueButton));
      expectTouchHigh(tester, find.byKey(SignInScreen.discardButton));
    });
  });

  group('The notices of SignInScreen', () {
    testWidgets('Given a refusal '
        'When the notice shows '
        'Then it has an icon and is still a live region', (tester) async {
      await _pump(
        tester,
        adapter: StubHttpAdapter()
          ..on('POST', loginPath, loginRefused(401, 'authentication_required')),
      );
      await _fillAndSubmit(tester);

      expectNotice(
        tester,
        find.byKey(SignInScreen.failureMessage),
        BifrostTone.error.icon,
      );
      await expectAnnounced(tester, find.byKey(SignInScreen.failureMessage));
    });

    testWidgets('Given a lost connection '
        'When the notice shows '
        'Then it has an icon and is still a live region, its retry inside', (
      tester,
    ) async {
      await _pump(tester);
      await _fillAndSubmit(tester);

      expectNotice(
        tester,
        find.byKey(SignInScreen.failureMessage),
        BifrostTone.error.icon,
      );
      expect(
        find.ancestor(
          of: find.byKey(SignInScreen.retryButton),
          matching: find.byType(NoticeCard),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Given every notice about the last session '
        'When the notices show '
        'Then each has an icon and is still a live region', (tester) async {
      final container = await _pump(tester);
      final notices = container.read(sessionNoticeProvider.notifier);
      for (final notice in SessionNotice.values) {
        notices.post(notice);
      }
      await tester.pumpAndSettle();

      for (final notice in SessionNotice.values) {
        final card = find.byKey(SignInScreen.noticeFor(notice));
        expect(tester.widget(card), isA<NoticeCard>());
        final words = find
            .descendant(of: card, matching: find.byType(Text))
            .first;
        expectNotice(tester, words, BifrostTone.info.icon);
        await expectAnnounced(tester, words);
      }
    });

    testWidgets('Given a session that cannot be kept '
        'When the notice shows '
        'Then it has an icon and is still a live region', (tester) async {
      await _pump(
        tester,
        adapter: StubHttpAdapter()..on('POST', loginPath, loginCompleted()),
        secureStore: RecordingSecureStore()
          ..failure = const SecureStoreUnavailableException('x'),
      );
      await _fillAndSubmit(tester);

      expectNotice(
        tester,
        find.text("This session can't be kept"),
        BifrostTone.warning.icon,
      );
      await expectAnnounced(tester, find.text("This session can't be kept"));
    });

    testWidgets('Given a 360 px window '
        'When the three session notices show '
        'Then each Dismiss sits beside its words', (tester) async {
      useWindow(tester, const Size(360, 760));
      await _postEveryNotice(tester, await _pump(tester));

      for (final notice in SessionNotice.values) {
        final words = tester.getRect(_noticeWords(notice));
        final dismiss = tester.getRect(
          find.byKey(SignInScreen.dismissFor(notice)),
        );
        // At the row's end, after the words, and centred on them.
        expect(
          dismiss.left,
          greaterThanOrEqualTo(words.right),
          reason: '$notice',
        );
        expect(
          dismiss.center.dy,
          inInclusiveRange(words.top, words.bottom),
          reason: '$notice: words $words, dismiss $dismiss',
        );
        expectTouchHigh(tester, find.byKey(SignInScreen.dismissFor(notice)));
      }
    });

    // The test font draws every glyph a square, about twice a real font's
    // width, so the notices take many more lines here than on a phone and
    // the fold is not where it is there. What is asserted is what holds in
    // any font: each notice is its words and an even margin tall, with no
    // row of its own for Dismiss, and the button scrolls into view.
    testWidgets('Given a 360 px window and the three session notices '
        'When the page is drawn '
        'Then the sign-in button is reachable', (tester) async {
      useWindow(tester, const Size(360, 760));
      await _postEveryNotice(tester, await _pump(tester));

      for (final notice in SessionNotice.values) {
        final card = tester.getRect(find.byKey(SignInScreen.noticeFor(notice)));
        final words = tester.getRect(_noticeWords(notice));
        final reason = '$notice: card $card, words $words';
        expect(
          card.height,
          lessThanOrEqualTo(
            max(
              words.height + 2 * BifrostSpace.s16,
              BifrostSizes.minTarget + 2 * BifrostSpace.s8,
            ),
          ),
          reason: reason,
        );
        expect(
          words.top - card.top,
          moreOrLessEquals(card.bottom - words.bottom, epsilon: 1),
          reason: reason,
        );
      }
      await expectReachable(tester, find.byKey(SignInScreen.submitButton));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Given a 360 px window '
        'When the session is not kept '
        "Then its buttons span the card's whole inner width", (tester) async {
      useWindow(tester, const Size(360, 760));
      await _notKept(tester);

      final card = tester.getRect(_notKeptCard);
      final bar = tester.getRect(_notKeptButtons);
      final icon = tester.getRect(
        find.descendant(
          of: _notKeptCard,
          matching: find.byIcon(BifrostTone.warning.icon),
        ),
      );
      expect(bar.left, card.left + BifrostSpace.s16);
      expect(bar.right, card.right - BifrostSpace.s16);
      expect(bar.left, lessThanOrEqualTo(icon.left), reason: 'not indented');
    });

    // In the test font the two buttons need 426 px: at 500 px the card's
    // inner width (436 px) holds them, and the inner width less the icon's
    // column (404 px), where they were before, does not.
    testWidgets('Given a window that holds both buttons in the card '
        'When the session is not kept '
        'Then its two buttons share a row', (tester) async {
      useWindow(tester, const Size(500, 760));
      await _notKept(tester);

      expect(tester.takeException(), isNull);
      final discard = tester.getRect(find.byKey(SignInScreen.discardButton));
      final keep = tester.getRect(find.byKey(SignInScreen.continueButton));
      expect(
        discard.center.dy,
        moreOrLessEquals(keep.center.dy),
        reason: 'discard $discard, continue $keep',
      );
      expect(discard.right, lessThanOrEqualTo(keep.left));
    });

    testWidgets('Given a 360 px window and text at twice its size '
        'When the session is not kept '
        "Then the notice's buttons wrap and nothing overflows", (tester) async {
      useWindow(tester, const Size(360, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(
        tester,
        adapter: StubHttpAdapter()..on('POST', loginPath, loginCompleted()),
        secureStore: RecordingSecureStore()
          ..failure = const SecureStoreUnavailableException('x'),
      );
      await _fillAndSubmit(tester);

      expect(tester.takeException(), isNull);
      final discard = tester.getRect(find.byKey(SignInScreen.discardButton));
      final keep = tester.getRect(find.byKey(SignInScreen.continueButton));
      // One above the other, each within the window.
      expect(
        discard.top >= keep.bottom || keep.top >= discard.bottom,
        isTrue,
        reason: 'discard $discard, continue $keep',
      );
      for (final rect in [discard, keep]) {
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(360));
      }
    });
  });
}
