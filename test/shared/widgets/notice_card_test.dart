import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:cerberus_ui/app/theme.dart';
import 'package:cerberus_ui/shared/widgets/notice_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/notice.dart';

Future<void> _pump(WidgetTester tester, Widget notice, {ThemeData? theme}) =>
    tester.pumpWidget(
      MaterialApp(
        theme: theme ?? lightTheme,
        home: Scaffold(body: notice),
      ),
    );

/// The colour the card paints behind what it holds.
Color _fill(WidgetTester tester) => tester
    .widget<Material>(
      find
          .descendant(
            of: find.byType(NoticeCard),
            matching: find.byType(Material),
          )
          .first,
    )
    .color!;

/// The colour [text] is drawn in.
Color? _textColour(WidgetTester tester, String text) => tester
    .widget<RichText>(
      find.descendant(of: find.text(text), matching: find.byType(RichText)),
    )
    .text
    .style
    ?.color;

void main() {
  group('NoticeCard', () {
    for (final theme in [lightTheme, darkTheme]) {
      final scheme = theme.colorScheme;
      final colors = theme.extension<BifrostColors>()!;
      final name = theme.brightness.name;

      testWidgets('Given an error notice in the $name theme '
          'When it is drawn '
          'Then it shows an icon beside its words', (tester) async {
        await _pump(
          tester,
          const NoticeCard.error(child: Text('Refused')),
          theme: theme,
        );

        expectNotice(
          tester,
          find.text('Refused'),
          BifrostTone.error.icon,
          live: false,
        );
        expect(_fill(tester), scheme.errorContainer);
        expect(_textColour(tester, 'Refused'), scheme.onErrorContainer);
        expect(
          tester.widget<Icon>(find.byIcon(BifrostTone.error.icon)).color,
          colors.error,
        );
      });

      testWidgets('Given an informational notice in the $name theme '
          'When it is drawn '
          'Then it shows an icon beside its words', (tester) async {
        await _pump(
          tester,
          const NoticeCard.info(child: Text('Signed out')),
          theme: theme,
        );

        expectNotice(
          tester,
          find.text('Signed out'),
          BifrostTone.info.icon,
          live: false,
        );
        expect(_fill(tester), scheme.tertiaryContainer);
        expect(_textColour(tester, 'Signed out'), scheme.onTertiaryContainer);
        expect(
          tester.widget<Icon>(find.byIcon(BifrostTone.info.icon)).color,
          colors.info,
        );
      });
    }

    testWidgets('Given a notice with an icon of its own '
        'When it is drawn '
        "Then that icon takes the tone's place", (tester) async {
      await _pump(
        tester,
        NoticeCard.info(
          icon: BifrostTone.warning.icon,
          child: const Text('Not kept'),
        ),
      );

      expectNotice(
        tester,
        find.text('Not kept'),
        BifrostTone.warning.icon,
        live: false,
      );
      expect(find.byIcon(BifrostTone.info.icon), findsNothing);
    });

    testWidgets('Given a notice '
        'When it is read by assistive technology '
        'Then its words are read and its icon is not', (tester) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, const NoticeCard.error(child: Text('Refused')));

      expect(
        find.descendant(
          of: find.byType(ExcludeSemantics),
          matching: find.byIcon(BifrostTone.error.icon),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel('Refused'), findsOneWidget);
      semantics.dispose();
    });

    testWidgets('Given a one-line notice with an action '
        'When it is drawn '
        "Then the action sits at the row's end, centred on the words, and "
        'the card is no taller than 72 px with its words evenly inside', (
      tester,
    ) async {
      await _pump(
        tester,
        Align(
          alignment: Alignment.topCenter,
          child: NoticeCard.info(
            action: BifrostLinkButton(
              key: const Key('dismiss'),
              onPressed: () {},
              label: const Text('Dismiss'),
            ),
            child: const Text('Ended'),
          ),
        ),
      );

      final card = tester.getRect(find.byType(NoticeCard));
      final words = tester.getRect(find.text('Ended'));
      final action = tester.getRect(find.byKey(const Key('dismiss')));
      expect(action.left, greaterThanOrEqualTo(words.right));
      expect(action.center.dy, moreOrLessEquals(words.center.dy, epsilon: 1));
      expect(card.right - action.right, BifrostSpace.s16);
      expect(action.height, greaterThanOrEqualTo(BifrostSizes.minTarget));
      expect(card.height, lessThanOrEqualTo(72));
      expect(
        words.top - card.top,
        moreOrLessEquals(card.bottom - words.bottom, epsilon: 1),
        reason: 'card $card, words $words',
      );
      expectNotice(
        tester,
        find.text('Ended'),
        BifrostTone.info.icon,
        live: false,
      );
    });

    testWidgets('Given a notice with a footer '
        'When it is drawn '
        "Then the footer spans the card's inner width, under the icon too", (
      tester,
    ) async {
      await _pump(
        tester,
        const NoticeCard.info(
          footer: SizedBox(key: Key('footer'), height: 10),
          child: Text('Not kept'),
        ),
      );

      final card = tester.getRect(find.byType(NoticeCard));
      final footer = tester.getRect(find.byKey(const Key('footer')));
      final icon = tester.getRect(find.byIcon(BifrostTone.info.icon));
      final words = tester.getRect(find.text('Not kept'));
      expect(footer.left, card.left + BifrostSpace.s16);
      expect(footer.right, card.right - BifrostSpace.s16);
      expect(footer.left, lessThanOrEqualTo(icon.left));
      expect(footer.top, greaterThan(words.bottom));
      expect(card.bottom - footer.bottom, BifrostSpace.s16);
    });

    for (final (name, make) in <(String, NoticeCard Function())>[
      (
        'an error',
        () => NoticeCard.error(
          action: const SizedBox(),
          footer: const SizedBox(),
          child: const Text('Refused'),
        ),
      ),
      (
        'an informational',
        () => NoticeCard.info(
          action: const SizedBox(),
          footer: const SizedBox(),
          child: const Text('Not kept'),
        ),
      ),
    ]) {
      test('Given $name notice with both an action and a footer '
          'When it is made '
          'Then it is refused', () {
        expect(make, throwsAssertionError);
      });
    }
  });
}
