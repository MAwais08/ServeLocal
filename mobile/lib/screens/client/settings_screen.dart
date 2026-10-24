import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// Settings & Notifications — notification toggles, preferences, account and
/// privacy. Shared by the client Account tab and the worker Profile tab.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _push = true;
  bool _email = true;
  bool _sms = false;
  bool _reminders = true;
  bool _promos = false;

  @override
  Widget build(BuildContext context) {
    final prefs = context.watch<PreferencesController>();
    final appearanceLabel = switch (prefs.themeMode) {
      ThemeMode.system => 'System',
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
    };
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Settings', subtitle: 'Manage your preferences'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 30),
                children: [
                  const SLSectionLabel('Notifications'),
                  const SizedBox(height: 10),
                  _group([
                    _ToggleRow('Push notifications', 'Booking updates & new messages', _push,
                        (v) => setState(() => _push = v)),
                    _ToggleRow('Email updates', null, _email, (v) => setState(() => _email = v)),
                    _ToggleRow('SMS alerts', null, _sms, (v) => setState(() => _sms = v)),
                    _ToggleRow('Booking reminders', 'The morning of each appointment', _reminders,
                        (v) => setState(() => _reminders = v)),
                    _ToggleRow('Promotions & offers', null, _promos, (v) => setState(() => _promos = v),
                        divider: false),
                  ]),
                  const SizedBox(height: 20),
                  const SLSectionLabel('Preferences'),
                  const SizedBox(height: 10),
                  _group([
                    _LinkRow(Icons.language_rounded, 'Language',
                        value: prefs.language,
                        onTap: (ctx) => Navigator.pushNamed(ctx, Routes.language)),
                    _LinkRow(Icons.attach_money_rounded, 'Currency',
                        value: prefs.currency,
                        onTap: (ctx) => Navigator.pushNamed(ctx, Routes.currency)),
                    _LinkRow(Icons.dark_mode_outlined, 'Appearance',
                        value: appearanceLabel,
                        onTap: (ctx) => Navigator.pushNamed(ctx, Routes.appearance),
                        divider: false),
                  ]),
                  const SizedBox(height: 20),
                  const SLSectionLabel('Account & privacy'),
                  const SizedBox(height: 10),
                  _group([
                    _LinkRow(Icons.lock_outline_rounded, 'Change password',
                        onTap: (ctx) => Navigator.pushNamed(ctx, Routes.changePassword)),
                    _LinkRow(Icons.shield_outlined, 'Privacy & data',
                        onTap: (ctx) => Navigator.pushNamed(ctx, Routes.privacyPolicy)),
                    _LinkRow(Icons.help_outline_rounded, 'Help center',
                        onTap: (ctx) => Navigator.pushNamed(ctx, Routes.support)),
                    _LinkRow(Icons.description_outlined, 'Terms & policies',
                        onTap: (ctx) => Navigator.pushNamed(ctx, Routes.termsPolicies),
                        divider: false),
                  ]),
                  const SizedBox(height: 22),
                  Center(
                    child: GestureDetector(
                      onTap: () {
                        context.read<BookingController>().clear();
                        context.read<SessionState>().signOut();
                        Navigator.pushNamedAndRemoveUntil(context, Routes.splash, (route) => false);
                      },
                      child: Text('Log out',
                          style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.red)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: GestureDetector(
                      onTap: _confirmDelete,
                      child: Text('Delete account',
                          style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.hint)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: Text('ServLocal · v1.0.0',
                        style: SL.manrope(11, weight: FontWeight.w600, color: SL.faint)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final session = context.read<SessionState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SL.rCardLg)),
        title: Text('Delete account?', style: SL.sora(16)),
        content: Text(
          'This permanently removes your ServLocal account and booking history. This can’t be undone.',
          style: SL.manrope(13, color: SL.body, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Delete', style: SL.manrope(13, weight: FontWeight.w800, color: SL.red)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await AuthService().deleteAccount();
    } on ApiException catch (e) {
      // The account still exists — say so rather than signing out as if it were gone.
      if (mounted) slSnack(context, 'Could not delete your account: ${e.message}', icon: Icons.error_outline);
      return;
    }
    if (!mounted) return;
    context.read<BookingController>().clear();
    session.signOut();
    Navigator.pushNamedAndRemoveUntil(context, Routes.splash, (route) => false);
  }

  Widget _group(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: SL.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow(this.label, this.sub, this.value, this.onChanged, {this.divider = true});
  final String label;
  final String? sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      decoration: BoxDecoration(
        border: divider ? const Border(bottom: BorderSide(color: SL.divider)) : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: SL.manrope(13.5, weight: FontWeight.w700)),
                if (sub != null) ...[
                  const SizedBox(height: 2),
                  Text(sub!, style: SL.manrope(11.5, color: SL.hint)),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          SLSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow(this.icon, this.label, {this.value, required this.onTap, this.divider = true});
  final IconData icon;
  final String label;
  final String? value;
  final void Function(BuildContext) onTap;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
        decoration: BoxDecoration(
          border: divider ? const Border(bottom: BorderSide(color: SL.divider)) : null,
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: SL.teal.withValues(alpha: .09),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 17, color: SL.teal),
            ),
            const SizedBox(width: 13),
            Expanded(child: Text(label, style: SL.manrope(13.5, weight: FontWeight.w700))),
            if (value != null)
              Text(value!, style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.hint)),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right_rounded, size: 17, color: SL.faint),
          ],
        ),
      ),
    );
  }
}
