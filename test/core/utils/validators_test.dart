import 'package:flutter_test/flutter_test.dart';
import 'package:queue_less/core/utils/input_sanitizer.dart';
import 'package:queue_less/core/utils/validation_limits.dart';
import 'package:queue_less/core/utils/validators.dart';

void main() {
  group('InputSanitizer', () {
    test('trims whitespace', () {
      expect(InputSanitizer.trim('  hello  '), 'hello');
      expect(InputSanitizer.trim(null), '');
    });

    test('normalizes email to lowercase', () {
      expect(
        InputSanitizer.normalizeEmail('  User@Example.COM '),
        'user@example.com',
      );
    });

    test('strips HTML tags', () {
      expect(InputSanitizer.stripHtml('<b>Hello</b> world'), 'Hello world');
    });

    test('escapes HTML special characters', () {
      expect(
        InputSanitizer.escapeHtml('<script>"x" & \'y\'</script>'),
        '&lt;script&gt;&quot;x&quot; &amp; &#x27;y&#x27;&lt;/script&gt;',
      );
    });

    test('sanitizeName collapses inner whitespace', () {
      expect(InputSanitizer.sanitizeName('  Mary   Jane  '), 'Mary Jane');
    });

    test('detects unsafe script-like input', () {
      expect(InputSanitizer.looksUnsafe('<script>alert(1)</script>'), isTrue);
      expect(InputSanitizer.looksUnsafe('javascript:alert(1)'), isTrue);
      expect(InputSanitizer.looksUnsafe('Mary Jane'), isFalse);
    });
  });

  group('Validators.email', () {
    test('requires a value', () {
      expect(Validators.email(null), 'Email is required');
      expect(Validators.email('   '), 'Email is required');
    });

    test('accepts a valid email', () {
      expect(Validators.email('user@example.com'), isNull);
      expect(Validators.email('  User@Example.com  '), isNull);
    });

    test('rejects consecutive dots in the local part', () {
      expect(Validators.email('john..doe@example.com'), isNotNull);
    });

    test('rejects missing domain', () {
      expect(Validators.email('user@'), isNotNull);
      expect(Validators.email('user'), isNotNull);
    });

    test('rejects overlong emails', () {
      final local = 'a' * 250;
      expect(Validators.email('$local@example.com'), isNotNull);
    });
  });

  group('Validators.password', () {
    const strong = 'Abcd1234!';

    test('requires complexity on registration', () {
      expect(Validators.password(null), 'Password is required');
      expect(Validators.password('short1!'), isNotNull);
      expect(Validators.password('abcdefgh1!'), isNotNull);
      expect(Validators.password('ABCDEFGH1!'), isNotNull);
      expect(Validators.password('Abcdefgh!'), isNotNull);
      expect(Validators.password('Abcdefgh1'), isNotNull);
      expect(Validators.password(strong), isNull);
    });

    test('rejects more than 3 consecutive identical characters', () {
      expect(Validators.password('Abcdssss1!'), isNotNull);
    });

    test('rejects common passwords', () {
      expect(Validators.password('Welcome1!'), isNotNull);
    });

    test('rejects passwords that contain the user name or email', () {
      expect(
        Validators.password('MaryJane1!', name: 'Mary Jane'),
        isNotNull,
      );
      expect(
        Validators.password('Johnny99!', email: 'johnny@example.com'),
        isNotNull,
      );
    });
  });

  group('Validators.loginPassword', () {
    test('allows existing weaker passwords', () {
      expect(Validators.loginPassword('123456'), isNull);
    });

    test('still requires a value', () {
      expect(Validators.loginPassword(''), 'Password is required');
    });
  });

  group('Validators.confirmPassword', () {
    test('requires a match', () {
      expect(Validators.confirmPassword('Abcd1234!', 'Abcd1234!'), isNull);
      expect(Validators.confirmPassword('Abcd1234!', 'other'), isNotNull);
      expect(Validators.confirmPassword('', 'Abcd1234!'), isNotNull);
    });
  });

  group('Validators.name', () {
    test('accepts letters, hyphens, and apostrophes', () {
      expect(Validators.name('Mary Jane'), isNull);
      expect(Validators.name("O'Brien"), isNull);
      expect(Validators.name('Jean-Luc'), isNull);
      expect(Validators.name('José'), isNull);
    });

    test('rejects numbers and too-short names', () {
      expect(Validators.name('A'), isNotNull);
      expect(Validators.name('John2'), isNotNull);
      expect(Validators.name('   '), isNotNull);
    });
  });

  group('Validators.phone', () {
    test('accepts international format', () {
      expect(Validators.phone('+1 202-555-0123'), isNull);
      expect(Validators.phone('2025550123'), isNull);
    });

    test('rejects too few digits', () {
      expect(Validators.phone('12345'), isNotNull);
    });

    test('can be optional', () {
      expect(Validators.phone('', required: false), isNull);
      expect(Validators.phone('', required: true), isNotNull);
    });
  });

  group('queue fields', () {
    test('queueName is required with length limits', () {
      expect(Validators.queueName(''), isNotNull);
      expect(Validators.queueName('ER'), isNull);
      expect(
        Validators.queueName('x' * (ValidationLimits.maxQueueNameLength + 1)),
        isNotNull,
      );
    });

    test('description and location are optional with max length', () {
      expect(Validators.queueDescription(''), isNull);
      expect(Validators.location(''), isNull);
      expect(Validators.location('Building A, Floor 2'), isNull);
    });

    test('estimatedServiceMinutes and serviceCounters enforce ranges', () {
      expect(Validators.estimatedServiceMinutes('5'), isNull);
      expect(Validators.estimatedServiceMinutes('0'), isNotNull);
      expect(Validators.estimatedServiceMinutes('999'), isNotNull);
      expect(Validators.serviceCounters('1'), isNull);
      expect(Validators.serviceCounters('0'), isNotNull);
      expect(Validators.serviceCounters('51'), isNotNull);
    });
  });
}
