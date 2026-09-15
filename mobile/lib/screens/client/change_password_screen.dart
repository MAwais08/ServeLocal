import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../theme.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// Settings → Change password. A validated form wired to
/// `POST /api/users/me/password`: the server re-checks the current password
/// (a 401 surfaces inline on that field) before rotating the credential.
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
  String? _currentPwError;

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
    setState(() {
      _busy = true;
      _currentPwError = null;
    });
    try {
      await AuthService().changePassword(
        currentPassword: _current.text,
        newPassword: _next.text,
      );
      if (!mounted) return;
      setState(() => _busy = false);
      slSnack(context, 'Password updated');
      Navigator.maybePop(context);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (e.statusCode == 401) _currentPwError = 'Current password is incorrect';
      });
      if (e.statusCode != 401) {
        slSnack(context, e.message, icon: Icons.error_outline);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      slSnack(context, 'Could not update password. Please try again.',
          icon: Icons.error_outline);
    }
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
                      hasError: _currentPwError != null,
                      onChanged: (_) {
                        if (_currentPwError != null) {
                          setState(() => _currentPwError = null);
                        }
                      },
                    ),
                    if (_currentPwError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 7, left: 4),
                        child: Text(
                          _currentPwError!,
                          style: SL.manrope(11.5,
                              weight: FontWeight.w600, color: SL.red),
                        ),
                      ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('New password'),
                    SLTextField(
                      controller: _next,
                      hint: 'At least 8 characters',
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
