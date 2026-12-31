/// The instance setup screen (UC-01, `/setup`).
///
/// Where the address of the Cerberus instance is entered: at first start,
/// when the build names none (step 2) or the one it names could not be
/// adopted (AF-04), and later, to change it (AF-06). An address is refused on
/// the field before anything is sent (AF-01); an instance that cannot be
/// reached (AF-02) or is not ready (AF-03) is reported and not adopted, in
/// the application's own words — a readiness report names no dependency, and
/// this screen names none either.
library;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/config/device_settings.dart';
import '../../../core/config/instance_address.dart';
import '../../../core/config/instance_config.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/notice_card.dart';
import '../../../shared/widgets/page_frame.dart';
import '../state/instance_setup_controller.dart';

/// Asks for the instance address, checks it and adopts it.
class InstanceSetupScreen extends ConsumerStatefulWidget {
  const InstanceSetupScreen({super.key});

  static const addressField = Key('setup.address');
  static const submitButton = Key('setup.submit');
  static const progress = Key('setup.progress');
  static const currentInstance = Key('setup.current');
  static const cancelButton = Key('setup.cancel');
  static const failureMessage = Key('setup.failure');
  static const retryButton = Key('setup.retry');
  static const changeDialog = Key('setup.change-dialog');
  static const confirmChangeButton = Key('setup.change.confirm');
  static const cancelChangeButton = Key('setup.change.cancel');
  static const notKeptNotice = Key('setup.not-kept');
  static const continueButton = Key('setup.continue');

  @override
  ConsumerState<InstanceSetupScreen> createState() =>
      _InstanceSetupScreenState();
}

class _InstanceSetupScreenState extends ConsumerState<InstanceSetupScreen> {
  late final TextEditingController _address;

  @override
  void initState() {
    super.initState();
    // Pre-filled with the address the screen is about: the one that was just
    // refused adoption — the build's own, after its check at start failed
    // (AF-04) — or the instance in use (AF-06).
    final initial = switch (ref.read(instanceSetupProvider)) {
      InstanceSetupFailed(:final address) ||
      InstanceSetupChecking(:final address) ||
      InstanceSetupConfirmingChange(:final address) ||
      InstanceSetupChanging(:final address) => address,
      _ => ref.read(instanceConfigProvider),
    };
    _address = TextEditingController(text: initial?.toString() ?? '');
  }

  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  InstanceSetupController get _controller =>
      ref.read(instanceSetupProvider.notifier);

  bool get _canSubmit => _address.text.trim().isNotEmpty;

  Future<void> _submit() async {
    if (!_canSubmit) return;
    await _controller.submit(_address.text);
  }

  void _onEdited(String _) {
    _controller.edited();
    setState(() {});
  }

  void _onStateChanged(InstanceSetupState? previous, InstanceSetupState next) {
    switch (next) {
      case InstanceSetupConfirmingChange():
        _confirmChange();
      // Step 7. An address that could not be kept waits for the user to have
      // read that first.
      case InstanceSetupAdopted(kept: true):
        _presentSignIn();
      default:
        break;
    }
  }

  /// Step 7: sign-in is presented — or, for a user whose session stands,
  /// wherever the guard leads on from it.
  void _presentSignIn() {
    _controller.done();
    context.go(Routes.signIn);
  }

  /// Back to where the user came from, changing nothing (AF-06). The guard
  /// decides whether they may still be there.
  void _cancel() {
    _controller
      ..edited()
      ..done();
    context.go(
      Routes.rememberedIn(GoRouterState.of(context).uri) ?? Routes.home,
    );
  }

