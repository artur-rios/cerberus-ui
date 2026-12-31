import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:cerberus_ui/features/instance/ui/instance_starting_screen.dart';
import 'package:cerberus_ui/l10n/app_localizations.dart';
import 'package:cerberus_ui/shared/widgets/page_frame.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('InstanceStartingScreen', () {
    testWidgets('Given the build\'s address being checked at start '
        'When the screen is shown '
        'Then it says the instance is being checked, in the page\'s frame, '
        'and shows nothing else: no address, no form (UC-01 AF-04)', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: InstanceStartingScreen(),
        ),
      );
      await tester.pump();

      final progress = find.byKey(InstanceStartingScreen.progress);
      expect(tester.widget(progress), isA<BifrostLoadingState>());
      expect(
        find.descendant(
          of: progress,
          matching: find.text('Checking the instance…'),
        ),
        findsOneWidget,
      );
      expect(
        find.ancestor(of: progress, matching: find.byType(PageFrame)),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.textContaining('https://'), findsNothing);
    });
  });
}
