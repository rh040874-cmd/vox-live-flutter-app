class RegistrationValidationException implements Exception {
  final String message;
  const RegistrationValidationException(this.message);

  @override
  String toString() => message;
}

/// Shared, surrogate-safe registration input validation and normalization rules.
/// Ensures identical constraints across AuthScreen UI validators, AuthService,
/// PendingRegistrationStore, and Firestore security rules (which evaluate String.size()
/// in UTF-16 code units).
class RegistrationValidation {
  const RegistrationValidation._();

  static const int maxDisplayNameLength = 50;
  static const int maxEmailLength = 100;
  static const int maxCountryNameLength = 80;
  static const int maxCountryFlagLength = 16;
  static const int minAge = 13;
  static const int maxAge = 120;
  static const int defaultRegistrationAge = 18;

  /// Returns true if [value] contains an unpaired UTF-16 high or low surrogate.
  static bool hasLoneSurrogate(String value) {
    for (var i = 0; i < value.length; i++) {
      final code = value.codeUnitAt(i);
      if (code >= 0xD800 && code <= 0xDBFF) {
        if (i + 1 >= value.length) return true;
        final next = value.codeUnitAt(i + 1);
        if (next < 0xDC00 || next > 0xDFFF) return true;
        i++;
      } else if (code >= 0xDC00 && code <= 0xDFFF) {
        return true;
      }
    }
    return false;
  }

  /// Validates a user's registration or profile-completion display name.
  /// - Trims leading and trailing whitespace.
  /// - Rejects null, empty, or whitespace-only names.
  /// - Rejects names exceeding 50 UTF-16 code units WITHOUT silent truncation.
  /// - Rejects malformed lone UTF-16 surrogates.
  static String? validateDisplayNameError(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Please enter your display name';
    }
    if (hasLoneSurrogate(trimmed)) {
      return 'Display name contains invalid characters';
    }
    if (trimmed.length > maxDisplayNameLength) {
      return 'Display name must not exceed $maxDisplayNameLength characters';
    }
    return null;
  }

  static String validateAndNormalizeDisplayName(String? raw) {
    final error = validateDisplayNameError(raw);
    if (error != null) {
      throw RegistrationValidationException(error);
    }
    return raw!.trim();
  }

  /// Validates an email address against VOX LIVE limits without silent truncation.
  static String? validateEmailError(String? raw, {bool requireFormat = true}) {
    final cleanEmail = (raw ?? '').trim();
    if (cleanEmail.isEmpty) {
      return 'Please enter your email';
    }
    if (cleanEmail.length > maxEmailLength) {
      return 'Email address must not exceed $maxEmailLength characters';
    }
    if (requireFormat && (!cleanEmail.contains('@') || !cleanEmail.contains('.'))) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  static String validateAndNormalizeEmail(String? raw) {
    final cleanEmail = (raw ?? '').trim();
    if (cleanEmail.isEmpty) {
      throw const RegistrationValidationException('Please enter a valid email address.');
    }
    if (cleanEmail.length > maxEmailLength) {
      throw const RegistrationValidationException(
        'Email address must not exceed $maxEmailLength characters.',
      );
    }
    return cleanEmail;
  }

  static String? validateAgeTextError(String? raw) {
    final clean = (raw ?? '').trim();
    if (clean.isEmpty) {
      return 'Please enter your age';
    }
    final parsed = int.tryParse(clean);
    if (parsed == null || parsed < minAge || parsed > maxAge) {
      return 'Please enter a valid age between $minAge and $maxAge';
    }
    return null;
  }

  static int validateRegistrationAge(int? age) {
    final resolvedAge = age ?? defaultRegistrationAge;
    if (resolvedAge < minAge || resolvedAge > maxAge) {
      throw const RegistrationValidationException(
        'Please enter a valid age between $minAge and $maxAge.',
      );
    }
    return resolvedAge;
  }

  /// Surrogate-pair-safe clamping bounded by UTF-16 code units ([maxLen]).
  /// Iterates Unicode scalar values (`runes`) so multi-unit emojis are never split,
  /// while guaranteeing compatibility with Firestore Rules `String.size()`.
  /// Never used to silently truncate registration display names or emails.
  static String clampTextUnicodeSafe(String value, int maxLen) {
    final trimmed = value.trim();
    if (maxLen <= 0 || trimmed.isEmpty) return '';
    if (trimmed.length <= maxLen && !hasLoneSurrogate(trimmed)) return trimmed;
    final buffer = StringBuffer();
    var unitCount = 0;
    for (final rune in trimmed.runes) {
      // Skip replacement chars only if not originally present; runes replaces lone surrogates with U+FFFD
      final chunk = String.fromCharCode(rune);
      if (unitCount + chunk.length > maxLen) {
        break;
      }
      buffer.write(chunk);
      unitCount += chunk.length;
    }
    return buffer.toString();
  }

  static String normalizeAndClampCountryName(String value) {
    final normalized = value.trim().replaceAll(RegExp(r'\s+'), ' ');
    return clampTextUnicodeSafe(normalized, maxCountryNameLength);
  }

  static String normalizeAndClampCountryFlag(String value) {
    final normalized = value.trim();
    if (normalized.isEmpty) return '';
    if (normalized.length <= maxCountryFlagLength && !hasLoneSurrogate(normalized)) {
      return normalized;
    }
    return clampTextUnicodeSafe(normalized, maxCountryFlagLength);
  }
}
