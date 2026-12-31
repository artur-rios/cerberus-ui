/// What the starting route shows while the instance the build names is asked
/// whether it is ready (UC-01 AF-04, `/starting`).
///
/// It shows no address and no form: when the instance is ready the setup
/// screen is skipped, and when it is not, the setup screen says so.
library;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/page_frame.dart';

/// Holds the start while the build's instance is checked.
class InstanceStartingScreen extends StatelessWidget {
  const InstanceStartingScreen({super.key});

  static const progress = Key('instance-starting.progress');

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: pageFrameBar(context, title: Text(l10n.startingTitle)),
      body: PageFrame(
        child: BifrostLoadingState(key: progress, label: l10n.setupChecking),
      ),
    );
  }
}
