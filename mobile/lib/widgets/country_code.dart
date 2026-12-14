import 'package:flutter/material.dart';

import '../theme.dart';

/// The two dial codes this build supports — +1 is the real market (US,
/// E.164), +92 is enabled for testing per product decision. Add here, not
/// ad hoc in a screen, if a third country is ever needed.
class CountryCode {
  const CountryCode({
    required this.dialCode,
    required this.iso,
    required this.label,
    required this.digitLength,
  });

  final String dialCode;
  final String iso;
  final String label;
  final int digitLength;

  /// Flag emoji built from the ISO code's regional-indicator letters.
  String get flag => String.fromCharCodes(iso.codeUnits.map((c) => 0x1F1E6 + c - 0x41));

  static const us = CountryCode(dialCode: '+1', iso: 'US', label: 'United States', digitLength: 10);
  static const pk = CountryCode(dialCode: '+92', iso: 'PK', label: 'Pakistan', digitLength: 10);
  static const all = [us, pk];
}

/// Tappable "🇺🇸 +1 ▾" selector for the left of a phone field (SLTextField.prefix);
/// the caller opens [pickCountryCode] from [onTap].
class CountryCodeChip extends StatelessWidget {
  const CountryCodeChip({super.key, required this.country, required this.onTap});
  final CountryCode country;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Country code ${country.dialCode}',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: 8),
              Text(country.flag, style: const TextStyle(fontSize: 18)),
              const SizedBox(width: 6),
              Text(country.dialCode, style: SL.manrope(14, weight: FontWeight.w800, color: SL.ink)),
              const Icon(Icons.expand_more_rounded, size: 18, color: SL.hint),
              const SizedBox(width: 6),
              Container(width: 1, height: 22, color: SL.border),
              const SizedBox(width: 10),
            ],
          ),
        ),
      ),
    );
  }
}

Future<CountryCode?> pickCountryCode(BuildContext context, CountryCode current) {
  return showModalBottomSheet<CountryCode>(
    context: context,
    backgroundColor: Colors.transparent,
    // A Material (not a decorated Container) so each ListTile's ink splash
    // paints on the white surface instead of being hidden behind it.
    builder: (ctx) => Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(color: SL.border, borderRadius: BorderRadius.circular(99)),
            ),
            for (final c in CountryCode.all)
              ListTile(
                title: Text('${c.label} (${c.dialCode})', style: SL.manrope(14.5, weight: FontWeight.w600)),
                trailing: c.iso == current.iso ? const Icon(Icons.check_rounded, color: SL.teal) : null,
                onTap: () => Navigator.pop(ctx, c),
              ),
            const SizedBox(height: 6),
          ],
        ),
      ),
    ),
  );
}
