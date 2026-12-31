/// The instance feature's repository (FR-DA-01, FR-DA-03).
///
/// What configuring the instance needs from outside the application: an
/// instance's own word on whether it is ready, and the removal of the vault
/// copy a device keeps for the instance it is leaving. Every operation
/// returns a result value and never throws.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/instance_address.dart';
import '../../../core/result/result.dart';
import 'api_instance_repository.dart';

/// Checks an instance before it is adopted (FR-CF-03), and clears a device
/// of the instance it leaves (UC-01 AF-06).
abstract interface class InstanceRepository {
  /// Asks the instance at [address] whether it is ready, through its public
  /// readiness endpoint. [address] need not be adopted — it is asked so that
  /// it can be. An instance that cannot be reached is a failure of kind
  /// [FailureKind.unreachable] (UC-01 AF-02); one that answers anything but
  /// ready is one of kind [FailureKind.serverError] (AF-03).
  Future<Result<void>> checkReadiness(InstanceAddress address);

  /// Deletes the vault copy this device keeps. Not a failure when there is
  /// none, and there is never one on the web.
  Future<Result<void>> removeDeviceVault();
}

/// The instance repository, over the generated API client. It depends on no
/// adopted instance: it exists to check one that is not adopted yet.
final instanceRepositoryProvider = Provider<InstanceRepository>(
  (ref) => const ApiInstanceRepository(),
);
