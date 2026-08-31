import 'input_sanitizer.dart';
import 'validation_limits.dart';

/// Client-side form validators. Sanitize a copy, then check type → format →
/// length → range. Never trust these alone; Firebase still validates on write.
class Validators {
  Validators._();

  static final _emailFormat = RegExp(
    r"^[a-z0-9.!#$%&'*+/=?^_`{|}~-]+@"
    r'[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?'
    r'(?:\.[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?)+$',
  );

  static final _nameFormat = RegExp(
    r"^[\p{L}]+(?:[ '\-][\p{L}]+)*$",
    unicode: true,
  );

  static final _phoneAllowed = RegExp(r'^\+?[\d\s\-]+$');
  static final _digitsOnly = RegExp(r'\D');
  static final _consecutiveRepeat = RegExp(r'(.)\1{3}');
  static final _upper = RegExp(r'[A-Z]');
  static final _lower = RegExp(r'[a-z]');
  static final _digit = RegExp(r'[0-9]');
  static final _special = RegExp(r'[!@#$%^&*]');

  static const _commonPasswords = {
    'password',
    'password1',
    'password123',
    'qwerty',
    'qwerty123',
    '12345678',
    '123456789',
    '1234567890',
    '11111111',
    'abc12345',
    'letmein',
    'welcome',
    'welcome1',
    'welcome1!',
    'admin123',
    'iloveyou',
    'monkey12',
    'passw0rd',
    'queueless',
  };

  static const passwordHint =
      '8+ characters with upper, lower, number, and a symbol (!@#\$%^&*)';

  static String? required(String? value, [String fieldName = 'This field']) {
    if (InputSanitizer.sanitizeText(value).isEmpty) {
      return '$fieldName is required';
    }
    if (InputSanitizer.looksUnsafe(value)) {
      return '$fieldName contains invalid characters';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || InputSanitizer.trim(value).isEmpty) {
      return 'Email is required';
    }
    final email = InputSanitizer.normalizeEmail(value);
    if (email.length > ValidationLimits.maxEmailLength) {
      return 'Email must be at most ${ValidationLimits.maxEmailLength} characters';
    }
    final at = email.indexOf('@');
    if (at <= 0) {
      return 'Please enter a valid email';
    }
    final local = email.substring(0, at);
    if (local.contains('..') || local.startsWith('.') || local.endsWith('.')) {
      return 'Please enter a valid email';
    }
    if (!_emailFormat.hasMatch(email)) {
      return 'Please enter a valid email';
    }
    return null;
  }

