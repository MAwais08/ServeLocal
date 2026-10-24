import '../widgets/country_code.dart';

/// Reusable form-field validators returning an error string or null.
abstract final class Validators {
  static String? required(String? v, [String field = 'This field']) =>
      (v == null || v.trim().isEmpty) ? '$field is required' : null;

  static String? name(String? v) {
    if (v == null || v.trim().isEmpty) return 'Name is required';
    final trimmed = v.trim();
    if (trimmed.length < 2) return 'Enter your full name';
    if (RegExp(r'\d').hasMatch(trimmed)) return 'Name cannot contain numbers';
    return null;
  }

  static String? email(String? v) {
    if (v == null || v.trim().isEmpty) return 'Email is required';
    final re = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');
    return re.hasMatch(v.trim()) ? null : 'Enter a valid email address';
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'Password is required';
    return v.length < 8 ? 'Use at least 8 characters' : null;
  }

  static String? phone(String? v) {
    if (v == null || v.trim().isEmpty) return 'Phone number is required';
    final digits = v.replaceAll(RegExp(r'\D'), '');
    return digits.length < 10 ? 'Enter a valid phone number' : null;
  }

  /// Validates just the local-number part (no dial code) against the
  /// selected [CountryCode]'s expected digit count.
  static String? phoneForCountry(String? v, CountryCode country) {
    if (v == null || v.trim().isEmpty) return 'Phone number is required';
    final digits = v.replaceAll(RegExp(r'\D'), '');
    if (digits.length != country.digitLength) {
      return 'Enter a valid ${country.digitLength}-digit number';
    }
    return null;
  }

  static String? amount(String? v, [String field = 'Amount']) {
    if (v == null || v.trim().isEmpty) return '$field is required';
    final n = double.tryParse(v.trim());
    if (n == null) return 'Enter a number';
    return n <= 0 ? 'Must be greater than 0' : null;
  }

  static String? minLength(String? v, int n, [String field = 'This field']) {
    if (v == null || v.trim().isEmpty) return '$field is required';
    return v.trim().length < n ? 'Please add a little more detail' : null;
  }
}
