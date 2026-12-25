import 'dart:io';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:cerberus_ui/app/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The family a Bifrost theme's text asks for: Geist, from the package.
const _geist = 'packages/bifrost_ui/Geist';

/// Every style of [textTheme], by its name.
Map<String, TextStyle?> _styles(TextTheme textTheme) => {
  'displayLarge': textTheme.displayLarge,
  'displayMedium': textTheme.displayMedium,
  'displaySmall': textTheme.displaySmall,
  'headlineLarge': textTheme.headlineLarge,
  'headlineMedium': textTheme.headlineMedium,
  'headlineSmall': textTheme.headlineSmall,
  'titleLarge': textTheme.titleLarge,
  'titleMedium': textTheme.titleMedium,
  'titleSmall': textTheme.titleSmall,
  'bodyLarge': textTheme.bodyLarge,
  'bodyMedium': textTheme.bodyMedium,
  'bodySmall': textTheme.bodySmall,
  'labelLarge': textTheme.labelLarge,
  'labelMedium': textTheme.labelMedium,
  'labelSmall': textTheme.labelSmall,
};

void main() {
  group('lightTheme and darkTheme', () {
    test('Given the light theme '
        'When its scheme is read '
        'Then the primary is Cerberus violet', () {
      expect(lightTheme.brightness, Brightness.light);
      expect(lightTheme.colorScheme.brightness, Brightness.light);
      expect(lightTheme.colorScheme.primary, BifrostAccents.cerberus.light);
    });

    test('Given the dark theme '
        'When its scheme is read '
        'Then the primary is Cerberus violet', () {
      expect(darkTheme.brightness, Brightness.dark);
      expect(darkTheme.colorScheme.brightness, Brightness.dark);
      expect(darkTheme.colorScheme.primary, BifrostAccents.cerberus.dark);
    });

    test('Given either theme '
        'When its text is read '
        'Then the family is Geist', () {
      for (final (name, theme) in [
        ('light', lightTheme),
        ('dark', darkTheme),
      ]) {
        for (final MapEntry(key: style, value: textStyle) in _styles(
          theme.textTheme,
        ).entries) {
          expect(
            textStyle?.fontFamily,
            _geist,
            reason: 'the $name theme\'s $style',
          );
        }
      }
    });
  });

  group('pubspec.yaml', () {
    test('Given the pubspec '
        'When its fonts are read '
        'Then Roboto is still declared', () {
      final lines = File('pubspec.yaml').readAsLinesSync();
      final flutter = lines.indexOf('flutter:');
      expect(flutter, isNonNegative, reason: 'no top-level flutter: section');
      final section = lines
          .skip(flutter + 1)
          .takeWhile((line) => line.isEmpty || line.startsWith(' '))
          .toList();
      final fonts = section.indexOf('  fonts:');
      expect(fonts, isNonNegative, reason: 'no flutter: fonts: list');
      final families = section
          .skip(fonts + 1)
          .takeWhile((line) => line.isEmpty || line.startsWith('    '))
          .map((line) => RegExp(r'^    - family: (\S+)$').firstMatch(line))
          .nonNulls
          .map((match) => match.group(1));

      expect(families, contains('Roboto'));
    });
  });
}
