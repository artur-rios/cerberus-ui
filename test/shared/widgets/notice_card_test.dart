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
          const NoticeCard(tone: BifrostTone.error, child: Text('Refused')),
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
          const NoticeCard(tone: BifrostTone.info, child: Text('Signed out')),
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
        NoticeCard(
          tone: BifrostTone.info,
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
      await _pump(
        tester,
        const NoticeCard(tone: BifrostTone.error, child: Text('Refused')),
      );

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

    for (final tone in [
      BifrostTone.neutral,
      BifrostTone.success,
      BifrostTone.warning,
    ]) {
      testWidgets('Given the ${tone.name} tone, which no notice here uses '
          'When a notice is made in it '
          'Then it is refused', (tester) async {
        expect(
          () => NoticeCard(tone: tone, child: const Text('x')),
          throwsAssertionError,
        );
      });
    }
  });
}
