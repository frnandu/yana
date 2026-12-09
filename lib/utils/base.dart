import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:ndk/ndk.dart';
import 'package:ndk_flutter/ndk_flutter.dart' show Nip55EventSigner, Nip55Signer;
import 'package:yana/config/app_features.dart';
import 'package:yana/main.dart';
import 'package:yana/nostr/client_utils/keys.dart';
import 'package:yana/provider/data_util.dart';
import 'package:yana/utils/string_util.dart';

class Base {
  static const double BASE_PADDING = 12;
  static const double BASE_PADDING_HALF = 6;
  static double BASE_FONT_SIZE = 16;
  static double BASE_FONT_SIZE_PC = 16;
}

/// Signer for a stored account: NIP-55 external signer app, local key, or read-only.
EventSigner createEventSigner({
  required String publicKey,
  String? privateKey,
  bool isExternalSigner = false,
  String? externalSignerPackage,
}) {
  if (isExternalSigner) {
    return Nip55EventSigner(
        publicKey: publicKey,
        nip55Signer: Nip55Signer(package: externalSignerPackage));
  }
  return Bip340EventSigner(privateKey: privateKey, publicKey: publicKey);
}

/// Signer for the account currently selected in settings.
EventSigner createEventSignerForCurrentKey() {
  String key = settingProvider.key!;
  bool isPrivate = settingProvider.isPrivateKey;
  return createEventSigner(
    publicKey: isPrivate ? getPublicKey(key) : key,
    privateKey: isPrivate ? key : null,
    isExternalSigner: settingProvider.isExternalSignerKey,
    externalSignerPackage: settingProvider.externalSignerPackage,
  );
}

Future<void> doLogin(
    String key, bool pubOnly, bool newKey, bool isExternalSigner,
    {String? externalSignerPackage}) async {
  EasyLoading.showToast("Initializing...",
      dismissOnTap: true,
      duration: const Duration(seconds: 15),
      maskType: EasyLoadingMaskType.black);

  if (StringUtil.isBlank(key)) {
    EasyLoading.showError("Private key is null",
        dismissOnTap: true, duration: const Duration(seconds: 3));
    return;
  }
  try {
    bool isPublic = pubOnly || Nip19.isPubkey(key);
    if (Nip19.isPubkey(key) || Nip19.isPrivateKey(key)) {
      key = Nip19.decode(key);
    }
    sharedPreferences.remove(DataKey.NOTIFICATIONS_TIMESTAMP);
    sharedPreferences.remove(DataKey.FEED_POSTS_TIMESTAMP);
    sharedPreferences.remove(DataKey.FEED_REPLIES_TIMESTAMP);
    if (AppFeatures.enableNotifications) {
      notificationsProvider?.clear();
      newNotificationsProvider?.clear();
    }
    followEventProvider?.clear();
    followNewEventProvider?.clear();
    await settingProvider.addAndChangeKey(key, !isPublic, isExternalSigner,
        updateUI: false, externalSignerPackage: externalSignerPackage);
    ndk.accounts.loginExternalSigner(signer: createEventSignerForCurrentKey());

    await initRelayManager(isPublic ? key : getPublicKey(key), newKey);
  } catch (e) {
    EasyLoading.showError(e.toString(), duration: const Duration(seconds: 5));
  }
}

Future<void> initRelayManager(String publicKey, bool newKey) async {
  await initRelays(newKey: newKey);
  await EasyLoading.dismiss();
  await EasyLoading.showToast("loading feed...",
      dismissOnTap: true,
      duration: const Duration(seconds: 15),
      maskType: EasyLoadingMaskType.black);
  followEventProvider?.loadCachedFeed();
  if (AppFeatures.enableWallet) {
    nwcProvider?.init();
  }
  settingProvider.notifyListeners();
  await EasyLoading.dismiss();

  firstLogin = true;
}
