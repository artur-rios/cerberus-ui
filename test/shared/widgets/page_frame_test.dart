import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:cerberus_ui/app/router.dart';
import 'package:cerberus_ui/app/routes.dart';
import 'package:cerberus_ui/app/theme.dart';
import 'package:cerberus_ui/core/config/preferences.dart';
import 'package:cerberus_ui/core/session/session_controller.dart';
import 'package:cerberus_ui/core/storage/preferences_store.dart';
import 'package:cerberus_ui/core/storage/secure_store.dart';
import 'package:cerberus_ui/features/session/data/session_repository.dart';
import 'package:cerberus_ui/l10n/app_localizations.dart';
import 'package:cerberus_ui/shared/widgets/brand.dart';
import 'package:cerberus_ui/shared/widgets/page_frame.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fake_session_repository.dart';
import '../../support/pump_app.dart';
import '../../support/recording_stores.dart';
import '../../support/window.dart';

/// Pumps [child] framed, under a bar, in a window [size] wide and high.
Future<void> _pumpFramed(
  WidgetTester tester,
  Size size, {
  Widget child = const Text('The form'),
}) {
  useWindow(tester, size);
  return tester.pumpWidget(
    MaterialApp(
      theme: lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(
        builder: (context) => Scaffold(
          appBar: pageFrameBar(context, title: const Text('Page')),
          body: PageFrame(child: child),
        ),
      ),
    ),
  );
}

final _panel = find.byType(BifrostPanel);
final _bar = find.byType(AppBar);

/// The colour the bar paints behind its title.
Color _barColour(WidgetTester tester) => tester
    .widget<Material>(
      find.descendant(of: _bar, matching: find.byType(Material)).first,
    )
    .color!;

/// The colour the panel paints behind what it holds.
Color _panelColour(WidgetTester tester) => tester
    .widget<Material>(
      find.descendant(of: _panel, matching: find.byType(Material)).first,
    )
    .color!;

/// The colour the frame paints around the panel.
Color _groundColour(WidgetTester tester) => tester
    .widget<ColoredBox>(
      find
          .descendant(
            of: find.byType(PageFrame),
            matching: find.byType(ColoredBox),
          )
          .first,
    )
    .color;

