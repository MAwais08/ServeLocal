import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Settings → Currency. Real, persisted preference (display only — prices
/// shown elsewhere in the app stay in USD, matching the rest of the app's
/// mock-backend scope).
class CurrencyScreen extends StatelessWidget {
  const CurrencyScreen({super.key});

  static const _currencies = [
    ('USD (\$)', 'US Dollar'),
    ('EUR (€)', 'Euro'),
    ('GBP (£)', 'British Pound'),
    ('PKR (₨)', 'Pakistani Rupee'),
    ('INR (₹)', 'Indian Rupee'),
    ('CAD (C\$)', 'Canadian Dollar'),
  ];

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<PreferencesController>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Currency', subtitle: 'Choose your display currency'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: SL.cardShadow,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (var i = 0; i < _currencies.length; i++)
                          SLSelectableRow(
                            label: _currencies[i].$1,
                            subtitle: _currencies[i].$2,
                            selected: prefs.currency == _currencies[i].$1,
                            divider: i != _currencies.length - 1,
                            onTap: () {
                              prefs.setCurrency(_currencies[i].$1);
                              slSnack(context, 'Currency set to ${_currencies[i].$1}');
                              Navigator.maybePop(context);
                            },
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
