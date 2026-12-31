/// Which Cerberus API instance this installation talks to (FR-CF-01, FR-CF-09).
///
/// Exactly one destination at a time (`FR-PV-04`), and none until an address
/// has been adopted: one the user entered, or the one the build names, after
/// the instance behind it reported ready (UC-01, `FR-CF-03`). An adopted
/// address is kept in preferences on desktop and Android, where the next run
/// restores it, and in memory on the web, where a reload forgets it. Checking
/// readiness and deciding to adopt are UC-01's; this holds the outcome.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../result/result.dart';
import '../storage/preferences_store.dart';
import 'app_config.dart';
import 'instance_address.dart';

/// The adopted instance, or `null` when none is and the application must
/// check the build's address or start at setup.
class InstanceConfigController extends Notifier<InstanceAddress?> {
  /// Stated when the adopted address could not be written to preferences.
  static const notKept = 'instance_address_not_kept';

  @override
  InstanceAddress? build() => null;

  /// The instance this build names, when it names a usable one (`FR-CF-01`).
  /// A candidate only: it is adopted once it reports ready (UC-01 AF-04).
  InstanceAddress? get buildDefault =>
      _parse(ref.read(appConfigProvider).apiBaseUrl);

  /// Restores an address adopted on an earlier run. One that no longer
  /// parses is ignored rather than trusted.
  Future<void> restore() async {
    final stored = await ref
        .read(preferencesStoreProvider)
        .read(PreferenceKey.instanceAddress);
    final address = stored == null ? null : _parse(stored);
    if (address != null) state = address;
  }

  /// Adopts [address], whose instance reported ready: from here on it is the
  /// only destination any request is sent to (UC-01 steps 6–7). It is kept in
  /// preferences on desktop and Android and in memory on the web
  /// (`FR-CF-09`). When it cannot be kept it is still the instance for this
  /// run, and the caller is told; the failure carries nothing from the
  /// platform's message.
  Future<Result<void>> adopt(InstanceAddress address) async {
    state = address;
    try {
      await ref
          .read(preferencesStoreProvider)
          .write(PreferenceKey.instanceAddress, address.toString());
      return const Success(null);
    } on Exception {
      return const Failure(message: notKept, kind: FailureKind.deviceStorage);
    }
  }

  InstanceAddress? _parse(String input) {
    if (input.isEmpty) return null;
    return InstanceAddress.parse(
      input,
      allowPlainHttp: ref.read(appConfigProvider).allowPlainHttp,
    ).address;
  }
}

/// The adopted instance address.
final instanceConfigProvider =
    NotifierProvider<InstanceConfigController, InstanceAddress?>(
      InstanceConfigController.new,
    );
