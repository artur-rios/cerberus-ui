/// The one look of the application's notices.
library;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A notice on a page: the tone's icon at the start, and [child], its words,
/// beside it, on the tone's container colour from the theme and in its
/// on-container colour.
///
/// The icon has no label of its own: the words beside it say what it says,
/// so assistive technology reads the words only. Whether the notice is
/// announced when it appears is its owner's to say, with a live region
/// around it.
///
/// Two tones, the two the theme pairs a container with that the notices
/// here use: [NoticeCard.error] (`errorContainer`) and [NoticeCard.info]
/// (`tertiaryContainer`, the info tint). The theme gives success and warning
/// no container pair, and no notice is neutral, so there is no constructor
/// for those. [icon] replaces the tone's icon.
///
/// Where its actions go, a notice says, in one of these ways only:
/// - a single [action] sits at the row's end, beside the words and centred
///   on them, so that a notice of one line and a link is no taller than the
///   link's tap target and an even margin above and below;
/// - a [footer], a row of buttons, sits under the words across the card's
///   whole inner width, under the icon too, so that two buttons have the
///   room the icon's column would take from them;
/// - an action that belongs under a title and a message stays in [child],
///   on the words' keyline.
class NoticeCard extends StatelessWidget {
  /// A notice that something failed.
  const NoticeCard.error({
    required this.child,
    this.icon,
    this.action,
    this.footer,
    super.key,
  }) : assert(action == null || footer == null, _actionOrFooter),
       tone = BifrostTone.error;

  /// A notice that informs.
  const NoticeCard.info({
    required this.child,
    this.icon,
    this.action,
    this.footer,
    super.key,
  }) : assert(action == null || footer == null, _actionOrFooter),
       tone = BifrostTone.info;

  /// [BifrostTone.error] or [BifrostTone.info].
  final BifrostTone tone;
  final Widget child;

  /// Replaces the icon of the [tone].
  final IconData? icon;

  /// The notice's one action, at the row's end, beside the words.
  final Widget? action;

  /// The notice's buttons, under the words, across the whole inner width.
  final Widget? footer;

  /// Why a notice takes an [action] or a [footer], not both: each sets the
  /// card's margins its own way.
  static const _actionOrFooter =
      'A notice takes an action or a footer, not both: the action halves '
      "the card's padding above and below, which the footer does not.";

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
    final action = this.action;
    final footer = this.footer;

    Widget words = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: line > _mark ? (line - _mark) / 2 : 0),
          child: ExcludeSemantics(
            child: Icon(
              icon ?? tone.icon,
              size: _mark,
              color: tone.colorIn(BifrostColors.of(context)),
            ),
          ),
        ),
        const SizedBox(width: BifrostSpace.s12),
        Expanded(child: child),
      ],
    );
    if (action != null) {
      // The action's tap target is taller than a line, so the row is
      // centred on it. The card's padding above and below is halved, and
      // the other half pads the words: words taller than the target keep
      // the card's full margin, and shorter ones sit as far from the top as
      // from the bottom.
      words = Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: _half),
              child: words,
            ),
          ),
          const SizedBox(width: BifrostSpace.s12),
          action,
        ],
      );
    }

    // A Material, not a painted box, so that the ink of a button inside
    // shows on the fill.
    return Material(
      color: fill,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(BifrostRadius.card)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: BifrostSpace.s16,
          vertical: action == null ? BifrostSpace.s16 : _half,
        ),
        child: DefaultTextStyle.merge(
          style: style,
          child: IconTheme.merge(
            data: IconThemeData(color: on),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                words,
                if (footer != null) ...[
                  const SizedBox(height: BifrostSpace.s12),
                  footer,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Half the card's padding, above and below a row with an [action].
  static const _half = BifrostSpace.s8;
}
