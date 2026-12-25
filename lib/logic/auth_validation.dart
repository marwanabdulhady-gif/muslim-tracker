/// Client-side auth form validation and friendly error mapping.
///
/// Pure logic, no Flutter imports, so it is unit-testable and shared by the
/// sign-in and sign-up screens. Validators return l10n keys (or null when
/// valid); the screens translate them, keeping ar/en parity in one place.
///
/// Why: the forms used to check only "not empty", so a typo'd email went to
/// the server and came back as a raw English Supabase message in a SnackBar
/// that vanished before an Arabic reader could finish it. Catching the shape
/// locally and mapping known server errors to calm, translated text keeps
/// the person oriented instead of blaming them in a language they may not
/// read.
library;

/// Deliberately permissive shape check: one `@`, something either side, and
/// a dot in the domain. The server stays the authority on deliverability;
/// this only catches the common typos (missing @, trailing space is trimmed
/// by callers, `name@domain` with no TLD) before a round trip.
bool isValidEmail(String value) {
  final v = value.trim();
  if (v.isEmpty || v.contains(' ')) return false;
  final at = v.indexOf('@');
  if (at <= 0 || at != v.lastIndexOf('@')) return false;
  final domain = v.substring(at + 1);
  final dot = domain.lastIndexOf('.');
  return dot > 0 && dot < domain.length - 1;
}

/// l10n key for the email field error, or null when acceptable.
String? emailErrorKey(String? value) {
  if (value == null || value.trim().isEmpty) return 'enterEmail';
  if (!isValidEmail(value)) return 'invalidEmail';
  return null;
}

/// l10n key for a new-password field error, or null when acceptable.
/// Sign-in does not use this: an existing password is whatever it is, and
/// rejecting it locally for length would lock out older accounts.
String? newPasswordErrorKey(String? value) {
  if (value == null || value.isEmpty) return 'enterPassword';
  if (value.length < 6) return 'passwordShort';
  return null;
}

/// Maps a raw auth-server error message to an l10n key with calm, translated
/// wording. Unknown errors fall back to the generic key rather than leaking
/// raw server English to the user.
String authErrorKey(String message) {
  final m = message.toLowerCase();
  if (m.contains('invalid login credentials') ||
      m.contains('invalid email or password')) {
    return 'authInvalidCredentials';
  }
  if (m.contains('already registered') || m.contains('already exists')) {
    return 'authAlreadyRegistered';
  }
  if (m.contains('email not confirmed') || m.contains('not confirmed')) {
    return 'authEmailNotConfirmed';
  }
  if (m.contains('password') &&
      (m.contains('weak') ||
          m.contains('at least') ||
          m.contains('too short'))) {
    return 'authWeakPassword';
  }
  if (m.contains('rate limit') ||
      m.contains('too many') ||
      m.contains('security purposes')) {
    return 'authRateLimited';
  }
  if (m.contains('socket') ||
      m.contains('network') ||
      m.contains('failed host lookup') ||
      m.contains('connection')) {
    return 'authNetwork';
  }
  if (m.contains('invalid') && m.contains('email')) return 'invalidEmail';
  return 'unexpectedError';
}
