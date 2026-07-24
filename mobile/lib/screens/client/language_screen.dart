import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Settings → Language. A real, persisted preference — the app's copy stays
/// English (full localisation is a much larger project than one settings
/// row), but the choice is saved and reflected back on the Settings screen.
class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key});

  static const _languages = [
    'English',
    'Español',
    'Français',
    'العربية',
    'اردو',
    '中文',
    'हिन्दी',
  ];

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<PreferencesController>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Language', subtitle: 'Choose your preferred language'),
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
                        for (var i = 0; i < _languages.length; i++)
                          SLSelectableRow(
                            label: _languages[i],
                            selected: prefs.language == _languages[i],
                            divider: i != _languages.length - 1,
                            onTap: () {
                              prefs.setLanguage(_languages[i]);
                              slSnack(context, 'Language set to ${_languages[i]}');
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
