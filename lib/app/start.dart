/// What the application does between reading its stores and showing its
/// first screen (UC-01 AF-04, UC-05).
///
/// Kept apart from `main.dart` so that the order can be tested: an instance
/// first, then the session stored for it.
library;

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config/instance_config.dart';
import '../features/instance/state/instance_setup_controller.dart';
import '../features/session/state/session_restore_controller.dart';

/// Begins the start, once the instance configuration has been restored.
///
/// With an instance adopted on an earlier run, the stored session's
/// verification begins (UC-05). With none, the address the build names is
/// checked first (UC-01 AF-04), and the verification begins only once that
/// address is adopted — a stored token is sent to no address that has not
/// been. Nothing here is awaited: the guard holds the starting screen
/// meanwhile, from this call on, and sends the user to setup when there is no
/// instance to go on with.
void beginStart(ProviderContainer container) {
  void restoreSession() =>
      unawaited(container.read(sessionRestoreProvider.notifier).restore());

  if (container.read(instanceConfigProvider) != null) {
    restoreSession();
    return;
  }

  unawaited(
    container
        .read(instanceSetupProvider.notifier)
        .checkBuildDefault(whenAdopted: restoreSession),
  );
}
