/// Cerberus' icon set, pinned by length and SHA-256, so a test that needs
/// nothing outside this repository can tell the logo from Flutter's
/// placeholder (or from any other file put in its place).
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

import 'package:crypto/crypto.dart' show sha256;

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
      "/// Each file's path here to the length and SHA-256 of Bifrost's.",
    )
    ..writeln(
      'const iconFingerprints = <String, ({int length, String sha256})>{',
    );
  for (final MapEntry(key: path, value: source) in iconSources.entries) {
    final bytes = File('$dist/$source').readAsBytesSync();
    table.writeln(
      "  '$path': (length: ${bytes.length}, sha256: '${fingerprint(bytes)}'),",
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

/// The SHA-256 of [bytes], as 64 hex digits.
String fingerprint(List<int> bytes) => sha256.convert(bytes).toString();

/// The width and height a PNG's header (IHDR) declares.
(int, int) pngSize(List<int> bytes) {
  int word(int at) =>
      bytes[at] << 24 |
      bytes[at + 1] << 16 |
      bytes[at + 2] << 8 |
      bytes[at + 3];
  return (word(16), word(20));
}

/// The SHA-256 of the icons `flutter create` writes (Flutter 3.50.1's
/// templates): none may remain in the application.
const flutterPlaceholders = {
  // web/favicon.png
  '7ab2525f4b86b65d3e4c70358a17e5a1aaf6f437f99cbcc046dad73d59bb9015',
  // web/icons/Icon-192.png
  '3dce99077602f70421c1c6b2a240bc9b83d64d86681d45f2154143310c980be3',
  // web/icons/Icon-512.png
  'baccb205ae45f0b421be1657259b4943ac40c95094ab877f3bcbe12cd544dcbe',
  // web/icons/Icon-maskable-192.png
  'd2c842e22a9f4ec9d996b23373a905c88d9a203b220c5c151885ad621f974b5c',
  // web/icons/Icon-maskable-512.png
  '6aee06cdcab6b2aef74b1734c4778f4421d2da100b0ff9e52b21b55240202929',
  // android mipmap-mdpi/ic_launcher.png
  'c7c0c0189145e4e32a401c61c9bdc615754b0264e7afae24e834bb81049eaf81',
  // android mipmap-hdpi/ic_launcher.png
  '6a7c8f0d703e3682108f9662f813302236240d3f8f638bb391e32bfb96055fef',
  // android mipmap-xhdpi/ic_launcher.png
  'e14aa40904929bf313fded22cf7e7ffcbf1d1aac4263b5ef1be8bfce650397aa',
  // android mipmap-xxhdpi/ic_launcher.png
  '4d470bf22d5c17d84edc5f82516d1ba8a1c09559cd761cefb792f86d9f52b540',
  // android mipmap-xxxhdpi/ic_launcher.png
  '3c34e1f298d0c9ea3455d46db6b7759c8211a49e9ec6e44b635fc5c87dfb4180',
  // windows/runner/resources/app_icon.ico
  'c098d3fc85cacff98b8e69811b48e9f0d852fcee278132d794411d978869cbf8',
};

// BEGIN TABLE
/// The Bifrost commit whose `logos/cerberus/dist/` the table was
/// generated from.
const iconSetCommit = 'b0e2f4d356234330569651a3c23394da49313915';

/// Each file's path here to the length and SHA-256 of Bifrost's.
const iconFingerprints = <String, ({int length, String sha256})>{
  'web/favicon.svg': (
    length: 481,
    sha256: 'c63b351509ab92a9a8ec2393d8ff86c3c6a752239960528750e5fa46e6a73c20',
  ),
  'web/favicon.png': (
    length: 835,
    sha256: '29fa780915165905e49310271047670f44cb0ccca7b8995cb87657326efd06ca',
  ),
  'web/favicon-16.png': (
    length: 461,
    sha256: '4c95deec0e5898f92e91cf55a95eb45e7a8baf1b9ae58cb11d84785dfb045698',
  ),
  'web/favicon-48.png': (
    length: 1138,
    sha256: '839cf13ecf2f4ad6c462871bde3e6ddb4cb96f95f2ece1c792b9c1386950e908',
  ),
  'web/apple-touch-icon.png': (
    length: 2896,
    sha256: '2c35d51709ee86332f7ee3a25daf955aec2042794fc738bc4628da8544f47ddb',
  ),
  'web/icons/Icon-192.png': (
    length: 4251,
    sha256: '377e7b256919ff15a547d5be9844220cbff87fa6494f2a59fae14df70a1a1e0a',
  ),
  'web/icons/Icon-512.png': (
    length: 11581,
    sha256: '8ec8a22e5beeaf393e4d4b2715e6b797b1864cb5290cc4837d12612593310476',
  ),
  'web/icons/Icon-maskable-192.png': (
    length: 2698,
    sha256: 'a2ce87deb7d243f72f5edb6521605337127d042ff434d14d3f2644d12823cea9',
  ),
  'web/icons/Icon-maskable-512.png': (
    length: 7671,
    sha256: 'a33436b2b6c06009b97ac46961fc0170bed0cf860f44fe374d4dc0f96291207c',
  ),
  'android/app/src/main/res/mipmap-mdpi/ic_launcher.png': (
    length: 1138,
    sha256: '839cf13ecf2f4ad6c462871bde3e6ddb4cb96f95f2ece1c792b9c1386950e908',
  ),
  'android/app/src/main/res/mipmap-mdpi/ic_launcher_foreground.png': (
    length: 1423,
    sha256: 'c36f450ca35a196e0392500aed6be35517122348e83b4380fbbeb2b820b5cd5b',
  ),
  'android/app/src/main/res/mipmap-mdpi/ic_launcher_monochrome.png': (
    length: 1276,
    sha256: 'ee855a4ef61de99e6a784899b6815a73de13513a4fff0048a442554be79ee2f3',
  ),
  'android/app/src/main/res/mipmap-hdpi/ic_launcher.png': (
    length: 1702,
    sha256: 'edba7aa990536d748f64e25bb2c65091e0c24de6043d50cc26566a779f99cc96',
  ),
  'android/app/src/main/res/mipmap-hdpi/ic_launcher_foreground.png': (
    length: 1947,
    sha256: '647ad0977e90852ef3fe4243ef3be916cd606a75aec44e631244e1b81ad3bd30',
  ),
  'android/app/src/main/res/mipmap-hdpi/ic_launcher_monochrome.png': (
    length: 1809,
    sha256: 'b8a96a65ac42b2bcb9e5386b499751c13937106b72519d056bde81d6111c77b7',
  ),
  'android/app/src/main/res/mipmap-xhdpi/ic_launcher.png': (
    length: 2183,
    sha256: '35d2c14e024bacd546f106fc4943a2b6e233ff7c6e3759a6ec787d2c081d1525',
  ),
  'android/app/src/main/res/mipmap-xhdpi/ic_launcher_foreground.png': (
    length: 2919,
    sha256: '84f909ea10502b73c58a9260657a17fe213a0854fc69c16fbcead1a26ada6105',
  ),
  'android/app/src/main/res/mipmap-xhdpi/ic_launcher_monochrome.png': (
    length: 2734,
    sha256: 'd333249dd48266cde3edda424f25039caf7384e495ca4e8ea64e90123920933d',
  ),
  'android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png': (
    length: 3335,
    sha256: 'c5b20be89b788dc88267779df00bf80e7d31def5e0e59616fd43dc494f262679',
  ),
  'android/app/src/main/res/mipmap-xxhdpi/ic_launcher_foreground.png': (
    length: 4435,
    sha256: '4861ef5bdcfc6876eea4acf8803cae5ebcf95e37e019ece898588b68a054ab0e',
  ),
  'android/app/src/main/res/mipmap-xxhdpi/ic_launcher_monochrome.png': (
    length: 4165,
    sha256: 'db3547c0d84068032905a9dcb3337f7428987cf82b3fe7bb3e0ca6e8a60aa575',
  ),
  'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png': (
    length: 4251,
    sha256: '377e7b256919ff15a547d5be9844220cbff87fa6494f2a59fae14df70a1a1e0a',
  ),
  'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_foreground.png': (
    length: 5887,
    sha256: 'c4c8eddb36e9e88e93d80b0cd026aa74120a7c7dcd553762c428de3ad70ab708',
  ),
  'android/app/src/main/res/mipmap-xxxhdpi/ic_launcher_monochrome.png': (
    length: 5836,
    sha256: 'a2a0f12591b9d54659584001ecdb7da712f8e35a9202b440d03b7ae5e002b164',
  ),
  'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml': (
    length: 334,
    sha256: 'cee3ff6c73e61072d4f99f71d5311df6de2540630951b0f9fbd4fc4bb010f62f',
  ),
  'android/app/src/main/res/values/ic_launcher_background.xml': (
    length: 121,
    sha256: 'bdc156c64b290182553e5a506bacce00962633865d6902fde9ddd4491e22bc43',
  ),
  'windows/runner/resources/app_icon.ico': (
    length: 48622,
    sha256: '5ac2d19f4728083966bc2a7c106cb475e4c4683c84435ae5547f49f9bf2244d9',
  ),
  'assets/brand/mark.png': (
    length: 835,
    sha256: '29fa780915165905e49310271047670f44cb0ccca7b8995cb87657326efd06ca',
  ),
  'assets/brand/2.0x/mark.png': (
    length: 1439,
    sha256: 'd989de84cac06cffc7466ab3e6dd2a06f4e8a0dc3629bb4809d9c6f87d509378',
  ),
  'assets/brand/3.0x/mark.png': (
    length: 2183,
    sha256: '35d2c14e024bacd546f106fc4943a2b6e233ff7c6e3759a6ec787d2c081d1525',
  ),
};
// END TABLE
