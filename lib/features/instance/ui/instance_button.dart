/// The way to the instance setup screen once an instance is adopted
/// (UC-01 AF-06).
library;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../l10n/app_localizations.dart';

/// Opens the setup screen, to see or change the instance in use.
///
/// The setup screen replaces the page rather than covering it: changing the
/// instance ends the session, and a page under it that needs one would take
/// the setup screen away with it half-way through. Where the user was is
/// carried instead, for the screen's way back.
class InstanceButton extends StatelessWidget {
  const InstanceButton({super.key});

  static const button = Key('instance.open');

  @override
  Widget build(BuildContext context) => IconButton(
    key: button,
    tooltip: AppLocalizations.of(context).setupAction,
    icon: const Icon(Icons.dns_outlined),
    onPressed: () => context.go(
      Routes.carrying(
        Routes.setup,
        Routes.rememberFrom(GoRouterState.of(context).uri),
      ),
    ),
  );
}
