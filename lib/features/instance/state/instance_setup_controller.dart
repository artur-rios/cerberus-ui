/// Configuring the instance (UC-01).
///
/// One flow serves the three ways an address comes to be checked: the user
/// enters it on the setup screen (main flow), the build names it and it is
/// checked at start without the screen (AF-04), or the user changes an
/// adopted one later (AF-06). In each, the address is adopted only after its
/// instance reported ready (FR-CF-03), and an address that is refused, cannot
/// be reached or is not ready changes nothing (AF-01 … AF-03).
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/config/device_settings.dart';
import '../../../core/config/instance_address.dart';
import '../../../core/config/instance_config.dart';
import '../../../core/logging/app_log.dart';
import '../../../core/result/result.dart';
import '../../../core/session/session_controller.dart';
import '../../../core/session/session_state.dart';
import '../../../core/session/session_token_store.dart';
import '../data/instance_repository.dart';

/// Where configuring the instance stands.
@immutable
sealed class InstanceSetupState {
  const InstanceSetupState();

  /// Whether the guard holds every route on the starting screen: only while
  /// the build's own address is checked at start (AF-04).
  bool get holdsStart => false;
}

/// Waiting for the user.
final class InstanceSetupIdle extends InstanceSetupState {
  const InstanceSetupIdle();

  @override
  bool operator ==(Object other) => other is InstanceSetupIdle;

  @override
  int get hashCode => (InstanceSetupIdle).hashCode;
}

/// The instance at [address] is being asked whether it is ready (step 5).
final class InstanceSetupChecking extends InstanceSetupState {
  const InstanceSetupChecking(this.address, {required this.atStart});

  final InstanceAddress address;

  /// Whether this is the build's address checked at start, before any screen
  /// (AF-04), rather than one the user submitted.
  final bool atStart;

  @override
  bool get holdsStart => atStart;

  @override
  bool operator ==(Object other) =>
      other is InstanceSetupChecking &&
      other.address == address &&
      other.atStart == atStart;

  @override
  int get hashCode => Object.hash(address, atStart);
}

/// What was entered is not an address Cerberus accepts; nothing was sent
/// (AF-01).
final class InstanceSetupInvalid extends InstanceSetupState {
  const InstanceSetupInvalid(this.problem);

  final InstanceAddressProblem problem;

  @override
  bool operator ==(Object other) =>
      other is InstanceSetupInvalid && other.problem == problem;

  @override
  int get hashCode => problem.hashCode;
}

/// Why a well-formed address was not adopted.
enum InstanceSetupFailure {
  /// The instance could not be reached; a retry is offered (AF-02).
  unreachable,

  /// The instance answered, and did not report ready (AF-03).
  notReady,

  /// The device's vault copy, which belongs to the instance in use, could
  /// not be removed, so the instance was not changed (AF-06).
  vaultNotRemoved,
}

/// [address] was not adopted, for [reason].
final class InstanceSetupFailed extends InstanceSetupState {
  const InstanceSetupFailed(this.address, this.reason);

  final InstanceAddress address;
  final InstanceSetupFailure reason;

  @override
  bool operator ==(Object other) =>
      other is InstanceSetupFailed &&
      other.address == address &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(address, reason);
}

/// The instance at [address] is ready and is not the one in use: adopting it
/// signs the user out and removes the device's vault copy, so the user is
/// asked first (AF-06).
final class InstanceSetupConfirmingChange extends InstanceSetupState {
  const InstanceSetupConfirmingChange(this.address);

  final InstanceAddress address;

  @override
  bool operator ==(Object other) =>
      other is InstanceSetupConfirmingChange && other.address == address;

  @override
  int get hashCode => address.hashCode;
}

/// The confirmed change to [address] is being carried out (AF-06).
final class InstanceSetupChanging extends InstanceSetupState {
  const InstanceSetupChanging(this.address);

  final InstanceAddress address;

  @override
  bool operator ==(Object other) =>
      other is InstanceSetupChanging && other.address == address;

