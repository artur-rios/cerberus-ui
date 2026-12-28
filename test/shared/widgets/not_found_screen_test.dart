import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:cerberus_ui/app/theme.dart';
import 'package:cerberus_ui/l10n/app_localizations.dart';
import 'package:cerberus_ui/shared/widgets/not_found_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('NotFoundScreen', () {
    testWidgets('Given an address that names nothing '
        'When the screen is shown '
        'Then it says so', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: NotFoundScreen(),
        ),
      );

      expect(find.text('Page not found'), findsOneWidget);
      expect(find.text('There is nothing at this address.'), findsOneWidget);
    });

    testWidgets('Given a message page '
        'When it is drawn '
        'Then its icon stands in a disc of the container tone, centred above '
        'its body', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const NotFoundScreen(),
        ),
      );

      final colors = lightTheme.extension<BifrostColors>()!;
      final icon = find.byIcon(Icons.search_off_outlined);
      final disc = find.ancestor(
        of: icon,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).shape == BoxShape.circle &&
              (widget.decoration as BoxDecoration).color == colors.container,
        ),
      );
      expect(disc, findsOneWidget);
      expect(tester.widget<Icon>(icon).color, colors.muted);
      final body = find.text('There is nothing at this address.');
      expect(
        tester.getRect(disc).bottom,
        lessThanOrEqualTo(tester.getRect(body).top),
      );
      expect(
        tester.getRect(disc).center.dx,
        closeTo(tester.getRect(body).center.dx, 0.5),
      );
    });
  });
}
