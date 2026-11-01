import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../theme.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// J — Forgot Password.
/// Professional 3-Step Wizard Flow:
/// Step 1: Enter Email -> Request 6-digit verification code.
/// Step 2: Input & Validate 6-digit OTP code.
/// Step 3: Set & Confirm New Password.
/// Step 4: Password Reset Success.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _step1FormKey = GlobalKey<FormState>();
  final _step3FormKey = GlobalKey<FormState>();

  final _email = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();

  int _step = 1; // 1: Email, 2: OTP Code, 3: New Password, 4: Success
  String _code = '';
  bool _busy = false;
  // Firebase emails a reset link (no 6-digit code), so the code and new-password steps do not apply.
  bool _linkSent = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void dispose() {
    _email.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  // Step 1: Send Verification Code to Email
  Future<void> _sendCode() async {
    if (!_step1FormKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final res = await AuthService().sendPasswordReset(_email.text.trim());
      if (!mounted) return;
      if (res?['firebase'] == true) {
        setState(() {
          _busy = false;
          _linkSent = true;
          _step = 4;
        });
        return;
      }
      setState(() {
        _busy = false;
        _step = 2;
      });
      if (res?['devCode'] != null) {
        slSnack(context, 'Dev Mode: Code is ${res!['devCode']}', icon: Icons.info_outline);
      } else {
        slSnack(context, 'Verification code sent to your email!');
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      slSnack(context, e.message, icon: Icons.error_outline);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      slSnack(context, e.toString(), icon: Icons.error_outline);
    }
  }

  // Step 2: Validate Verification Code
  void _verifyCode() {
    FocusScope.of(context).unfocus();
    if (_code.trim().length != 6) {
      slSnack(context, 'Please enter the full 6-digit verification code', icon: Icons.info_outline);
      return;
    }
    setState(() => _step = 3);
  }

  // Step 3: Reset Password with Confirm Matching
  Future<void> _confirmReset() async {
    if (!(_step3FormKey.currentState?.validate() ?? false)) return;
    if (_newPassword.text != _confirmPassword.text) {
      slSnack(context, 'Passwords do not match', icon: Icons.warning_amber_rounded);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await AuthService().confirmPasswordReset(_email.text.trim(), _code.trim(), _newPassword.text);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _step = 4;
      });
      slSnack(context, 'Password updated successfully!');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      slSnack(context, e.message, icon: Icons.error_outline);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      slSnack(context, e.toString(), icon: Icons.error_outline);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.bg,
        body: Column(
          children: [
            SLHeader(
              title: _step == 4 ? (_linkSent ? 'Check your email' : 'Success!') : 'Reset password',
              subtitle: _step == 4
                  ? (_linkSent ? 'We sent you a reset link' : 'Your account access has been restored')
                  : 'Recover access to your ServLocal account',
              radius: 28,
              bottom: _step < 4
                  ? Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: .18),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        'Step $_step of 3',
                        style: SL.manrope(11.5, weight: FontWeight.w800, color: Colors.white),
                      ),
                    )
                  : null,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 26),
                children: [
                  if (_step == 1) _buildStep1RequestCode(),
                  if (_step == 2) _buildStep2VerifyCode(),
                  if (_step == 3) _buildStep3NewPassword(),
                  if (_step == 4) _buildStep4Success(),

                  const SizedBox(height: 22),
                  if (_step < 4)
                    Center(
                      child: GestureDetector(
                        onTap: () {
                          if (_step > 1) {
                            setState(() => _step--);
                          } else {
                            Navigator.maybePop(context);
                          }
                        },
                        child: Text(
                          _step == 1 ? '← Back to Sign In' : '← Previous Step',
                          style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.teal),
                        ),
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

  // STEP 1: Email Request
  Widget _buildStep1RequestCode() {
    return Form(
      key: _step1FormKey,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C082C34),
              blurRadius: 16,
              offset: Offset(0, 4),
              spreadRadius: -2,
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              width: 82,
              height: 82,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    SL.teal.withValues(alpha: .2),
                    SL.tealMint.withValues(alpha: .4),
                  ],
                ),
              ),
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x220097A7),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: const Icon(Icons.lock_reset_rounded, size: 34, color: SL.teal),
              ),
            ),
            const SizedBox(height: 16),
            Text('Forgot your password?', style: SL.sora(20, spacing: -.4)),
            const SizedBox(height: 6),
            Text(
              "Enter your email address and we'll send you a\nlink to reset your password.",
              textAlign: TextAlign.center,
              style: SL.manrope(13.5, color: SL.muted, height: 1.5),
            ),
            const SizedBox(height: 22),
            const Align(
              alignment: Alignment.centerLeft,
              child: SLFieldLabel('Email address'),
            ),
            SLTextField(
              controller: _email,
              icon: Icons.mail_outline_rounded,
              hint: 'you@example.com',
              keyboardType: TextInputType.emailAddress,
              validator: Validators.email,
              onSubmitted: (_) => _sendCode(),
            ),
            const SizedBox(height: 20),
            SLPrimaryButton('Send Reset Link →', loading: _busy, onTap: _sendCode),
          ],
        ),
      ),
    );
  }

  // STEP 2: Code Verification
  Widget _buildStep2VerifyCode() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C082C34),
            blurRadius: 16,
            offset: Offset(0, 4),
            spreadRadius: -2,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0x1022C55E),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0x2522C55E)),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: Color(0x1F22C55E),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.mark_email_read_rounded, size: 20, color: SL.green),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Check your Gmail inbox!', style: SL.sora(14, color: SL.greenDark, weight: FontWeight.w700)),
                      Text('Code sent to ${_email.text.trim()}',
                          style: SL.manrope(12, color: SL.body)),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => setState(() => _step = 1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: SL.divider),
                    ),
                    child: Text('Edit', style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.teal)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Enter Verification Code', style: SL.sora(18, spacing: -.3)),
          const SizedBox(height: 4),
          Text(
            'Please enter the 6-digit code sent to your Gmail.',
            style: SL.manrope(13, color: SL.muted),
          ),
          const SizedBox(height: 20),
          const SLFieldLabel('6-Digit Verification Code'),
          Center(
            child: SLOtpField(
              onChanged: (v) => setState(() => _code = v),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: TextButton.icon(
              onPressed: _busy ? null : _sendCode,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text(
                _busy ? 'Resending...' : "Didn't receive code? Resend Code",
                style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.teal),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SLPrimaryButton('Verify Code →', onTap: _verifyCode),
        ],
      ),
    );
  }

  // STEP 3: Create New Password & Confirm
  Widget _buildStep3NewPassword() {
    return Form(
      key: _step3FormKey,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0C082C34),
              blurRadius: 16,
              offset: Offset(0, 4),
              spreadRadius: -2,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: SL.teal.withValues(alpha: .1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.key_rounded, size: 22, color: SL.teal),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Set New Password', style: SL.sora(18, spacing: -.3)),
                      Text('Create a strong password for your account', style: SL.manrope(12.5, color: SL.muted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            const SLFieldLabel('New password'),
            SLTextField(
              controller: _newPassword,
              icon: Icons.lock_outline_rounded,
              hint: 'At least 8 characters',
              obscure: _obscurePassword,
              validator: Validators.password,
              suffix: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  size: 20,
                  color: SL.hint,
                ),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
            const SizedBox(height: 16),
            const SLFieldLabel('Confirm new password'),
            SLTextField(
              controller: _confirmPassword,
              icon: Icons.lock_outline_rounded,
              hint: 'Re-enter your new password',
              obscure: _obscureConfirmPassword,
              validator: (v) {
                if (v == null || v.isEmpty) return 'Please confirm your password';
                if (v != _newPassword.text) return 'Passwords do not match';
                return null;
              },
              suffix: IconButton(
                icon: Icon(
                  _obscureConfirmPassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  size: 20,
                  color: SL.hint,
                ),
                onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
              ),
            ),
            const SizedBox(height: 18),
            // Requirement Checklist
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: SL.bgSubtle,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _RequirementItem(
                    label: 'At least 8 characters long',
                    isMet: _newPassword.text.length >= 8,
                  ),
                  const SizedBox(height: 6),
                  _RequirementItem(
                    label: 'Passwords match',
                    isMet: _newPassword.text.isNotEmpty && _newPassword.text == _confirmPassword.text,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SLPrimaryButton('Reset Password & Sign In →', loading: _busy, onTap: _confirmReset),
          ],
        ),
      ),
    );
  }

  // STEP 4: Success Screen
  Widget _buildStep4Success() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0C082C34),
            blurRadius: 16,
            offset: Offset(0, 4),
            spreadRadius: -2,
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
              color: Color(0x1F22C55E),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_circle_rounded, size: 50, color: SL.green),
          ),
          const SizedBox(height: 18),
          Text(_linkSent ? 'Reset link sent' : 'Password Reset Successful!',
              textAlign: TextAlign.center, style: SL.sora(20, spacing: -.4)),
          const SizedBox(height: 8),
          Text(
            _linkSent
                ? 'Open the email we sent to ${_email.text.trim()} and tap the link to choose a new password. Then sign in. Check spam if you do not see it.'
                : 'Your password has been updated successfully. You can now sign in with your new credentials.',
            textAlign: TextAlign.center,
            style: SL.manrope(13.5, color: SL.muted, height: 1.5),
          ),
          const SizedBox(height: 24),
          SLPrimaryButton(
            _linkSent ? 'Back to Sign In' : 'Sign In Now →',
            onTap: () => Navigator.maybePop(context),
          ),
        ],
      ),
    );
  }
}

class _RequirementItem extends StatelessWidget {
  const _RequirementItem({required this.label, required this.isMet});

  final String label;
  final bool isMet;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          isMet ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
          size: 15,
          color: isMet ? SL.green : SL.hint,
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: SL.manrope(12, weight: isMet ? FontWeight.w700 : FontWeight.w500, color: isMet ? SL.label : SL.hint),
        ),
      ],
    );
  }
}

