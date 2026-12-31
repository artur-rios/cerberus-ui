import 'package:cerberus_ui/core/config/app_config.dart';
import 'package:cerberus_ui/core/config/instance_address.dart';
import 'package:cerberus_ui/core/config/instance_config.dart';
import 'package:cerberus_ui/core/result/result.dart';
import 'package:cerberus_ui/core/storage/preferences_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/recording_stores.dart';

ProviderContainer _container({
  required String buildAddress,
  PreferencesStore? preferences,
}) {
  final container = ProviderContainer(
    overrides: [
      appConfigProvider.overrideWithValue(
        AppConfig(apiBaseUrl: buildAddress, allowPlainHttp: false),
      ),
      preferencesStoreProvider.overrideWithValue(
        preferences ?? RecordingPreferencesStore(),
      ),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

InstanceAddress _address(String input) =>
    InstanceAddress.parse(input, allowPlainHttp: false).address!;

void main() {
  group('InstanceConfigController', () {
    test('Given no build-time address and none stored '
        'When the configuration is restored '
        'Then no instance is adopted, and the build names no default '
        '(UC-01 step 2)', () async {
      final container = _container(buildAddress: '');

      await container.read(instanceConfigProvider.notifier).restore();

      expect(container.read(instanceConfigProvider), isNull);
      expect(
        container.read(instanceConfigProvider.notifier).buildDefault,
        isNull,
      );
    });

    test('Given a build-time address and none stored '
        'When the configuration is restored '
        'Then the address is the build\'s default and is not adopted: its '
        'readiness has not been checked (UC-01 AF-04, FR-CF-03)', () async {
      final container = _container(buildAddress: 'https://default.example');

      await container.read(instanceConfigProvider.notifier).restore();

      expect(container.read(instanceConfigProvider), isNull);
      expect(
        container.read(instanceConfigProvider.notifier).buildDefault.toString(),
        'https://default.example',
      );
    });

    test('Given an address adopted on an earlier run '
        'When the configuration is restored '
        'Then it is the instance, and wins over the build default', () async {
      final preferences = RecordingPreferencesStore()
        ..values[PreferenceKey.instanceAddress] = 'https://chosen.example';
      final container = _container(
        buildAddress: 'https://default.example',
        preferences: preferences,
      );

      await container.read(instanceConfigProvider.notifier).restore();

      expect(
        container.read(instanceConfigProvider).toString(),
        'https://chosen.example',
      );
    });

    test('Given a stored address that no longer parses '
        'When the configuration is restored '
        'Then it is ignored rather than trusted, and no instance is '
        'adopted', () async {
      final preferences = RecordingPreferencesStore()
        ..values[PreferenceKey.instanceAddress] = 'http://plain.example';
      final container = _container(
        buildAddress: 'https://default.example',
        preferences: preferences,
      );

      await container.read(instanceConfigProvider.notifier).restore();

      expect(container.read(instanceConfigProvider), isNull);
      expect(
        container.read(instanceConfigProvider.notifier).buildDefault.toString(),
        'https://default.example',
      );
    });

    test('Given a malformed build-time address '
        'When the build default is read '
        'Then the build names none, and no instance is adopted', () {
      final container = _container(buildAddress: 'not a url');

      expect(container.read(instanceConfigProvider), isNull);
      expect(
        container.read(instanceConfigProvider.notifier).buildDefault,
        isNull,
      );
    });

    test('Given a ready instance address '
        'When it is adopted '
        'Then it is the instance and is kept in preference storage, under '
        'the instance key and nowhere else (UC-01 step 6, FR-CF-09)', () async {
      final preferences = RecordingPreferencesStore();
      final container = _container(buildAddress: '', preferences: preferences);

      final kept = await container
          .read(instanceConfigProvider.notifier)
          .adopt(_address('https://chosen.example/'));

      expect(kept, isA<Success<void>>());
      expect(
        container.read(instanceConfigProvider).toString(),
        'https://chosen.example',
      );
      expect(preferences.writes, [
        'cerberus.config.instanceAddress=https://chosen.example',
      ]);
    });

    test(
      'Given an address adopted on this run '
      'When the application starts again on the same device '
      'Then the stored address is the instance (UC-01 postcondition)',
      () async {
        final preferences = RecordingPreferencesStore();
        await _container(buildAddress: '', preferences: preferences)
            .read(instanceConfigProvider.notifier)
            .adopt(_address('https://chosen.example'));
        final restarted = _container(
          buildAddress: '',
          preferences: preferences,
        );

        await restarted.read(instanceConfigProvider.notifier).restore();

        expect(
          restarted.read(instanceConfigProvider).toString(),
          'https://chosen.example',
        );
      },
    );

    test('Given the web, whose preference storage is memory '
        'When an address is adopted and the page is reloaded '
        'Then the address is gone: nothing was kept beyond the visit '
        '(UC-01 AF-05, BR-20)', () async {
      final visit = _container(
        buildAddress: '',
        preferences: MemoryPreferencesStore(),
      );
      await visit
          .read(instanceConfigProvider.notifier)
          .adopt(_address('https://chosen.example'));
      expect(visit.read(instanceConfigProvider), isNotNull);

      // A reload is a new process: new memory, and so a new, empty store.
      final reloaded = _container(
        buildAddress: '',
        preferences: MemoryPreferencesStore(),
      );
      await reloaded.read(instanceConfigProvider.notifier).restore();

      expect(reloaded.read(instanceConfigProvider), isNull);
    });

    test('Given preference storage that cannot be written '
        'When an address is adopted '
        'Then it is the instance for this run, and the caller is told it '
        'was not kept, with nothing of the platform\'s message', () async {
      final preferences = RecordingPreferencesStore()
        ..writeFailure = Exception('PATH-MARKER');
      final container = _container(buildAddress: '', preferences: preferences);

      final kept = await container
          .read(instanceConfigProvider.notifier)
          .adopt(_address('https://chosen.example'));

      expect(
        kept,
        isA<Failure<void>>()
            .having((f) => f.kind, 'kind', FailureKind.deviceStorage)
            .having((f) => f.message, 'message', 'instance_address_not_kept'),
      );
      expect(
        container.read(instanceConfigProvider).toString(),
        'https://chosen.example',
      );
    });
  });
}
