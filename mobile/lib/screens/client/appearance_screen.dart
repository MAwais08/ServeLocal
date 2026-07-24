import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Settings → Appearance. Real ThemeMode toggle (System/Light/Dark) wired to
/// MaterialApp. Screens paint from the fixed SL design tokens rather than
/// Theme.of(context), so switching to Dark changes Flutter's own chrome
/// (dialogs, ripples, scrollbars) without re-skinning every screen.
class AppearanceScreen extends StatelessWidget {
  const AppearanceScreen({super.key});

  static const _options = [
    (ThemeMode.system, 'System', 'Match your device setting', Icons.brightness_auto_rounded),
    (ThemeMode.light, 'Light', 'Bright background, dark text', Icons.light_mode_outlined),
    (ThemeMode.dark, 'Dark', 'Dark background, light text', Icons.dark_mode_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<PreferencesController>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Appearance', subtitle: 'Choose how ServLocal looks'),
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
                        for (var i = 0; i < _options.length; i++)
                          SLSelectableRow(
                            label: _options[i].$2,
                            subtitle: _options[i].$3,
                            leading: Container(
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: SL.teal.withValues(alpha: .09),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(_options[i].$4, size: 17, color: SL.teal),
                            ),
                            selected: prefs.themeMode == _options[i].$1,
                            divider: i != _options.length - 1,
                            onTap: () => prefs.setThemeMode(_options[i].$1),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const SLBanner(
                    'Individual screens use ServLocal\'s fixed colour palette, so most '
                    'surfaces stay the same — this affects system dialogs and controls.',
                    icon: Icons.info_outline,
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
