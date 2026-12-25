/// The notice that secure storage cannot keep a session (UC-03 AF-05).
///
/// Shown by every screen that completes a login — sign-in, and the challenge
/// whose step 6 stores the token as sign-in does. The user decides whether to
/// continue for this run with the token held in memory, or to give it up.
library;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/notice_card.dart';

/// Asks whether to continue for this run without a kept session.
class SessionNotKeptNotice extends StatelessWidget {
  const SessionNotKeptNotice({
    super.key,
    required this.onContinue,
    required this.onDiscard,
    this.continueKey,
    this.discardKey,
  });

  final VoidCallback onContinue;
  final VoidCallback onDiscard;
  final Key? continueKey;
  final Key? discardKey;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final strong = Theme.of(context).textTheme.titleSmall?.fontWeight;

    return Semantics(
      liveRegion: true,
      child: NoticeCard(
        tone: BifrostTone.info,
        // Not an error: the session is the user's for this run if they want
        // it. The words are a caution, and the icon says so.
        icon: BifrostTone.warning.icon,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.signInSessionNotKeptTitle,
              style: TextStyle(fontWeight: strong),
            ),
            const SizedBox(height: BifrostSpace.s8),
            Text(l10n.signInSessionNotKeptBody),
            const SizedBox(height: BifrostSpace.s12),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: BifrostSpace.s8,
              overflowSpacing: BifrostSpace.s8,
              overflowAlignment: OverflowBarAlignment.end,
              children: [
                TextButton(
                  key: discardKey,
                  onPressed: onDiscard,
                  child: Text(l10n.signInDiscardSession),
                ),
                FilledButton(
                  key: continueKey,
                  onPressed: onContinue,
                  child: Text(l10n.signInContinueForThisRun),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
