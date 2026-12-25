/// The frame of every page, and the bar above it.
library;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import 'brand.dart';

/// Cerberus' brand above one centred panel that holds [child], at most
/// [BifrostSizes.formMax] wide, the two scrolling as one page. From the
/// medium window class up the panel floats on the ground; in a compact window
/// it runs edge to edge on the page's own colour.
///
/// The body of a page's own `Scaffold`: its bar, the page's title and actions
/// in it, stays the page's (see [pageFrameBar]).
class PageFrame extends StatelessWidget {
  const PageFrame({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final compact = context.bifrostWindowClass == BifrostWindowClass.compact;
    final inset = context.bifrostPageInset;

    // The same widgets in every window, so that a form keeps what was typed
    // in it, and its focus, when the window crosses from a phone's width to a
    // desktop's.
    return ColoredBox(
      color: pageFrameGround(context),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 0 : inset,
              vertical: inset,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: BifrostSizes.formMax),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Center(child: CerberusBrand()),
                  const SizedBox(height: BifrostSpace.s24),
                  BifrostPanel(
                    floating: !compact,
                    child: Padding(
                      padding: EdgeInsets.all(inset),
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The colour around the frame's panel: the ground from the medium window
/// class up, and the page's own colour in a compact window, where the panel
/// runs edge to edge.
Color pageFrameGround(BuildContext context) {
  final colors = BifrostColors.of(context);
  return context.bifrostWindowClass == BifrostWindowClass.compact
      ? colors.background
      : colors.ground;
}

/// The app bar of a page framed by [PageFrame], with [title], and [leading],
/// [actions] and [automaticallyImplyLeading] as an [AppBar] takes them.
///
/// Where the frame floats its panel on the ground, the bar is painted that
/// ground and stays flat when the page scrolls under it, so the page reads as
/// one ground with the bar's title and buttons above the panel; the status
/// bar's icons follow, as the [AppBar] draws them for its colour. In a compact
/// window, where the frame runs edge to edge, it is the theme's bar.
AppBar pageFrameBar(
  BuildContext context, {
  required Widget title,
  Widget? leading,
  List<Widget>? actions,
  bool automaticallyImplyLeading = true,
}) {
  if (context.bifrostWindowClass == BifrostWindowClass.compact) {
    return AppBar(
      title: title,
      leading: leading,
      actions: actions,
      automaticallyImplyLeading: automaticallyImplyLeading,
    );
  }

  return AppBar(
    title: title,
    leading: leading,
    actions: actions,
    automaticallyImplyLeading: automaticallyImplyLeading,
    backgroundColor: pageFrameGround(context),
    elevation: 0,
    scrolledUnderElevation: 0,
  );
}
