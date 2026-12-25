/// Cerberus' brand, above every page's panel.
library;

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// The application's name, in the title style.
class CerberusBrand extends StatelessWidget {
  const CerberusBrand({super.key});

  @override
  Widget build(BuildContext context) {
    // A row, so that the mark can stand before the name.
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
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
