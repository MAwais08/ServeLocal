/// Reusable form-field validators returning an error string or null.
abstract final class Validators {
  static String? required(String? v, [String field = 'This field']) =>
      (v == null || v.trim().isEmpty) ? '$field is required' : null;

  static String? name(String? v) {
    if (v == null || v.trim().isEmpty) return 'Name is required';
    return v.trim().length < 2 ? 'Enter your full name' : null;
  }

  static String? email(String? v) {
    if (v == null || v.trim().isEmpty) return 'Email is required';
    final re = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');
    return re.hasMatch(v.trim()) ? null : 'Enter a valid email address';
  }

  static String? password(String? v) {
    if (v == null || v.isEmpty) return 'Password is required';
    return v.length < 6 ? 'Use at least 6 characters' : null;
  }

  static String? phone(String? v) {
    if (v == null || v.trim().isEmpty) return 'Phone number is required';
    final digits = v.replaceAll(RegExp(r'\D'), '');
    return digits.length < 10 ? 'Enter a valid phone number' : null;
  }

  static String? amount(String? v, [String field = 'Amount']) {
    if (v == null || v.trim().isEmpty) return '$field is required';
    final n = double.tryParse(v.trim());
    if (n == null) return 'Enter a number';
    return n <= 0 ? 'Must be greater than 0' : null;
  }

  static String? cardNumber(String? v) {
    if (v == null || v.trim().isEmpty) return 'Card number is required';
    final digits = v.replaceAll(RegExp(r'\D'), '');
    return digits.length < 15 ? 'Enter a valid card number' : null;
  }

  static String? expiry(String? v) {
    if (v == null || v.trim().isEmpty) return 'Required';
    return RegExp(r'^\d{2}\s*/\s*\d{2}$').hasMatch(v.trim()) ? null : 'MM / YY';
  }

  static String? cvv(String? v) {
    if (v == null || v.trim().isEmpty) return 'Required';
    return RegExp(r'^\d{3,4}$').hasMatch(v.trim()) ? null : '3–4 digits';
  }

  static String? minLength(String? v, int n, [String field = 'This field']) {
    if (v == null || v.trim().isEmpty) return '$field is required';
    return v.trim().length < n ? 'Please add a little more detail' : null;
  }
}
