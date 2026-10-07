import 'package:flutter/services.dart';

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

  static String? cardName(String? v) {
    if (v == null || v.trim().isEmpty) return 'Cardholder name is required';
    final trimmed = v.trim();
    if (trimmed.length < 2) return 'Enter full name on card';
    if (RegExp(r'\d').hasMatch(trimmed)) return 'Cardholder name cannot contain numbers';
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

  static String? cardNumber(String? v) {
    if (v == null || v.trim().isEmpty) return 'Card number is required';
    final digits = v.replaceAll(RegExp(r'\D'), '');
    return digits.length < 15 ? 'Enter a valid card number' : null;
  }

  static String? expiry(String? v) {
    if (v == null || v.trim().isEmpty) return 'Required';
    final cleaned = v.replaceAll(RegExp(r'\s'), '');
    if (!RegExp(r'^\d{2}/\d{2}$').hasMatch(cleaned)) return 'MM / YY';
    final month = int.tryParse(cleaned.substring(0, 2));
    if (month == null || month < 1 || month > 12) return 'Invalid month';
    final year = int.tryParse(cleaned.substring(3, 5));
    if (year == null) return 'Invalid year';
    final currentYearShort = DateTime.now().year % 100;
    if (year < currentYearShort) return 'Card expired';
    return null;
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

/// Auto-formats expiry date input as `MM / YY` (inserts `/` automatically after 2 digits).
class ExpiryDateInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var text = newValue.text.replaceAll(RegExp(r'\D'), '');

    if (text.length > 4) {
      text = text.substring(0, 4);
    }

    final buffer = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      if (i == 2) {
        buffer.write(' / ');
      }
      buffer.write(text[i]);
    }

    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Auto-formats credit card number as `1234 5678 9012 3456` (inserts space automatically after every 4 digits).
class CardNumberInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var text = newValue.text.replaceAll(RegExp(r'\D'), '');

    if (text.length > 16) {
      text = text.substring(0, 16);
    }

    final buffer = StringBuffer();
    for (int i = 0; i < text.length; i++) {
      if (i > 0 && i % 4 == 0) {
        buffer.write(' ');
      }
      buffer.write(text[i]);
    }

    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}
