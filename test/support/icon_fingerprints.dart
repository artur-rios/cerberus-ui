/// Cerberus' icon set, pinned by length and fingerprint, so a test that needs
/// nothing outside this repository can tell the logo from Flutter's
/// placeholder (or from any other file put in its place). The fingerprint is
/// 64-bit FNV-1a, written out below: it tells files apart, it is no security
/// check, and it keeps this file free of a cryptographic package, which only
/// `lib/core/crypto` may import (CONTRIBUTING.md).
///
/// Linux has no runner icon: its package installs `web/icons/Icon-512.png`
/// as the application's icon (`packaging/linux/build_deb.sh`).
///
/// The files come from the design system: Bifrost renders them into
/// `logos/cerberus/dist/` and this repository keeps a byte-for-byte copy of
/// each ([iconSources] says which file goes where; the app does not fetch them
/// at build time). The table below was generated from that `dist/`, not from
/// the copies, at the Bifrost commit [iconSetCommit] names, so the tests show
/// each copy is still Bifrost's file.
///
/// When Bifrost renders the set again: copy the files of its
/// `logos/cerberus/dist/` here as [iconSources] maps them, then refresh the
/// table (between the markers below) with, from this repository's root and
/// with Bifrost's checkout beside it:
///
///     dart run test/support/icon_fingerprints.dart --write [<dist>]
///     dart format test/support/icon_fingerprints.dart
///
/// `<dist>` defaults to `../bifrost/logos/cerberus/dist`. Without `--write` it
/// prints the table instead of rewriting this file.
library;

import 'dart:io';

void main(List<String> arguments) {
  final paths = arguments.where((a) => !a.startsWith('--')).toList();
  final dist = paths.isEmpty ? '../bifrost/logos/cerberus/dist' : paths.first;
  final commit = Process.runSync('git', [
    '-C',
    dist,
    'log',
    '-1',
    '--format=%H',
    '--',
    '.',
  ]).stdout.toString().trim();

  final table = StringBuffer()
    ..writeln(
      '/// The Bifrost commit whose `logos/cerberus/dist/` the table was',
    )
    ..writeln('/// generated from.')
    ..writeln("const iconSetCommit = '$commit';")
    ..writeln()
    ..writeln(
      "/// Each file's path here to the length and fingerprint of Bifrost's.",
    )
    ..writeln('const iconFingerprints = <String, ({int length, String fnv})>{');
  for (final MapEntry(key: path, value: source) in iconSources.entries) {
    final bytes = File('$dist/$source').readAsBytesSync();
    table.writeln(
      "  '$path': (length: ${bytes.length}, fnv: '${fingerprint(bytes)}'),",
    );
  }
  table.writeln('};');

  if (!arguments.contains('--write')) {
    stdout.write(table);
    return;
  }
  final file = File('test/support/icon_fingerprints.dart');
  final source = file.readAsStringSync();
  const begin = '// BEGIN TABLE\n';
  const end = '// END TABLE';
  final start = source.lastIndexOf(begin);
  final stop = source.lastIndexOf(end);
  file.writeAsStringSync(
    '${source.substring(0, start + begin.length)}$table'
    '${source.substring(stop)}',
  );
}

/// The Android densities, from the smallest.
const androidDensities = ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'];

/// The Android layers of each density: the legacy icon, then the adaptive
/// icon's foreground and monochrome layers.
const androidLayers = [
  'ic_launcher',
  'ic_launcher_foreground',
  'ic_launcher_monochrome',
];

/// Where the Android resources live.
const androidRes = 'android/app/src/main/res';

/// Every file of the set: its path in this repository to its path in
/// Bifrost's `logos/cerberus/dist/`.
final iconSources = <String, String>{
  for (final name in [
    'favicon.svg',
    'favicon.png',
    'favicon-16.png',
    'favicon-48.png',
    'apple-touch-icon.png',
    'icons/Icon-192.png',
    'icons/Icon-512.png',
    'icons/Icon-maskable-192.png',
    'icons/Icon-maskable-512.png',
  ])
    'web/$name': 'web/$name',
  for (final density in androidDensities)
    for (final layer in androidLayers)
      '$androidRes/mipmap-$density/$layer.png':
          'android/res/mipmap-$density/$layer.png',
  '$androidRes/mipmap-anydpi-v26/ic_launcher.xml':
      'android/res/mipmap-anydpi-v26/ic_launcher.xml',
  '$androidRes/values/ic_launcher_background.xml':
      'android/res/values/ic_launcher_background.xml',
  'windows/runner/resources/app_icon.ico': 'windows/app_icon.ico',
  'assets/brand/mark.png': 'flutter/mark.png',
  'assets/brand/2.0x/mark.png': 'flutter/2.0x/mark.png',
  'assets/brand/3.0x/mark.png': 'flutter/3.0x/mark.png',
};

/// 64-bit FNV-1a of [bytes], as 16 hex digits.
String fingerprint(List<int> bytes) {
  var hash = 0xcbf29ce484222325;
  for (final byte in bytes) {
    hash = (hash ^ byte) * 0x100000001b3;
  }
  String half(int value) =>
      (value & 0xffffffff).toRadixString(16).padLeft(8, '0');
  return '${half(hash >>> 32)}${half(hash)}';
}

/// The width and height a PNG's header (IHDR) declares.
(int, int) pngSize(List<int> bytes) {
  int word(int at) =>
      bytes[at] << 24 |
      bytes[at + 1] << 16 |
      bytes[at + 2] << 8 |
      bytes[at + 3];
  return (word(16), word(20));
}