  /// Registration / change-password rules. Do not use on login — existing
  /// accounts may predate these checks.
  static String? password(
    String? value, {
    String? name,
    String? email,
  }) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < ValidationLimits.minPasswordLength) {
      return 'Password must be at least ${ValidationLimits.minPasswordLength} characters';
    }
    if (value.length > ValidationLimits.maxPasswordLength) {
      return 'Password must be at most ${ValidationLimits.maxPasswordLength} characters';
    }
    if (!_upper.hasMatch(value)) {
      return 'Password must include an uppercase letter';
    }
    if (!_lower.hasMatch(value)) {
      return 'Password must include a lowercase letter';
    }
    if (!_digit.hasMatch(value)) {
      return 'Password must include a number';
    }
    if (!_special.hasMatch(value)) {
      return 'Password must include a special character (!@#\$%^&*)';
    }
    if (_consecutiveRepeat.hasMatch(value)) {
      return 'Password cannot have more than 3 identical characters in a row';
    }
    final lowerPassword = value.toLowerCase();
    if (_commonPasswords.contains(lowerPassword)) {
      return 'This password is too common. Choose a stronger one';
    }

    final namePart = InputSanitizer.sanitizeName(name).toLowerCase();
    if (_containsName(lowerPassword, namePart)) {
      return 'Password cannot contain your name';
    }
    final emailLocal = InputSanitizer.normalizeEmail(email).split('@').first;
    if (emailLocal.length >= 3 &&
        lowerPassword.contains(emailLocal.toLowerCase())) {
      return 'Password cannot contain your email';
    }
    return null;
  }

  static bool _containsName(String lowerPassword, String namePart) {
    if (namePart.length < 3) return false;
    final compact = namePart.replaceAll(' ', '');
    if (lowerPassword.contains(namePart)) return true;
    if (compact.length >= 3 && lowerPassword.contains(compact)) return true;
    for (final token in namePart.split(' ')) {
      if (token.length >= 3 && lowerPassword.contains(token)) return true;
    }
    return false;
  }

  /// Login only: require a password without enforcing new complexity rules.
  static String? loginPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length > ValidationLimits.maxPasswordLength) {
      return 'Password must be at most ${ValidationLimits.maxPasswordLength} characters';
    }
    return null;
  }

  static String? confirmPassword(String? value, String? password) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password';
    }
    if (value != password) {
      return 'Passwords do not match';
    }
    return null;
  }

  static String? name(String? value) {
    final sanitized = InputSanitizer.sanitizeName(value);
    if (sanitized.isEmpty) {
      return 'Name is required';
    }
    if (InputSanitizer.looksUnsafe(value)) {
      return 'Name contains invalid characters';
    }
    if (sanitized.length < ValidationLimits.minNameLength) {
      return 'Name must be at least ${ValidationLimits.minNameLength} characters';
    }
    if (sanitized.length > ValidationLimits.maxNameLength) {
      return 'Name must be at most ${ValidationLimits.maxNameLength} characters';
    }
    if (!_nameFormat.hasMatch(sanitized)) {
      return 'Name can only include letters, spaces, hyphens, and apostrophes';
    }
    return null;
  }

  static String? phone(String? value, {bool required = true}) {
    final sanitized = InputSanitizer.sanitizeText(value);
    if (sanitized.isEmpty) {
      return required ? 'Phone number is required' : null;
    }
    if (!_phoneAllowed.hasMatch(sanitized)) {
      return 'Please enter a valid phone number';
    }
    final digits = sanitized.replaceAll(_digitsOnly, '');
    if (digits.length < ValidationLimits.minPhoneDigits) {
      return 'Phone number must have at least ${ValidationLimits.minPhoneDigits} digits';
    }
    if (digits.length > ValidationLimits.maxPhoneDigits) {
      return 'Phone number must have at most ${ValidationLimits.maxPhoneDigits} digits';
    }
    return null;
  }

  static String? queueName(String? value) {
    final sanitized = InputSanitizer.sanitizeText(value);
    if (sanitized.isEmpty) {
      return 'Queue name is required';
    }
    if (InputSanitizer.looksUnsafe(value)) {
      return 'Queue name contains invalid characters';
    }
    if (sanitized.length < ValidationLimits.minQueueNameLength) {
      return 'Queue name must be at least ${ValidationLimits.minQueueNameLength} characters';
    }
    if (sanitized.length > ValidationLimits.maxQueueNameLength) {
      return 'Queue name must be at most ${ValidationLimits.maxQueueNameLength} characters';
    }
    return null;
  }

  static String? queueDescription(String? value) {
    final sanitized = InputSanitizer.sanitizeText(value);
    if (sanitized.isEmpty) return null;
    if (InputSanitizer.looksUnsafe(value)) {
      return 'Description contains invalid characters';
    }
    if (sanitized.length > ValidationLimits.maxDescriptionLength) {
      return 'Description must be at most ${ValidationLimits.maxDescriptionLength} characters';
    }
    return null;
  }

  static String? location(String? value) {
    final sanitized = InputSanitizer.sanitizeText(value);
    if (sanitized.isEmpty) return null;
    if (InputSanitizer.looksUnsafe(value)) {
      return 'Location contains invalid characters';
    }
    if (sanitized.length > ValidationLimits.maxLocationLength) {
      return 'Location must be at most ${ValidationLimits.maxLocationLength} characters';
    }
    return null;
  }

  static String? estimatedServiceMinutes(String? value) {
    return _intInRange(
      value,
      fieldName: 'Estimated service time',
      min: ValidationLimits.minServiceMinutes,
      max: ValidationLimits.maxServiceMinutes,
      unitHint: 'minutes',
    );
  }

  static String? serviceCounters(String? value) {
    return _intInRange(
      value,
      fieldName: 'Number of service providers',
      min: ValidationLimits.minServiceCounters,
      max: ValidationLimits.maxServiceCounters,
    );
  }

  static String? _intInRange(
    String? value, {
    required String fieldName,
    required int min,
    required int max,
    String? unitHint,
  }) {
    final trimmed = InputSanitizer.trim(value);
    if (trimmed.isEmpty) {
      return '$fieldName is required';
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null) {
      return 'Please enter a valid number';
    }
    if (parsed < min || parsed > max) {
      final unit = unitHint == null ? '' : ' $unitHint';
      return '$fieldName must be between $min and $max$unit';
    }
    return null;
  }
}
