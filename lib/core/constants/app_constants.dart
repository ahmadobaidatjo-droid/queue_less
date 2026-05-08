class AppConstants {
  AppConstants._();

  static const String appName = 'QueueLess';
  static const int notifyWhenPositionReaches = 3;
  static const int defaultEstimatedServiceTimeMinutes = 5;

  /// **Google Sign-In (Android):** paste the *Web client ID* from Firebase Console:
  /// **Authentication → Sign-in method → Google → Web client ID**
  /// (ends with `.apps.googleusercontent.com`).
  ///
  /// Also add your app’s **SHA-1** (and SHA-256) under **Project settings → Your apps → Android**,
  /// enable **Google** as a sign-in provider, then **re-download** `google-services.json`
  /// so `oauth_client` is no longer empty — otherwise you get `ApiException: 10`.
  static const String googleWebClientId = '';
}