/// The fingerprints of the icons `flutter create` writes (Flutter 3.50.1's
/// templates): none may remain in the application.
const flutterPlaceholders = {
  // web/favicon.png
  'e6e1f4e735564d9c',
  // web/icons/Icon-192.png
  '91defd01fe5f1ed9',
  // web/icons/Icon-512.png
  '68c772d4d3c240b7',
  // web/icons/Icon-maskable-192.png
  '5a529e59b2fd3a9c',
  // web/icons/Icon-maskable-512.png
  'a7ac5889059ea64b',
  // android mipmap-mdpi/ic_launcher.png
  'cc80822407dd8469',
  // android mipmap-hdpi/ic_launcher.png
  '8c1ddfe1f8e95521',
  // android mipmap-xhdpi/ic_launcher.png
  'b50bf20408c675bb',
  // android mipmap-xxhdpi/ic_launcher.png
  '54e861a18f6f9c34',
  // android mipmap-xxxhdpi/ic_launcher.png
  '25b98cf0ac669cff',
  // windows/runner/resources/app_icon.ico
  'c96fb0dc2f79b3f5',
};

// BEGIN TABLE
/// The Bifrost commit whose `logos/cerberus/dist/` the table was
/// generated from.
const iconSetCommit = 'b0e2f4d356234330569651a3c23394da49313915';

/// Each file's path here to the length and fingerprint of Bifrost's.
const iconFingerprints = <String, ({int length, String fnv})>{
  'web/favicon.svg': (length: 481, fnv: '632c0415d10d2b2f'),
  'web/favicon.png': (length: 835, fnv: '0e0d858ac8013b9c'),
  'web/favicon-16.png': (length: 461, fnv: '04a905c18d04db4c'),
  'web/favicon-48.png': (length: 1138, fnv: '1e753647c440a949'),
  'web/apple-touch-icon.png': (length: 2896, fnv: 'cae57a9719c3457d'),
  'web/icons/Icon-192.png': (length: 4251, fnv: '236f60dc4a7366da'),
  'web/icons/Icon-512.png': (length: 11581, fnv: '1843410be1da1a96'),
  'web/icons/Icon-maskable-192.png': (length: 2698, fnv: '073eca45041696ba'),
  'web/icons/Icon-maskable-512.png': (length: 7671, fnv: '8f717c33b2711bbf'),
  'android/app/src/main/res/mipmap-mdpi/ic_launcher.png': (
    length: 1138,
    fnv: '1e753647c440a949',
  ),
  'android/app/src/main/res/mipmap-mdpi/ic_launcher_foreground.png': (
    length: 1423,
    fnv: '5f1a6152a955d2f0',
  ),
  'android/app/src/main/res/mipmap-mdpi/ic_launcher_monochrome.png': (
    length: 1276,
    fnv: '6d5f499273503de2',
  ),
  'android/app/src/main/res/mipmap-hdpi/ic_launcher.png': (
    length: 1702,
    fnv: 'd5b9fb3cdbee9580',
  ),
  'android/app/src/main/res/mipmap-hdpi/ic_launcher_foreground.png': (
    length: 1947,
    fnv: 'dbcac4031711ee06',
  ),
  'android/app/src/main/res/mipmap-hdpi/ic_launcher_monochrome.png': (
    length: 1809,
    fnv: 'ed250f69bd9cbd37',
  ),
  'android/app/src/main/res/mipmap-xhdpi/ic_launcher.png': (
    length: 2183,
    fnv: 'bccacb18398a6f14',
  ),
  'android/app/src/main/res/mipmap-xhdpi/ic_launcher_foreground.png': (
    length: 2919,
    fnv: 'cfdc1879c6a259c3',
  ),
  'android/app/src/main/res/mipmap-xhdpi/ic_launcher_monochrome.png': (
    length: 2734,
    fnv: 'f530ba822636210e',
  ),
  'android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png': (
    length: 3335,
    fnv: '362d9ea93d1023cb',
  ),
  'android/app/src/main/res/mipmap-xxhdpi/ic_launcher_foreground.png': (
    length: 4435,
    fnv: 'e9d3c76d1c30faa7',
  ),
  'android/app/src/main/res/mipmap-xxhdpi/ic_launcher_monochrome.png': (
    length: 4165,
    fnv: '1bbbdeaebf4e3908',
  ),
  'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png': (
    length: 4251,
    fnv: '236f60dc4a7366da',
  ),
  'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_foreground.png': (
    length: 5887,
    fnv: '8b1de90f009f1b86',
  ),
  'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_monochrome.png': (
    length: 5836,
    fnv: '205dcf1fc974681e',
  ),
  'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml': (
    length: 334,
    fnv: '49a390e239477124',
  ),
  'android/app/src/main/res/values/ic_launcher_background.xml': (
    length: 121,
    fnv: '932682426d9d5522',
  ),
  'windows/runner/resources/app_icon.ico': (
    length: 48622,
    fnv: '7ee653cbd88046fd',
  ),
  'assets/brand/mark.png': (length: 835, fnv: '0e0d858ac8013b9c'),
  'assets/brand/2.0x/mark.png': (length: 1439, fnv: '28349a492c62839a'),
  'assets/brand/3.0x/mark.png': (length: 2183, fnv: 'bccacb18398a6f14'),
};
// END TABLE
