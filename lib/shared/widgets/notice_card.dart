/// The one look of the application's notices.
library;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A notice on a page: the [tone]'s icon at the start, and [child], its
/// words and any action on them, beside it, on the tone's container colour
/// from the theme and in its on-container colour.
///
/// The icon has no label of its own: the words beside it say what it says,
/// so assistive technology reads the words only. Whether the notice is
/// announced when it appears is its owner's to say, with a live region
/// around it.
///
/// Two tones, the two the theme pairs a container with that the notices
/// here use: [BifrostTone.error] (`errorContainer`) and [BifrostTone.info]
/// (`tertiaryContainer`, the info tint). The theme gives success and warning
/// no container pair, and no notice is neutral, so the other tones are
/// refused. [icon] replaces the tone's icon.
class NoticeCard extends StatelessWidget {
  const NoticeCard({
    required this.tone,
    required this.child,
    this.icon,
    super.key,
  }) : assert(
         tone == BifrostTone.error || tone == BifrostTone.info,
         'A notice is an error or informational: the theme has a container '
         'pair for those two tones only.',
       );

  final BifrostTone tone;
  final Widget child;

  /// Replaces the icon of the [tone].
  final IconData? icon;

  /// The icon's size, a step of the spacing scale.
  static const _mark = BifrostSpace.s20;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (fill, on) = tone == BifrostTone.error
        ? (scheme.errorContainer, scheme.onErrorContainer)
        : (scheme.tertiaryContainer, scheme.onTertiaryContainer);
    final style = theme.textTheme.bodyMedium!.copyWith(color: on);
    // The icon sits on the words' first line, whatever the text's size.
    final line =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) *
        (style.height ?? 1);

    // A Material, not a painted box, so that the ink of a button inside
    // shows on the fill.
    return Material(
      color: fill,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(BifrostRadius.card)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(BifrostSpace.s16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(
                top: line > _mark ? (line - _mark) / 2 : 0,
              ),
              child: ExcludeSemantics(
                child: Icon(
                  icon ?? tone.icon,
                  size: _mark,
                  color: tone.colorIn(BifrostColors.of(context)),
                ),
              ),
            ),
            const SizedBox(width: BifrostSpace.s12),
            Expanded(
              child: DefaultTextStyle.merge(
                style: style,
                child: IconTheme.merge(
                  data: IconThemeData(color: on),
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
