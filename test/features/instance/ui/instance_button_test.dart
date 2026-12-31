import 'package:cerberus_ui/app/router.dart';
import 'package:cerberus_ui/app/routes.dart';
import 'package:cerberus_ui/core/session/session_controller.dart';
import 'package:cerberus_ui/features/instance/ui/instance_button.dart';
import 'package:cerberus_ui/features/instance/ui/instance_setup_screen.dart';
import 'package:cerberus_ui/features/preferences/ui/settings_screen.dart';
import 'package:cerberus_ui/features/session/ui/sign_in_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../support/pump_app.dart';

String _location(ProviderContainer container) => container
    .read(routerProvider)
    .routerDelegate
    .currentConfiguration
    .uri
    .toString();

void main() {
  group('InstanceButton', () {
    testWidgets('Given the sign-in screen '
        'When the user chooses the instance button '
        'Then the setup screen takes its place, and cancelling returns to '
        'sign-in (UC-01 AF-06)', (tester) async {
      final container = await pumpCerberusApp(tester);

      expect(
        tester.widget<IconButton>(find.byKey(InstanceButton.button)).tooltip,
        'Instance',
      );
      await tester.tap(find.byKey(InstanceButton.button));
      await tester.pumpAndSettle();

      expect(_location(container), Routes.setup);
      expect(find.byType(InstanceSetupScreen), findsOneWidget);
      // In place of sign-in, not on top of it: nothing lies under the setup
      // screen that a change of instance could take away.
      expect(find.byType(BackButton), findsNothing);

      await tester.tap(find.byKey(InstanceSetupScreen.cancelButton));
      await tester.pumpAndSettle();

      expect(_location(container), Routes.signIn);
      expect(find.byType(SignInScreen), findsOneWidget);
    });

    testWidgets('Given a signed-in user in the settings '
        'When the user chooses the instance button '
        'Then the setup screen opens, remembering the settings, and '
        'cancelling returns there: configuring the instance is offered with '
        'a session too (System Requirements §7)', (tester) async {
      final container = await pumpCerberusApp(tester);
      await container
          .read(sessionProvider.notifier)
          .establish(token: 'token', accountId: 'acct-1');
      await tester.pumpAndSettle();
      container.read(routerProvider).go(Routes.settings);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(InstanceButton.button));
      await tester.pumpAndSettle();

      expect(
        _location(container),
        Routes.carrying(Routes.setup, Routes.settings),
      );
      expect(find.byType(InstanceSetupScreen), findsOneWidget);

      await tester.tap(find.byKey(InstanceSetupScreen.cancelButton));
      await tester.pumpAndSettle();

      expect(_location(container), Routes.settings);
      expect(find.byType(SettingsScreen), findsOneWidget);
    });
  });
}
