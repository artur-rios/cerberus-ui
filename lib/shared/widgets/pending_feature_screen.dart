/// Stands in for a screen whose use case is not implemented yet.
///
/// For a route the guard sends people to before the use case behind it
/// exists, so that a build stays navigable; the use case replaces the route's
/// builder with the real screen. No route uses it today: setup, the one that
/// did, is UC-01's screen now.
library;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'message_screen.dart';

/// States that this screen is not in this version yet.
class PendingFeatureScreen extends StatelessWidget {
  const PendingFeatureScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return MessageScreen(
      icon: Icons.construction_outlined,
      title: l10n.appTitle,
      body: l10n.pendingFeatureBody,
    );
  }
}
