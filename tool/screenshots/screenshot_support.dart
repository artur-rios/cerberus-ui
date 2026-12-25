import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bifrost_ui/testing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Which set of screenshots a run writes: `--dart-define=SHOTS=<set>`, and
/// `after` when the flag is absent.
const String screenshotSet = String.fromEnvironment(
  'SHOTS',
  defaultValue: 'after',
);

/// The name a theme goes by in a capture's file and in a recorded fault.
String themeName(Brightness brightness) =>
    brightness == Brightness.dark ? 'dark' : 'light';

/// The name a capture's file and its faults go by: `<name>_<theme>_<width>`.
String captureName(String name, Brightness brightness, int width) =>
    '${name}_${themeName(brightness)}_$width';

// --- Fonts ------------------------------------------------------------------

Future<void>? _fontsLoading;

/// The families a capture cannot do without: Geist, the theme's text (under
/// the name the theme asks for, of the package `bifrost_ui`), Roboto, the
/// fallback the application still declares and bundles, and the Material
/// icons.
const List<String> _requiredFamilies = <String>[
  'packages/bifrost_ui/Geist',
  'Roboto',
  'MaterialIcons',
];

/// Loads every font family of the application's `FontManifest.json`, so text
/// is drawn with letters and icons with glyphs instead of the test engine's
/// boxes: Bifrost's `loadBifrostFonts` loads them all (Geist and JetBrains
/// Mono from the package, Roboto from `assets/fonts`, and the Material
/// icons). Fails unless each of the required families is in the manifest.
/// Call it once, before the first frame; calling it again does nothing more.
///
/// The one place the fonts are chosen.
Future<void> loadScreenshotFonts() => _fontsLoading ??= _loadFonts();

Future<void> _loadFonts() async {
  final manifest = json.decode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<Object?>;
  final families = {
    for (final entry in manifest.cast<Map<String, Object?>>())
      entry['family']! as String,
  };

  for (final family in _requiredFamilies) {
    if (!families.contains(family)) {
      throw StateError(
        'The font family $family is not in the FontManifest.json '
        '(found: ${families.join(', ')}).',
      );
    }
  }

  await loadBifrostFonts();
}

// --- Captures ---------------------------------------------------------------

File _captureFile(String name, Brightness brightness, int width) => File(
  'build/screenshots/$screenshotSet/'
  '${captureName(name, brightness, width)}.png',
);

/// Deletes the file the capture [name] would be written to, so that a capture
/// that fails leaves no image of an earlier run behind it. Call it before the
/// screen is pumped.
void discardCapture(String name, Brightness brightness, int width) {
  final file = _captureFile(name, brightness, width);
  if (file.existsSync()) file.deleteSync();
}

/// Fails at once unless the run started at the repository's root: the
/// captures and the lists of faults are written to `build/screenshots/`,
/// relative to the directory the run started in.
void requireRepositoryRoot() {
  final pubspec = File('pubspec.yaml');
  if (!pubspec.existsSync() ||
      !pubspec.readAsStringSync().contains(
        RegExp(r'^name: cerberus_ui$', multiLine: true),
      ) ||
      !File('tool/screenshots/capture_test.dart').existsSync()) {
    throw StateError(
      'Run the screenshot harness from the root of cerberus-ui (where '
      'pubspec.yaml is), not from ${Directory.current.path}: '
      'flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=<set>',
    );
  }
}

/// The element at the end of the tree's first-child chain: under the app's
/// Theme whatever the widgets in between are.
Element _leaf(WidgetTester tester) {
  Element leaf = tester.binding.rootElement!;
  var more = true;
  while (more) {
    more = false;
    leaf.visitChildren((child) {
      if (!more) {
        leaf = child;
        more = true;
      }
    });
  }
  return leaf;
}