  Future<void> _confirmChange() async {
    final controller = _controller;
    final web = ref.read(isWebProvider);
    final confirmed = await showBifrostDialogRoute<bool>(
      context: context,
      size: BifrostDialogSize.confirmation,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return BifrostDialogLayout(
          key: InstanceSetupScreen.changeDialog,
          title: l10n.setupChangeTitle,
          size: BifrostDialogSize.confirmation,
          // The web keeps no copy of the vault, so there is none to speak of.
          content: Text(web ? l10n.setupChangeBodyWeb : l10n.setupChangeBody),
          actions: [
            TextButton(
              key: InstanceSetupScreen.cancelChangeButton,
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.setupChangeCancel),
            ),
            FilledButton(
              key: InstanceSetupScreen.confirmChangeButton,
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.setupChangeConfirm),
            ),
          ],
        );
      },
    );

    // Dismissing the question is declining it: nothing changes by default.
    if (confirmed ?? false) {
      await controller.confirmChange();
    } else {
      controller.cancelChange();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    ref.listen(instanceSetupProvider, _onStateChanged);
    final state = ref.watch(instanceSetupProvider);
    final current = ref.watch(instanceConfigProvider);
    final busy =
        state is InstanceSetupChecking || state is InstanceSetupChanging;
    final notKept = state is InstanceSetupAdopted && !state.kept;
    final editable =
        !busy && !notKept && state is! InstanceSetupConfirmingChange;

    return Scaffold(
      appBar: pageFrameBar(context, title: Text(l10n.setupTitle)),
      body: PageFrame(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.setupIntro),
            if (current != null) ...[
              const SizedBox(height: BifrostSpace.s8),
              Text(
                l10n.setupCurrentInstance(current.toString()),
                key: InstanceSetupScreen.currentInstance,
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: BifrostSpace.s24),
            TextField(
              key: InstanceSetupScreen.addressField,
              controller: _address,
              enabled: editable,
              keyboardType: TextInputType.url,
              autofillHints: const [AutofillHints.url],
              textInputAction: TextInputAction.done,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: _onEdited,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: l10n.setupAddressLabel,
                hintText: l10n.setupAddressHint,
                // AF-01: rejected inline, on the field.
                errorText: switch (state) {
                  InstanceSetupInvalid(:final problem) => _problemText(
                    l10n,
                    problem,
                  ),
                  _ => null,
                },
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: BifrostSpace.s24),
            if (busy)
              const Center(
                child: CircularProgressIndicator(
                  key: InstanceSetupScreen.progress,
                ),
              )
            else
              FilledButton(
                key: InstanceSetupScreen.submitButton,
                onPressed: editable && _canSubmit ? _submit : null,
                child: Text(l10n.setupSubmit),
              ),
            // AF-06: a way back that changes nothing, once there is an
            // instance to go back to.
            if (current != null && !notKept) ...[
              const SizedBox(height: BifrostSpace.s8),
              TextButton(
                key: InstanceSetupScreen.cancelButton,
                onPressed: busy ? null : _cancel,
                child: Text(l10n.setupCancel),
              ),
            ],
            if (state case InstanceSetupFailed(:final reason)) ...[
              const SizedBox(height: BifrostSpace.s24),
              _FailureNotice(reason: reason, onRetry: _controller.retry),
            ],
            if (notKept) ...[
              const SizedBox(height: BifrostSpace.s24),
              _NotKeptNotice(onContinue: _presentSignIn),
            ],
          ],
        ),
      ),
    );
  }

  static String _problemText(
    AppLocalizations l10n,
    InstanceAddressProblem problem,
  ) => switch (problem) {
    InstanceAddressProblem.malformed => l10n.setupAddressMalformed,
    InstanceAddressProblem.plainHttpNotAllowed => l10n.setupAddressPlainHttp,
    InstanceAddressProblem.unsupportedScheme => l10n.setupAddressScheme,
    InstanceAddressProblem.unexpectedParts => l10n.setupAddressParts,
  };
}

/// Why the address was not adopted (AF-02, AF-03, AF-06).
class _FailureNotice extends StatelessWidget {
  const _FailureNotice({required this.reason, required this.onRetry});

  final InstanceSetupFailure reason;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final strong = Theme.of(context).textTheme.titleSmall?.fontWeight;
    final (title, body) = switch (reason) {
      InstanceSetupFailure.unreachable => (
        l10n.setupUnreachableTitle,
        l10n.setupUnreachableBody,
      ),
      // The instance's readiness report names no dependency, and neither
      // does this.
      InstanceSetupFailure.notReady => (
        l10n.setupNotReadyTitle,
        l10n.setupNotReadyBody,
      ),
      InstanceSetupFailure.vaultNotRemoved => (
        l10n.setupVaultNotRemovedTitle,
        l10n.setupVaultNotRemovedBody,
      ),
    };

    return Semantics(
      liveRegion: true,
      child: NoticeCard.error(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: TextStyle(fontWeight: strong)),
            const SizedBox(height: BifrostSpace.s8),
            Text(body, key: InstanceSetupScreen.failureMessage),
            // AF-02: a retry is offered for an instance that did not answer.
            if (reason == InstanceSetupFailure.unreachable) ...[
              const SizedBox(height: BifrostSpace.s4),
              BifrostLinkButton(
                key: InstanceSetupScreen.retryButton,
                onPressed: onRetry,
                label: Text(l10n.setupRetry),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The adopted address could not be written to preference storage: it is the
/// instance for this run, and the user is told before going on.
class _NotKeptNotice extends StatelessWidget {
  const _NotKeptNotice({required this.onContinue});

  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final strong = Theme.of(context).textTheme.titleSmall?.fontWeight;

    return Semantics(
      liveRegion: true,
      child: NoticeCard.info(
        key: InstanceSetupScreen.notKeptNotice,
        // Not an error: the instance is adopted. The words are a caution.
        icon: BifrostTone.warning.icon,
        footer: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: FilledButton(
            key: InstanceSetupScreen.continueButton,
            onPressed: onContinue,
            child: Text(l10n.setupContinue),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.setupNotKeptTitle, style: TextStyle(fontWeight: strong)),
            const SizedBox(height: BifrostSpace.s8),
            Text(l10n.setupNotKeptBody),
          ],
        ),
      ),
    );
  }
}
