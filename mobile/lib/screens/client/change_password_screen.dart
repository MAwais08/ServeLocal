import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// Settings → Change password. A real, validated form (mock backend — there's
/// no server to actually rotate a credential against, matching the rest of
/// this app's frontend-only scope).
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    setState(() => _busy = false);
    slSnack(context, 'Password updated');
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Change password', subtitle: 'Keep your account secure'),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                  children: [
                    const SLFieldLabel('Current password'),
                    SLTextField(
                      controller: _current,
                      hint: 'Your current password',
                      obscure: true,
                      validator: Validators.password,
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('New password'),
                    SLTextField(
                      controller: _next,
                      hint: 'At least 6 characters',
                      obscure: true,
                      validator: Validators.password,
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('Confirm new password'),
                    SLTextField(
                      controller: _confirm,
                      hint: 'Re-enter your new password',
                      obscure: true,
                      validator: (v) => v != _next.text ? "Passwords don't match" : null,
                    ),
                    const SizedBox(height: 16),
                    const SLBanner(
                      "You'll stay signed in on this device after changing your password.",
                      icon: Icons.shield_outlined,
                    ),
                    const SizedBox(height: 18),
                    SLPrimaryButton('Update Password', loading: _busy, onTap: _save),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
