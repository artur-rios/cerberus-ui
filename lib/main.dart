/// Application entry point.
///
/// Start-up order is deliberate: the window is protected first, then the
/// instance, device settings and preferences are restored, and the start
/// begins — the build's instance is checked when none is adopted yet, and a
/// stored session's verification follows — and only then is anything shown,
/// behind the router's guard, which holds the start meanwhile, sends a visitor
/// with no instance to setup, and sends one with no session to sign-in before
/// any screen that depends on them.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/cerberus_app.dart';
import 'app/screen_security.dart';
import 'app/start.dart';
import 'core/config/device_settings.dart';
import 'core/config/instance_config.dart';
import 'core/config/preferences.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await enableScreenSecurity();

  final container = ProviderContainer();
  await container.read(instanceConfigProvider.notifier).restore();
  await container.read(deviceSettingsProvider.notifier).restore();
  await container.read(preferencesProvider.notifier).restore();
  // Begun before the first frame, so the guard holds the start while the
  // build's instance is checked (UC-01 AF-04) and a stored session is
  // verified (UC-05). Not awaited: the starting screen is what the user sees
  // meanwhile.
  beginStart(container);

  runApp(
    UncontrolledProviderScope(container: container, child: const CerberusApp()),
  );
}