  @override
  int get hashCode => address.hashCode;
}

/// [address] is adopted (step 6); the screen presents sign-in (step 7).
final class InstanceSetupAdopted extends InstanceSetupState {
  const InstanceSetupAdopted(this.address, {this.kept = true});

  final InstanceAddress address;

  /// Whether the address was written to preference storage. When it was
  /// not, it is the instance for this run only, and the screen says so.
  final bool kept;

  @override
  bool operator ==(Object other) =>
      other is InstanceSetupAdopted &&
      other.address == address &&
      other.kept == kept;

  @override
  int get hashCode => Object.hash(address, kept);
}

/// Runs UC-01.
///
/// Not disposed with the setup screen: the check of the build's address runs
/// before any screen exists, and its outcome is what the screen opens with.
class InstanceSetupController extends Notifier<InstanceSetupState> {
  /// What follows the start once an instance is adopted, kept until the
  /// build's address is adopted or another one is chosen instead.
  void Function()? _resumeStart;

  @override
  InstanceSetupState build() {
    ref.onDispose(() => _resumeStart = null);
    return const InstanceSetupIdle();
  }

  bool get _busy =>
      state is InstanceSetupChecking || state is InstanceSetupChanging;

  /// Checks the address the build names, at start, and adopts it when its
  /// instance is ready — without the setup screen (AF-04). Does nothing when
  /// an instance is already adopted or the build names none (step 2).
  ///
  /// The start is held from this call until the outcome. [whenAdopted] runs
  /// once the address is adopted and before the hold is released, so that
  /// whatever follows the start — verifying a stored session — can take the
  /// hold over without a screen showing in between. When the check fails it
  /// is kept, and runs if the user's retry adopts that same address.
  Future<void> checkBuildDefault({void Function()? whenAdopted}) async {
    if (_busy) return;
    final config = ref.read(instanceConfigProvider.notifier);
    final address = config.buildDefault;
    if (ref.read(instanceConfigProvider) != null || address == null) return;

    _resumeStart = whenAdopted;
    state = InstanceSetupChecking(address, atStart: true);

    final result = await ref
        .read(instanceRepositoryProvider)
        .checkReadiness(address);
    if (!ref.mounted) return;

    switch (result) {
      case Success():
        // Kept or not, it is the instance for this run: the build names it
        // again at the next start, so nothing the user chose is lost.
        await config.adopt(address);
        if (!ref.mounted) return;
        AppLog.event('instance.adopted', {'atStart': true});
        _takeResumeStart()?.call();
        state = const InstanceSetupIdle();
      // AF-02 and AF-03 present the setup screen, pre-filled.
      case Failure() && final failure:
        state = InstanceSetupFailed(address, _reasonFor(failure));
    }
  }

  /// Checks the address the user entered and adopts it when its instance is
  /// ready (steps 3–6) — after asking, when it replaces another (AF-06).
  Future<void> submit(String input) async {
    if (_busy) return;

    // Step 4: checked before any request is attempted (AF-01).
    final parsed = InstanceAddress.parse(
      input,
      allowPlainHttp: ref.read(appConfigProvider).allowPlainHttp,
    );
    final address = parsed.address;
    if (address == null) {
      state = InstanceSetupInvalid(parsed.problem!);
      return;
    }

    state = InstanceSetupChecking(address, atStart: false);
    final result = await ref
        .read(instanceRepositoryProvider)
        .checkReadiness(address);
    if (!ref.mounted) return;

    switch (result) {
      case Success():
        final current = ref.read(instanceConfigProvider);
        if (current != null && current != address) {
          state = InstanceSetupConfirmingChange(address);
        } else {
          await _adopt(address, replaces: current);
        }
      case Failure() && final failure:
        state = InstanceSetupFailed(address, _reasonFor(failure));
    }
  }

  /// Checks again the address that could not be reached or was not ready
  /// (AF-02).
  Future<void> retry() async {
    final current = state;
    if (current is! InstanceSetupFailed) return;
    await submit(current.address.toString());
  }