/// Writes what the pumped window shows to
/// `build/screenshots/<set>/<name>_<theme>_<width>.png`, at one pixel per
/// logical pixel. Fails unless the app resolved the [brightness] asked for:
/// the capture would be written under the wrong name.
Future<void> capture(
  WidgetTester tester,
  String name,
  Brightness brightness,
) async {
  // Gives anything still loading the real time it needs, which
  // `pumpAndSettle` does not wait for.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  await tester.pump();

  final view = tester.view;
  final size = view.physicalSize / view.devicePixelRatio;
  final resolved = Theme.of(_leaf(tester)).brightness;
  if (resolved != brightness) {
    throw StateError(
      'The capture "$name" asked for the ${themeName(brightness)} theme (the '
      "stored theme preference), but the app's tree resolved the "
      '${themeName(resolved)} one.',
    );
  }
  final file = _captureFile(name, resolved, size.width.round());
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;

  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & size, pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    if (bytes == null) {
      throw StateError('Encoding ${file.path} as a PNG gave no bytes.');
    }
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes.buffer.asUint8List());
  });
}

// --- Faults -----------------------------------------------------------------
//
// Two lists, kept apart on purpose. A layout overflow is a fault of the look,
// and the image shows where it is: the capture is written with the overflow's
// stripes in it, the screen is listed in `overflows.txt`, and the run goes
// on. Anything else a screen throws, and anything a capture itself throws, is
// a capture that cannot be trusted: it is listed in `exceptions.txt` and
// fails its test. Neither file exists unless something was listed in it.

File _faultFile(String name) => File('build/screenshots/$screenshotSet/$name');

final File _exceptionsFile = _faultFile('exceptions.txt');
final File _overflowsFile = _faultFile('overflows.txt');

int _exceptions = 0;
int _overflows = 0;

/// Deletes the set's `exceptions.txt` and `overflows.txt`, so an old run's
/// are never mistaken for this one's. Call it at the start of a run.
void clearRecordedFaults() {
  _exceptions = 0;
  _overflows = 0;
  for (final file in <File>[_exceptionsFile, _overflowsFile]) {
    if (file.existsSync()) file.deleteSync();
  }
}

void _append(File file, String line) {
  file.parent.createSync(recursive: true);
  file.writeAsStringSync('$line\n', mode: FileMode.append);
}

/// Whether [details] is a layout overflow: the report a render object makes
/// when it is laid out larger than the room it was given ("A RenderFlex
/// overflowed by 98 pixels on the right."), and nothing else that happens to
/// use the word.
bool isOverflow(FlutterErrorDetails details) {
  final exception = details.exception;
  return exception is FlutterError &&
      RegExp(r'^A Render\w+ overflowed by ').hasMatch(exception.message);
}

/// The first line of [error] and, for an error the framework reports, the
/// widget that caused it, with the package and file it was created in when
/// the report says.
String describeFault(Object error, {FlutterErrorDetails? details}) {
  final lines = (details?.toString() ?? error.toString()).split('\n');
  final first = (details?.exceptionAsString() ?? error.toString())
      .split('\n')
      .first;
  final buffer = StringBuffer(first);
  final marker = lines.indexWhere(
    (line) => line.contains('error-causing widget was'),
  );

  if (marker >= 0 && marker + 1 < lines.length) {
    buffer.write(' | ${lines[marker + 1].trim()}');
    final created = lines
        .skip(marker + 1)
        .take(3)
        .map(
          (line) =>
              RegExp(r'[\w.-]+/lib/\S+:\d+:\d+').firstMatch(line)?.group(0),
        )
        .nonNulls;
    if (created.isNotEmpty) buffer.write(' at ${created.first}');
  }
  return buffer.toString();
}

/// Lists a layout overflow of the capture [capture] in `overflows.txt`.
void recordOverflow(String capture, FlutterErrorDetails details) {
  _append(
    _overflowsFile,
    '$capture: ${describeFault(details.exception, details: details)}',
  );
  _overflows++;
}

/// Lists a fault of the capture [capture] in `exceptions.txt`.
void recordException(String capture, String description) {
  _append(_exceptionsFile, '$capture: $description');
  _exceptions++;
}

/// Says loudly, at the end of a run, how many captures overflowed and how
/// many faults were recorded, and where each list is.
void reportRecordedFaults() {
  if (_overflows > 0) {
    // ignore: avoid_print
    print(
      '--- $_overflows layout overflow(s), drawn in their captures: '
      '${_overflowsFile.absolute.path}',
    );
  }
  if (_exceptions > 0) {
    // ignore: avoid_print
    print(
      '!!! $_exceptions exception(s) while capturing: '
      '${_exceptionsFile.absolute.path}',
    );
  }
}
