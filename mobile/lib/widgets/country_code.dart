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

  static const us = CountryCode(dialCode: '+1', iso: 'US', label: 'United States', digitLength: 10);
  static const pk = CountryCode(dialCode: '+92', iso: 'PK', label: 'Pakistan', digitLength: 10);
  static const all = [us, pk];
}

/// Small tappable "US +1 ▾" chip — opens [pickCountryCode].
class CountryCodeChip extends StatelessWidget {
  const CountryCodeChip({super.key, required this.country, required this.onTap});
  final CountryCode country;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('${country.iso} ${country.dialCode}',
              style: SL.manrope(12, weight: FontWeight.w800, color: SL.teal)),
          const SizedBox(width: 2),
          const Icon(Icons.expand_more_rounded, size: 16, color: SL.teal),
        ],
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
