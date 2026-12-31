/// Pumps the whole application with its stores replaced by recording fakes.
library;

import 'dart:async';

import 'package:cerberus_ui/app/cerberus_app.dart';
import 'package:cerberus_ui/app/start.dart';
import 'package:cerberus_ui/core/config/app_config.dart';
import 'package:cerberus_ui/core/config/device_settings.dart';
import 'package:cerberus_ui/core/storage/preferences_store.dart';
import 'package:cerberus_ui/core/storage/secure_store.dart';
import 'package:cerberus_ui/features/session/state/session_restore_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'adopted_instance.dart';
import 'recording_stores.dart';

/// Pumps [CerberusApp] and returns its container.
///
/// [instance] is the address the build names, and — unless [adopted] is false
/// — the instance adopted on an earlier run, so the application is past setup
/// (UC-01). With [adopted] false nothing is adopted yet: the application is at
/// setup, or, with [start], begins as `main` begins it, checking the build's
/// address first (UC-01 AF-04) and then verifying a stored session (UC-05).
///
/// With [restoreSession], the stored session's verification begins before the
/// first frame, exactly as `main` begins it once an instance is adopted
/// (UC-05). Without [settle], only one frame is pumped — for a test that holds
/// an answer back, while a progress indicator would keep animating forever.
Future<ProviderContainer> pumpCerberusApp(
  WidgetTester tester, {
  String instance = 'https://vault.example',
  SecureStore? secureStore,
  PreferencesStore? preferences,
  bool isWeb = false,
  List<Override> overrides = const [],
  bool adopted = true,
  bool start = false,
  bool restoreSession = false,
  bool settle = true,
}) async {
  final container = ProviderContainer(
    overrides: [
      appConfigProvider.overrideWithValue(
        AppConfig(apiBaseUrl: instance, allowPlainHttp: false),
      ),
      isWebProvider.overrideWithValue(isWeb),
      secureStoreProvider.overrideWithValue(
        secureStore ?? RecordingSecureStore(),
      ),
      preferencesStoreProvider.overrideWithValue(
        preferences ?? RecordingPreferencesStore(),
      ),
      if (adopted && instance.isNotEmpty) adoptedInstance(instance),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);

  if (start) beginStart(container);
  if (restoreSession) {
    unawaited(container.read(sessionRestoreProvider.notifier).restore());
  }

  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const CerberusApp()),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }

  return container;
}
