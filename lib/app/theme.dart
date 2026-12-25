/// Cerberus' themes, light and dark: Bifrost's, in Cerberus' accent.
///
/// The design system builds each from its own tokens, so neither is derived
/// from the other; it returns the same instance for the same accent.
library;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The light theme.
final ThemeData lightTheme = BifrostTheme.light(
  accent: BifrostAccents.cerberus,
);

/// The dark theme.
final ThemeData darkTheme = BifrostTheme.dark(accent: BifrostAccents.cerberus);
