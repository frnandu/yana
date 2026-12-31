// lib/config/app_features.dart

class AppFeatures {
  // Compile-time flags from --dart-define (see .github/workflows/release.yml).
  // Without any define everything is on, matching the default `full` flavor, so a
  // plain `flutter run` gives the full app. The wallet build passes explicit falses.
  static const bool enableWallet =
      bool.fromEnvironment('ENABLE_WALLET', defaultValue: true);
  static const bool enableSocial =
      bool.fromEnvironment('ENABLE_SOCIAL', defaultValue: true);
  static const bool enableCommunities =
      bool.fromEnvironment('ENABLE_COMMUNITIES', defaultValue: false); // off unless asked for, as in releases
  static const bool enableDm =
      bool.fromEnvironment('ENABLE_DM', defaultValue: true);
  static const bool enableSearch =
      bool.fromEnvironment('ENABLE_SEARCH', defaultValue: true);
  static const bool enableNotifications =
      bool.fromEnvironment('ENABLE_NOTIFICATIONS', defaultValue: true);

  // Helper method to check if only wallet feature is enabled
  static bool get isWalletOnly =>
      enableWallet &&
      !enableSocial &&
      !enableCommunities &&
      !enableDm &&
      !enableSearch &&
      !enableNotifications;

  // Helper method to print active features, useful for debugging
  static void printActiveFeatures() {
    print('Active App Features:');
    print('  Wallet: $enableWallet');
    print('  Social: $enableSocial');
    print('  Communities: $enableCommunities');
    print('  DM: $enableDm');
    print('  Search: $enableSearch');
    print('  Notifications: $enableNotifications');
    print('  Wallet Only: $isWalletOnly');
  }
}
