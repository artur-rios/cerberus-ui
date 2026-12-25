/// The platform shells: the web page and its manifest, and the Android, Linux
/// and Windows runners, with the icon set Bifrost renders for Cerberus. Only
/// the web build runs on every pull request, so these tests read the files and
/// keep what the other builds would show true.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show SemanticsFlag;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:cerberus_ui/app/theme.dart';
import 'package:cerberus_ui/l10n/app_localizations.dart';
import 'package:cerberus_ui/shared/widgets/brand.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/icon_fingerprints.dart';

/// [color] as CSS writes it, `#rrggbb` in lower case.
String _hex(Color color) =>
    '#${(color.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0')}';

/// Every file under [directory], as a path from the repository's root.
Iterable<File> _filesUnder(String directory) =>
    Directory(directory)
        .listSync(recursive: true)
        .whereType<File>()
        .map((file) => File(file.path));

void main() {
  group('The icon set', () {
    test('Given the icon set copied from Bifrost '
        'When each file is read '
        "Then its length and fingerprint are Bifrost's", () {
      expect(iconFingerprints.keys.toSet(), iconSources.keys.toSet());
      for (final MapEntry(key: path, value: pinned)
          in iconFingerprints.entries) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: path);
        final bytes = file.readAsBytesSync();
        expect(bytes.length, pinned.length, reason: path);
        expect(fingerprint(bytes), pinned.fnv, reason: path);
      }
    });

    test('Given the design system checked out beside this repository '
        'When each icon file is compared with its source '
        'Then the bytes are equal', () {
      final dist = Directory('../bifrost/logos/cerberus/dist');
      if (!dist.existsSync()) {
        // Said, not passed in silence: this compared nothing. The pinned
        // fingerprints above are the guarantee wherever Bifrost is absent,
        // as on CI.
        markTestSkipped(
          'No Bifrost icon set at ${dist.path}: the icons were checked by '
          'their pinned fingerprints only',
        );
        return;
      }

      for (final MapEntry(key: path, value: source) in iconSources.entries) {
        final original = File('${dist.path}/$source');
        if (!original.existsSync()) continue;
        expect(
          File(path).readAsBytesSync(),
          original.readAsBytesSync(),
          reason: path,
        );
      }
    });

    test("Given every file of the platform shells' icons "
        'When each is read '
        "Then none is Flutter's placeholder", () {
      final files = [
        ..._filesUnder('web'),
        ..._filesUnder(androidRes),
        ..._filesUnder('windows/runner/resources'),
        ..._filesUnder('assets/brand'),
      ];
      expect(files, isNotEmpty);
      for (final file in files) {
        expect(
          flutterPlaceholders,
          isNot(contains(fingerprint(file.readAsBytesSync()))),
          reason: file.path,
        );
      }
    });
  });

  group('The web shell', () {
    final shell = File('web/index.html').readAsStringSync();
    final manifest = jsonDecode(
      File('web/manifest.json').readAsStringSync(),
    ) as Map<String, dynamic>;

    test('Given the shell '
        'When it is read '
        'Then it links the SVG favicon, the 16, 32 and 48 px PNGs and the '
        'Apple touch icon', () {
      for (final link in [
        '<link rel="icon" type="image/svg+xml" href="favicon.svg"/>',
        '<link rel="icon" type="image/png" sizes="16x16" '
            'href="favicon-16.png"/>',
        '<link rel="icon" type="image/png" sizes="32x32" href="favicon.png"/>',
        '<link rel="icon" type="image/png" sizes="48x48" '
            'href="favicon-48.png"/>',
        '<link rel="apple-touch-icon" href="apple-touch-icon.png">',
      ]) {
        expect(shell, contains(link));
      }
      for (final name in [
        'favicon.svg',
        'favicon-16.png',
        'favicon.png',
        'favicon-48.png',
        'apple-touch-icon.png',
      ]) {
        final file = File('web/$name');
        expect(file.existsSync(), isTrue, reason: name);
        if (name.endsWith('.png')) {
          final (width, _) = pngSize(file.readAsBytesSync());
          final size = switch (name) {
            'favicon-16.png' => 16,
            'favicon.png' => 32,
            'favicon-48.png' => 48,
            _ => 180,
          };
          expect(width, size, reason: name);
        }
      }
    });

    test(
      'Given the shell '
      'When it is read '
      "Then it names a theme colour for each scheme, Bifrost's background",
      () {
        expect(
          shell,
          contains(
            '<meta name="theme-color" '
            'content="${_hex(BifrostNeutrals.light.background)}" '
            'media="(prefers-color-scheme: light)">',
          ),
        );
        expect(
          shell,
          contains(
            '<meta name="theme-color" '
            'content="${_hex(BifrostNeutrals.dark.background)}" '
            'media="(prefers-color-scheme: dark)">',
          ),
        );
        expect(RegExp('name="theme-color"').allMatches(shell), hasLength(2));
      },
    );

    test('Given the manifest '
        'When it is read '
        "Then it names the four icons and its colours are Bifrost's logo "
        'tile', () {
      final icons = (manifest['icons'] as List).cast<Map<String, dynamic>>();
      expect(
        [for (final icon in icons) icon['src']],
        [
          'icons/Icon-192.png',
          'icons/Icon-512.png',
          'icons/Icon-maskable-192.png',
          'icons/Icon-maskable-512.png',
        ],
      );
      expect(
        [for (final icon in icons) icon['purpose']],
        [null, null, 'maskable', 'maskable'],
      );
      for (final icon in icons) {
        final file = File('web/${icon['src']}');
        expect(file.existsSync(), isTrue, reason: '${icon['src']}');
        final (width, height) = pngSize(file.readAsBytesSync());
        expect(icon['sizes'], '${width}x$height', reason: '${icon['src']}');
      }
      expect(manifest['background_color'], _hex(bifrostLogoTile));
      expect(manifest['theme_color'], _hex(bifrostLogoTile));
    });

    test('Given the manifest '
        'When its fields other than the icons and the colours are read '
        'Then they are as they were', () {
      expect(
        Map.of(manifest)
          ..remove('icons')
          ..remove('background_color')
          ..remove('theme_color'),
        {
          'name': 'Cerberus',
          'short_name': 'Cerberus',
          'start_url': '.',
          'display': 'standalone',
          'description': 'Cerberus: an end-to-end encrypted vault.',
          'orientation': 'portrait-primary',
          'prefer_related_applications': false,
        },
      );
    });

    test('Given the icon files under web '
        'When the shell and the manifest are read '
        'Then each is linked from one of them', () {
      final linked = {
        for (final match in RegExp(r'href="([^"]+)"').allMatches(shell))
          match.group(1)!,
        for (final icon in (manifest['icons'] as List))
          (icon as Map<String, dynamic>)['src'] as String,
      };
      final images = _filesUnder('web')
          .map((file) => file.path.substring('web/'.length))
          .where((path) => RegExp(r'\.(png|svg|ico)$').hasMatch(path));
      expect(images, isNotEmpty);
      for (final image in images) {
        expect(linked, contains(image), reason: image);
      }
    });

    test('Given the shell '
        'When it is read '
        'Then its title and description are Cerberus\' own', () {
      expect(shell, contains('<title>Cerberus</title>'));
      expect(
        shell,
        contains('<meta name="apple-mobile-web-app-title" content="Cerberus">'),
      );
      expect(
        shell,
        contains(
          '<meta name="description" '
          'content="Cerberus: an end-to-end encrypted vault.">',
        ),
      );
    });
  });

  group('The Android shell', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();

    test('Given the adaptive icon '
        'When it is read '
        'Then its background, foreground and monochrome layers name '
        'resources that exist', () {
      final xml = File('$androidRes/mipmap-anydpi-v26/ic_launcher.xml')
          .readAsStringSync();
      final background = File('$androidRes/values/ic_launcher_background.xml')
          .readAsStringSync();

      expect(xml, contains('<adaptive-icon'));
      expect(
        xml,
        contains(
          '<background android:drawable="@color/ic_launcher_background"',
        ),
      );
      expect(
        xml,
        contains(
          '<foreground android:drawable="@mipmap/ic_launcher_foreground"',
        ),
      );
      expect(
        xml,
        contains(
          '<monochrome android:drawable="@mipmap/ic_launcher_monochrome"',
        ),
      );
      expect(background, contains('name="ic_launcher_background"'));
      // Android writes the colour in upper case: Bifrost's logo tile.
      expect(background, contains('>${_hex(bifrostLogoTile).toUpperCase()}<'));
    });

    test('Given each density '
        'When its icons are read '
        'Then the legacy icon is 48 dp and the two layers 108 dp', () {
      const scale = {
        'mdpi': 1.0,
        'hdpi': 1.5,
        'xhdpi': 2.0,
        'xxhdpi': 3.0,
        'xxxhdpi': 4.0,
      };
      expect(scale.keys, androidDensities);
      for (final MapEntry(key: density, value: factor) in scale.entries) {
        for (final layer in androidLayers) {
          final side = ((layer == 'ic_launcher' ? 48 : 108) * factor).round();
          final file = File('$androidRes/mipmap-$density/$layer.png');
          expect(file.existsSync(), isTrue, reason: '$density $layer');
          expect(pngSize(file.readAsBytesSync()), (
            side,
            side,
          ), reason: '$density $layer');
        }
      }
    });

    test('Given the Android manifest and build '
        'When they are read '
        'Then the icon, the label and the identity are as they were', () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();

      expect(manifest, contains('android:icon="@mipmap/ic_launcher"'));
      expect(manifest, contains('android:label="Cerberus"'));
      expect(gradle, contains('namespace = "com.arturrios.cerberus_ui"'));
      expect(gradle, contains('applicationId = "com.arturrios.cerberus_ui"'));
    });
  });

  group('The desktop shells', () {
    test('Given the Linux package '
        'When its build script is read '
        "Then it installs the web shell's 512 px icon, Bifrost's file, as the "
        "application's icon", () {
      final script = File('packaging/linux/build_deb.sh').readAsStringSync();

      expect(script, contains(r'"$here/../../web/icons/Icon-512.png"'));
      expect(
        script,
        contains(r'"$root/usr/share/icons/hicolor/256x256/apps/cerberus.png"'),
      );
      expect(
        fingerprint(File('web/icons/Icon-512.png').readAsBytesSync()),
        iconFingerprints['web/icons/Icon-512.png']!.fnv,
      );
    });

    test('Given the Linux runner '
        'When it is read '
        'Then the window is named Cerberus and the identity stays', () {
      final cmake = File('linux/CMakeLists.txt').readAsStringSync();
      final runner = File('linux/runner/my_application.cc').readAsStringSync();

      expect(
        runner,
        contains('gtk_header_bar_set_title(header_bar, "Cerberus")'),
      );
      expect(runner, contains('gtk_window_set_title(window, "Cerberus")'));
      expect(runner, isNot(contains('"cerberus_ui"')));
      expect(cmake, contains('set(BINARY_NAME "cerberus_ui")'));
      expect(
        cmake,
        contains('set(APPLICATION_ID "com.arturrios.cerberus_ui")'),
      );
    });

    test('Given the Windows runner '
        'When it is read '
        'Then the window and its visible strings say Cerberus, and the '
        "executable's names stay", () {
      final main = File('windows/runner/main.cpp').readAsStringSync();
      final resources = File('windows/runner/Runner.rc').readAsStringSync();
      final cmake = File('windows/CMakeLists.txt').readAsStringSync();

      expect(main, contains('window.Create(L"Cerberus", origin, size)'));
      expect(resources, contains('VALUE "FileDescription", "Cerberus" "\\0"'));
      expect(resources, contains('VALUE "ProductName", "Cerberus" "\\0"'));
      expect(resources, contains('VALUE "InternalName", "cerberus_ui" "\\0"'));
      expect(
        resources,
        contains('VALUE "OriginalFilename", "cerberus_ui.exe" "\\0"'),
      );
      expect(cmake, contains('set(BINARY_NAME "cerberus_ui")'));
    });

    test('Given the Windows runner '
        'When its resources are read '
        'Then the application icon is the file Bifrost rendered', () {
      final resources = File('windows/runner/Runner.rc').readAsStringSync();

      expect(
        resources,
        contains(
          r'IDI_APP_ICON            ICON                    '
          r'"resources\\app_icon.ico"',
        ),
      );
      expect(
        fingerprint(
          File('windows/runner/resources/app_icon.ico').readAsBytesSync(),
        ),
        iconFingerprints['windows/runner/resources/app_icon.ico']!.fnv,
      );
    });
  });

  group('The in-app mark', () {
    test('Given the pubspec '
        'When it is read '
        'Then it declares the mark, whose 2.0x and 3.0x variants sit beside '
        'it', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();

      expect(pubspec, contains('    - assets/brand/mark.png'));
      for (final (path, side) in [
        ('assets/brand/mark.png', 32),
        ('assets/brand/2.0x/mark.png', 64),
        ('assets/brand/3.0x/mark.png', 96),
      ]) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: path);
        expect(pngSize(file.readAsBytesSync()), (side, side), reason: path);
      }
    });

    testWidgets('Given the brand '
        'When it is drawn '
        "Then Cerberus' mark stands at 32 px before the name, and only the "
        'name is read out', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: Center(child: CerberusBrand())),
        ),
      );

      final mark = find.descendant(
        of: find.byType(CerberusBrand),
        matching: find.byKey(const Key('brand.mark')),
      );
      final name = find.byKey(const Key('brand.name'));
      expect(mark, findsOneWidget);
      expect(tester.widget<Image>(mark).image, cerberusMark);
      expect(cerberusMark, const AssetImage('assets/brand/mark.png'));
      expect(tester.widget<Image>(mark).excludeFromSemantics, isTrue);
      expect(tester.getSize(mark), const Size.square(BifrostSpace.s32));
      expect(tester.getRect(mark).right, lessThan(tester.getRect(name).left));
      expect(tester.widget<Text>(name).data, 'Cerberus');
      // The name is read out once; the mark adds no node of its own.
      expect(find.bySemanticsLabel('Cerberus'), findsOneWidget);
      expect(find.semantics.byFlag(SemanticsFlag.isImage), findsNothing);
      semantics.dispose();
    });
  });
}
