/// A screen that states one thing: a refusal, an absence, a missing feature.
library;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'page_frame.dart';

/// An icon in a disc and a body centred in the page's frame, the title in
/// its bar, readable at every width (NFR-12).
class MessageScreen extends StatelessWidget {
  const MessageScreen({
    required this.icon,
    required this.title,
    required this.body,
    this.actions = const [],
    super.key,
  });

  final IconData icon;
  final String title;
  final String body;

  /// What the user can do from here, in the app bar — signing out, for a
  /// signed-in user the guard sent here.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = BifrostColors.of(context);

    // Bifrost's empty state, without its title: the page has none but its
    // bar's, and the state view requires one.
    return Scaffold(
      appBar: pageFrameBar(context, title: Text(title), actions: actions),
      body: PageFrame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.container,
                  shape: BoxShape.circle,
                ),
                child: SizedBox.square(
                  dimension: BifrostSizes.control,
                  child: Icon(icon, color: colors.muted),
                ),
              ),
            ),
            const SizedBox(height: BifrostSpace.s12),
            Text(
              body,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
