// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Cerberus';

  @override
  String get notAvailableTitle => 'Not available';

  @override
  String get notAvailableProtocol =>
      'This part of the vault waits for the Cerberus protocol to pass its security review. Nothing that encrypts, decrypts or unlocks is offered until then.';

  @override
  String get notAvailableStorageMode =>
      'This is only available when the device keeps an encrypted copy of the vault. This device runs online only.';

  @override
  String get notAvailableDeviceProfile =>
      'This device is restricted to one profile, and this content is outside it.';

  @override
  String get notFoundTitle => 'Page not found';

  @override
  String get notFoundBody => 'There is nothing at this address.';

  @override
  String get pendingFeatureBody =>
      'This screen is not available in this version yet.';

  @override
  String get setupTitle => 'Instance';

  @override
  String get setupAction => 'Instance';

  @override
  String get setupIntro =>
      'Enter the address of the Cerberus instance that keeps your vault. Cerberus talks to this instance and to nothing else.';

  @override
  String get setupAddressLabel => 'Instance address';

  @override
  String get setupAddressHint => 'https://cerberus.example.com';

  @override
  String get setupSubmit => 'Connect';

  @override
  String get setupChecking => 'Checking the instance…';

  @override
  String get setupAddressMalformed =>
      'Enter a full address, such as https://cerberus.example.com.';

  @override
  String get setupAddressPlainHttp =>
      'The address must begin with https://. Plain HTTP is not accepted.';

  @override
  String get setupAddressScheme => 'The address must begin with https://.';

  @override
  String get setupAddressParts =>
      'Enter the address alone, without a user name, a query or a fragment.';

  @override
  String get setupUnreachableTitle => 'Instance unreachable';

  @override
  String get setupUnreachableBody =>
      'Nothing answered at this address. Check the address and your connection, then try again.';

  @override
  String get setupRetry => 'Try again';

  @override
  String get setupNotReadyTitle => 'Instance unavailable';

  @override
  String get setupNotReadyBody =>
      'The instance at this address is not available right now. Try again later, or check the address.';

  @override
  String get setupVaultNotRemovedTitle => 'Instance not changed';

  @override
  String get setupVaultNotRemovedBody =>
      'The copy of your vault on this device couldn\'t be removed, and it belongs to the instance Cerberus is using. Cerberus keeps using that instance.';

  @override
  String setupCurrentInstance(String address) {
    return 'Cerberus is using $address.';
  }

  @override
  String get setupCancel => 'Cancel';

  @override
  String get setupChangeTitle => 'Change the instance?';

  @override
  String get setupChangeBody =>
      'You will be signed out, and the copy of your vault kept on this device will be removed, because it belongs to the instance Cerberus is using now.';

  @override
  String get setupChangeBodyWeb =>
      'You will be signed out of the instance Cerberus is using now.';

  @override
  String get setupChangeConfirm => 'Change instance';

  @override
  String get setupChangeCancel => 'Keep this instance';

  @override
  String get setupNotKeptTitle => 'This address can\'t be saved';

  @override
  String get setupNotKeptBody =>
      'Cerberus uses this instance until the app closes, but the address couldn\'t be saved on this device. You will be asked for it again next time.';

  @override
  String get setupContinue => 'Continue';

  @override
  String get signInTitle => 'Sign in';

  @override
  String get signInEmailLabel => 'Email';

  @override
  String get signInPasswordLabel => 'Password';

  @override
  String get signInSubmit => 'Sign in';

  @override
  String get signInVaultStaysLocked => 'Signing in does not unlock your vault.';

  @override
  String get signInConnectionLostTitle => 'Connection lost';

  @override
  String get signInRetry => 'Try again';

  @override
  String get signInSessionNotKeptTitle => 'This session can\'t be kept';

  @override
  String get signInSessionNotKeptBody =>
      'This device\'s secure storage is unavailable, so Cerberus can\'t keep your session. Nothing will be saved to a file or to preferences instead. You can continue until you close Cerberus, and you\'ll need to sign in again next time.';

  @override
  String get signInContinueForThisRun => 'Continue for now';

  @override
  String get signInDiscardSession => 'Cancel';

  @override
  String get challengeTitle => 'Second factor';

  @override
  String get challengeIntro =>
      'Your sign-in needs a second factor. Enter a code from:';

  @override
  String get challengeMethodApp => 'Your authenticator app';

  @override
  String get challengeMethodEmail => 'A code sent to your email';

  @override
  String get challengeCodeLabel => 'Code';

  @override
  String get challengeSubmit => 'Verify';

  @override
  String get challengeRefusedHint =>
      'You can enter another code, or sign in again.';

  @override
  String get challengeRepeatSignIn => 'Sign in again';

  @override
  String get challengeBackToSignIn => 'Back to sign in';

  @override
  String get startingTitle => 'Cerberus';

  @override
  String get startingVerifying => 'Checking your session…';

  @override
  String get startingConnectionLostTitle => 'Connection lost';

  @override
  String get startingNotVerifiedTitle => 'Your session couldn\'t be checked';

  @override
  String get startingRetry => 'Try again';

  @override
  String get signInSessionEnded =>
      'Your session ended. Sign in again to continue.';

  @override
  String get signInDismissNotice => 'Dismiss';

  @override
  String get signInTokenNotDeleted =>
      'You\'re signed out, but this device\'s secure storage couldn\'t delete the session token. It will be replaced the next time you sign in.';

  @override
  String get signInVaultNotRemoved =>
      'You\'re signed out, but the vault copy on this device couldn\'t be removed. It is still encrypted.';

  @override
  String get signOutAction => 'Sign out';

  @override
  String get signOutStorageTitle => 'Keep the vault on this device?';

  @override
  String get signOutStorageBody =>
      'This device can keep its copy of your vault for offline use. The copy is ciphertext only: it can\'t be read without unlocking the vault. Removing it deletes it from this device.';

  @override
  String get signOutKeepVault => 'Keep on this device';

  @override
  String get signOutRemoveVault => 'Remove from this device';

  @override
  String get signOutCancel => 'Cancel';

  @override
  String get signOutLossTitle => 'Lose offline edits?';

  @override
  String signOutLossBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count edits made offline haven\'t been uploaded yet. Removing the vault from this device loses them.',
      one: '1 edit made offline hasn\'t been uploaded yet. Removing the vault from this device loses it.',
    );
    return '$_temp0';
  }

  @override
  String get signOutRemoveAnyway => 'Remove and lose them';

  @override
  String get settingsAction => 'Settings';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsThemeLabel => 'Theme';

  @override
  String get settingsThemeLight => 'Light';

  @override
  String get settingsThemeDark => 'Dark';

  @override
  String get settingsThemeSystem => 'System';

  @override
  String get settingsAutoLockLabel => 'Auto-lock';

  @override
  String get settingsAutoLockHelp =>
      'Lock the vault after this long without interaction.';

  @override
  String get settingsClipboardLabel => 'Clear the clipboard';

  @override
  String get settingsClipboardHelp =>
      'Clear a copied value from the clipboard after this long, unless something else replaced it.';

  @override
  String get settingsWaitsForProtocol =>
      'Takes effect once the vault can be unlocked, which waits for the Cerberus protocol to pass its security review.';

  @override
  String get settingsIntervalNever => 'Never';

  @override
  String settingsIntervalSeconds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seconds',
      one: '1 second',
    );
    return '$_temp0';
  }

  @override
  String settingsIntervalMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String settingsIntervalHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String get settingsNeverAutoLockTitle => 'Never lock automatically?';

  @override
  String get settingsNeverAutoLockBody =>
      'An unattended device would stay unlocked: anyone who picks it up could read your vault until you lock it or sign out.';

  @override
  String get settingsNeverClipboardTitle => 'Never clear the clipboard?';

  @override
  String get settingsNeverClipboardBody =>
      'Copied secrets would stay on the clipboard, readable by every other application on this device.';

  @override
  String get settingsNeverConfirm => 'Turn off';

  @override
  String get settingsNeverCancel => 'Cancel';

  @override
  String get settingsWebNotice =>
      'These preferences last only for this visit. The next visit starts from the defaults.';

  @override
  String get settingsNotKept =>
      'This choice applies until the app closes, but it couldn\'t be saved on this device.';
}
