class AppConstants {
  AppConstants._();

  static const String appName = 'QueueLess';
  static const int notifyWhenPositionReaches = 3;
  static const int defaultEstimatedServiceTimeMinutes = 5;

  /// Web OAuth client ID from Firebase (`google-services.json` `client_type: 3`).
  /// Required on Android so Google Sign-In can return an ID token for Firebase Auth.
  static const String googleWebClientId =
      '782372816327-0df07u18kl7hibbh14q90dn32nqcc3vj.apps.googleusercontent.com';
}