void main() {
  group('PageFrame', () {
    testWidgets('Given a 360 px window '
        'When a page is framed '
        'Then its panel runs edge to edge', (tester) async {
      await _pumpFramed(tester, const Size(360, 760));

      expect(tester.getRect(_panel).left, 0);
      expect(tester.getSize(_panel).width, 360);
      expect(tester.widget<BifrostPanel>(_panel).floating, isFalse);
      expect(
        _groundColour(tester),
        lightTheme.extension<BifrostColors>()!.background,
      );
    });

    testWidgets('Given a 1440 px window '
        'When a page is framed '
        'Then its panel is a form wide and centred', (tester) async {
      await _pumpFramed(tester, const Size(1440, 900));

      final panel = tester.getRect(_panel);
      expect(panel.width, BifrostSizes.formMax);
      expect(panel.left, closeTo(1440 - panel.right, 0.01));
      expect(tester.widget<BifrostPanel>(_panel).floating, isTrue);
    });

    testWidgets('Given a page '
        'When it is framed '
        'Then the brand, the app title, stands centred above the panel', (
      tester,
    ) async {
      await _pumpFramed(tester, const Size(1440, 900));

      final brand = tester.getRect(find.byType(CerberusBrand));
      final panel = tester.getRect(_panel);
      expect(
        find.descendant(
          of: find.byType(CerberusBrand),
          matching: find.text('Cerberus'),
        ),
        findsOneWidget,
      );
      expect(brand.bottom, lessThanOrEqualTo(panel.top));
      expect(brand.center.dx, closeTo(panel.center.dx, 0.01));
    });

    testWidgets('Given a 1440 px window '
        'When the bar is drawn '
        "Then it is the ground's colour", (tester) async {
      await _pumpFramed(tester, const Size(1440, 900));

      final ground = lightTheme.extension<BifrostColors>()!.ground;
      expect(_groundColour(tester), ground);
      expect(_barColour(tester), ground);
      final bar = tester.widget<AppBar>(_bar);
      expect(bar.elevation, 0);
      expect(bar.scrolledUnderElevation, 0);
    });

    testWidgets('Given a 360 px window '
        'When the bar is drawn '
        "Then it is the page's own colour, as the panel runs edge to edge", (
      tester,
    ) async {
      await _pumpFramed(tester, const Size(360, 760));

      expect(
        _barColour(tester),
        lightTheme.extension<BifrostColors>()!.background,
      );
    });

    testWidgets('Given a page taller than its window '
        'When it is framed '
        'Then the brand and the panel scroll as one page', (tester) async {
      await _pumpFramed(
        tester,
        const Size(360, 640),
        child: const SizedBox(height: 2000, child: Text('Tall')),
      );

      expect(
        find.descendant(
          of: find.byType(PageFrame),
          matching: find.byType(Scrollable),
        ),
        findsOneWidget,
      );
      final before = tester.getRect(find.byType(CerberusBrand)).top;
      await tester.dragFrom(const Offset(180, 400), const Offset(0, -300));
      await tester.pumpAndSettle();

      expect(
        tester.getRect(find.byType(CerberusBrand)).top,
        lessThan(before - 200),
      );
    });

    testWidgets('Given a 1440 px window '
        'When the pointer scrolls over the ground beside the panel '
        'Then the page scrolls', (tester) async {
      await _pumpFramed(
        tester,
        const Size(1440, 900),
        child: const SizedBox(height: 2000, child: Text('Tall')),
      );
      final beside = Offset(tester.getRect(_panel).left / 2, 450);
      expect(beside.dx, lessThan(tester.getRect(_panel).left - 100));

      final before = tester.getRect(find.byType(CerberusBrand)).top;
      final pointer = TestPointer(1, PointerDeviceKind.mouse)..hover(beside);
      await tester.sendEventToBinding(pointer.scroll(const Offset(0, 300)));
      await tester.pumpAndSettle();

      expect(
        tester.getRect(find.byType(CerberusBrand)).top,
        lessThan(before - 200),
      );
    });

    testWidgets('Given a 1440 px window '
        'When a page is framed '
        'Then its scroll view is as wide as the window', (tester) async {
      await _pumpFramed(tester, const Size(1440, 900));

      final scrollView = find.descendant(
        of: find.byType(PageFrame),
        matching: find.byType(Scrollable),
      );
      expect(tester.getSize(scrollView).width, 1440);
      // The short page still stands centred below the bar.
      final top = tester.getRect(find.byType(CerberusBrand)).top;
      final bottom = tester.getRect(_panel).bottom;
      final body = (tester.getRect(_bar).bottom + 900) / 2;
      expect((top + bottom) / 2, closeTo(body, 0.5));
    });

    for (final (chosen, platform, colours) in [
      (ThemeMode.dark, Brightness.light, darkTheme),
      (ThemeMode.light, Brightness.dark, lightTheme),
    ]) {
      testWidgets('Given the ${chosen.name} theme on a ${platform.name} '
          'platform '
          'When a page is framed '
          'Then the ground, the bar and the panel are ${chosen.name}', (
        tester,
      ) async {
        useWindow(tester, const Size(1440, 900));
        tester.platformDispatcher.platformBrightnessTestValue = platform;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        final preferences = RecordingPreferencesStore()
          ..values[PreferenceKey.themeMode] = chosen.name;
        final container = await pumpCerberusApp(
          tester,
          preferences: preferences,
        );
        await container.read(preferencesProvider.notifier).restore();
        await tester.pumpAndSettle();

        final expected = colours.extension<BifrostColors>()!;
        expect(_groundColour(tester), expected.ground);
        expect(_barColour(tester), expected.ground);
        expect(_panelColour(tester), expected.background);
      });
    }
  });

  group('Every page', () {
    /// Each page of the application, reached as a person reaches it.
    final pages = <String, Future<void> Function(WidgetTester tester)>{
      'setup': (tester) => pumpCerberusApp(tester, instance: ''),
      'starting': (tester) => pumpCerberusApp(
        tester,
        secureStore: RecordingSecureStore()
          ..values[SecureKey.sessionToken] = 'stored-token',
        restoreSession: true,
        settle: false,
        overrides: [
          sessionRepositoryProvider.overrideWithValue(
            FakeSessionRepository()..pendingVerification = Completer(),
          ),
        ],
      ),
      'sign-in': (tester) => pumpCerberusApp(tester),
      'challenge': (tester) async {
        final container = await pumpCerberusApp(tester);
        container
            .read(sessionProvider.notifier)
            .challenge(challengeToken: 'challenge', methods: const ['App']);
        container.read(routerProvider).go(Routes.challenge);
        await tester.pumpAndSettle();
      },
      'unavailable': (tester) async {
        final container = await pumpCerberusApp(tester);
        await container
            .read(sessionProvider.notifier)
            .establish(token: 'token', accountId: 'acct-1');
        await tester.pumpAndSettle();
      },
      'not-found': (tester) async {
        final container = await pumpCerberusApp(tester);
        await container
            .read(sessionProvider.notifier)
            .establish(token: 'token', accountId: 'acct-1');
        await tester.pumpAndSettle();
        container.read(routerProvider).go('/no/such/route');
        await tester.pumpAndSettle();
      },
      'settings': (tester) async {
        final container = await pumpCerberusApp(tester);
        await container
            .read(sessionProvider.notifier)
            .establish(token: 'token', accountId: 'acct-1');
        await tester.pumpAndSettle();
        container.read(routerProvider).go(Routes.settings);
        await tester.pumpAndSettle();
      },
    };

    for (final MapEntry(key: name, value: open) in pages.entries) {
      testWidgets('Given the $name page '
          'When it is framed '
          'Then there is one Scaffold, its body the frame under a bar', (
        tester,
      ) async {
        await open(tester);

        expect(find.byType(Scaffold), findsOneWidget);
        expect(find.byType(PageFrame), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(Scaffold),
            matching: find.byType(PageFrame),
          ),
          findsOneWidget,
        );
        expect(_bar, findsOneWidget);
        // The tree goes before the test ends, and with it the animations a
        // page in progress keeps.
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });
}
