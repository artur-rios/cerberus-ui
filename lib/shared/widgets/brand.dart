/// Cerberus' brand, above every page's panel.
library;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// Cerberus' mark: the lock on its dark tile, copied from Bifrost's rendered
/// logo set (`logos/cerberus/dist/flutter`) into `assets/brand/` (`mark.png`,
/// with its 2.0x and 3.0x variants). The tile is the same in both themes, so
/// one image serves the light and the dark one.
const ImageProvider cerberusMark = AssetImage('assets/brand/mark.png');

/// The mark, then the application's name in the title style.
class CerberusBrand extends StatelessWidget {
  const CerberusBrand({super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Image(
          key: Key('brand.mark'),
          image: cerberusMark,
          width: BifrostSpace.s32,
          height: BifrostSpace.s32,
          // The name says it.
          excludeFromSemantics: true,
        ),
        const SizedBox(width: BifrostSpace.s12),
        Flexible(
          child: Text(
            AppLocalizations.of(context).appTitle,
            key: const Key('brand.name'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ],
    );
  }
}
