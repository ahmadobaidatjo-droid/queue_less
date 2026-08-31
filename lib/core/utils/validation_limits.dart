/// Field length and range limits used by [Validators] and the data layer.
///
/// Client checks are for UX; Firestore / Firebase Auth still enforce uniqueness
/// and account rules on the server.
class ValidationLimits {
  ValidationLimits._();

  static const int minNameLength = 2;
  static const int maxNameLength = 100;

  static const int maxEmailLength = 255;

  static const int minPasswordLength = 8;
  static const int maxPasswordLength = 100;

  static const int minPhoneDigits = 10;
  static const int maxPhoneDigits = 15;

  static const int minQueueNameLength = 2;
  static const int maxQueueNameLength = 100;

  static const int maxDescriptionLength = 5000;
  static const int maxLocationLength = 100;

  static const int minServiceMinutes = 1;
  static const int maxServiceMinutes = 480;

  static const int minServiceCounters = 1;
  static const int maxServiceCounters = 50;
}
