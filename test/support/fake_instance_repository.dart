/// A hand-written [InstanceRepository] fake (Testing Specification §6.2).
library;

import 'dart:async';

import 'package:cerberus_ui/core/config/instance_address.dart';
import 'package:cerberus_ui/core/result/result.dart';
import 'package:cerberus_ui/features/instance/data/api_instance_repository.dart';
import 'package:cerberus_ui/features/instance/data/instance_repository.dart';

/// An instance that could not be reached (UC-01 AF-02).
const instanceUnreachable = Failure<void>(
  message: ApiInstanceRepository.unreachable,
  kind: FailureKind.unreachable,
);

/// An instance that answered, and is not ready (UC-01 AF-03).
const instanceNotReady = Failure<void>(
  message: ApiInstanceRepository.notReady,
  kind: FailureKind.serverError,
);

/// Answers each readiness check with [readiness], recording the address it
/// was asked about in [checked], and counts the removals of the device's vault
/// copy in [removals].
///
/// Set [pendingReadiness] to hold the answer until it is completed, which is
/// how a test sees the checking state.
class FakeInstanceRepository implements InstanceRepository {
  FakeInstanceRepository([this.readiness = const Success(null)]);

  Result<void> readiness;
  Completer<Result<void>>? pendingReadiness;
  final List<InstanceAddress> checked = [];

  /// When set, removing the device's vault copy fails.
  bool removeFails = false;
  int removals = 0;

  @override
  Future<Result<void>> checkReadiness(InstanceAddress address) {
    checked.add(address);
    final pending = pendingReadiness;
    if (pending != null) return pending.future;
    return Future.value(readiness);
  }

  @override
  Future<Result<void>> removeDeviceVault() async {
    if (removeFails) {
      return const Failure(
        message: ApiInstanceRepository.vaultNotRemoved,
        kind: FailureKind.deviceStorage,
      );
    }
    removals++;
    return const Success(null);
  }
}
