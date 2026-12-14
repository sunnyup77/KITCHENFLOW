import 'dart:convert';

abstract final class RegistrationValidation {
  static final _mobilePattern = RegExp(r'^[6-9][0-9]{9}$');

  static String? name(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return 'Enter your full name.';
    if (utf8.encode(trimmed).length > 100) {
      return 'Use at most 100 UTF-8 bytes for the name.';
    }
    return null;
  }

  static String? mobile(String value) =>
      value.length == 10 && _mobilePattern.hasMatch(value)
      ? null
      : 'Enter 10 digits starting with 6, 7, 8 or 9.';

  static String? password(String value) {
    if (value.contains('\u0000')) return 'The password cannot contain NUL.';
    final length = utf8.encode(value).length;
    return length >= 8 && length <= 72
        ? null
        : 'Use 8–72 UTF-8 bytes for the password.';
  }

  static String? confirmation(String value, String password) =>
      value.isNotEmpty && value == password
      ? null
      : 'The passwords must match.';

  static String? invitation(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return 'Enter your invitation code.';
    if (utf8.encode(trimmed).length > 100) {
      return 'Use at most 100 UTF-8 bytes for the invite code.';
    }
    return null;
  }
}