  /// The user edited the address: what was said about the previous one no
  /// longer applies.
  void edited() {
    if (state is InstanceSetupInvalid || state is InstanceSetupFailed) {
      state = const InstanceSetupIdle();
    }
  }

  /// The user confirmed the change of instance (AF-06): the session ends,
  /// the vault copy this device keeps for the previous instance is removed —
  /// there is none on the web — and the new instance is adopted.
  Future<void> confirmChange() async {
    final current = state;
    if (current is! InstanceSetupConfirmingChange) return;
    final address = current.address;
    state = InstanceSetupChanging(address);

    await _endSession();
    if (!ref.mounted) return;

    if (!ref.read(isWebProvider)) {
      final removed = await ref
          .read(instanceRepositoryProvider)
          .removeDeviceVault();
      if (!ref.mounted) return;
      // The copy belongs to the previous instance. While it is there, that
      // instance stays the one in use.
      if (removed is Failure) {
        AppLog.event('instance.change-refused');
        state = InstanceSetupFailed(
          address,
          InstanceSetupFailure.vaultNotRemoved,
        );
        return;
      }
    }

    await _keep(address);
  }

  /// The user declined the change of instance (AF-06): nothing changes.
  void cancelChange() {
    if (state is InstanceSetupConfirmingChange) {
      state = const InstanceSetupIdle();
    }
  }

  /// The screen has presented what an adoption leads to; setup waits for the
  /// user again, should the screen be opened later (AF-06).
  void done() {
    if (state is InstanceSetupAdopted) state = const InstanceSetupIdle();
  }

  /// Adopts [address] where no confirmation is needed: nothing was adopted
  /// before, or [address] is the instance already in use.
  Future<void> _adopt(
    InstanceAddress address, {
    required InstanceAddress? replaces,
  }) async {
    final resume = _takeResumeStart();

    if (replaces == null) {
      // The build's address, ready at last: the start goes on from where its
      // check stopped it (AF-04).
      if (address == ref.read(instanceConfigProvider.notifier).buildDefault) {
        await _keep(address, thenBeforeLeaving: resume);
        return;
      }

      // Another address, with nothing adopted before. A session token still
      // stored on this device was issued by another instance, and is never
      // sent to this one (FR-PV-04).
      await _endSession();
      if (!ref.mounted) return;
    }

    await _keep(address);
  }

  /// Makes [address] the instance and keeps it (step 6). [thenBeforeLeaving]
  /// runs once it is the instance and before the screen is told, so that it
  /// can hold the start before sign-in would show.
  Future<void> _keep(
    InstanceAddress address, {
    void Function()? thenBeforeLeaving,
  }) async {
    final kept = await ref.read(instanceConfigProvider.notifier).adopt(address);
    if (!ref.mounted) return;
    AppLog.event('instance.adopted', {'kept': kept.isSuccess});
    thenBeforeLeaving?.call();
    state = InstanceSetupAdopted(address, kept: kept.isSuccess);
  }

  /// Signs the user out, when there is a session or a stored token to end.
  /// With neither, nothing is touched — so a device whose secure storage is
  /// unavailable is not told about a token it never held.
  Future<void> _endSession() async {
    final token = await ref.read(sessionTokenStoreProvider).read();
    if (!ref.mounted) return;
    if (ref.read(sessionProvider) is SignedOut &&
        (token == null || token.isEmpty)) {
      return;
    }
    await ref.read(sessionProvider.notifier).end();
  }

  void Function()? _takeResumeStart() {
    final resume = _resumeStart;
    _resumeStart = null;
    return resume;
  }

  static InstanceSetupFailure _reasonFor(Failure<void> failure) =>
      failure.kind == FailureKind.unreachable
      ? InstanceSetupFailure.unreachable
      : InstanceSetupFailure.notReady;
}

/// Configuring the instance.
final instanceSetupProvider =
    NotifierProvider<InstanceSetupController, InstanceSetupState>(
      InstanceSetupController.new,
    );
