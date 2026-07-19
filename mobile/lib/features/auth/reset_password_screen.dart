import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_spacing.dart';
import 'package:mobile/core/theme/app_typography.dart';
import 'package:mobile/core/widgets/app_text_field.dart';
import 'package:mobile/core/widgets/primary_button.dart';
import 'package:mobile/features/auth/auth_repository.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _codeController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String get _email => (GoRouterState.of(context).extra as String?) ?? '';

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final success = await ref.read(authRepositoryProvider).confirmPasswordReset(
            email: _email,
            code: _codeController.text.trim(),
            newPassword: _newPasswordController.text,
          );

      if (success) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Password reset successfully!')),
          );
          context.go('/sign-in');
        }
      } else {
        setState(() {
          _errorMessage = 'Invalid or expired code';
          _isSubmitting = false;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'Invalid or expired code';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
          onPressed: () => context.go('/forgot-password'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xxl,
            vertical: AppSpacing.xs,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Column(
                    children: [
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: AppColors.teal.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: AppColors.teal.withValues(alpha: 0.2),
                            width: 2,
                          ),
                        ),
                        child: const Icon(
                          Icons.lock_open_rounded,
                          color: AppColors.teal,
                          size: 36,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg + AppSpacing.sm),
                      Text('Reset password', style: AppTypography.displayLarge),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        "Enter your email and we'll send a secure reset link",
                        style: AppTypography.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),

                // Green check / alert card
                if (_email.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.successSurface,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: AppColors.successBorder),
                    ),
                    child: Column(
                      children: [
                        const Text('📬', style: TextStyle(fontSize: 26)), // emoji size — no font token
                        const SizedBox(height: AppSpacing.sm),
                        Text(
                          'Check your inbox!',
                          style: AppTypography.bodyLarge.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'We sent a reset link to\n$_email',
                          style: AppTypography.labelSmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        GestureDetector(
                          onTap: () {},
                          child: Text(
                            "Didn't get it? Resend",
                            style: AppTypography.bodyMedium.copyWith(
                              color: AppColors.success,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxl),
                ],

                // Reset Code field
                AppTextField(
                  key: const Key('reset_password_code_field'),
                  label: 'Reset Code',
                  hint: 'e.g. 123456',
                  controller: _codeController,
                  keyboardType: TextInputType.number,
                  validator: (value) =>
                      (value == null || value.trim().length != 6)
                          ? 'Enter the 6-digit code'
                          : null,
                ),
                const SizedBox(height: 14),

                // New Password field
                AppTextField(
                  key: const Key('reset_password_new_password_field'),
                  label: 'New Password',
                  hint: 'Create new password',
                  controller: _newPasswordController,
                  obscureText: true,
                  validator: (value) =>
                      (value == null || value.length < 8)
                          ? 'Password must be at least 8 characters'
                          : null,
                ),
                const SizedBox(height: 14),

                // Confirm Password field
                AppTextField(
                  key: const Key('reset_password_confirm_password_field'),
                  label: 'Confirm Password',
                  hint: 'Re-enter new password',
                  controller: _confirmPasswordController,
                  obscureText: true,
                  validator: (value) =>
                      (value != _newPasswordController.text)
                          ? 'Passwords do not match'
                          : null,
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    _errorMessage!,
                    style: AppTypography.bodyMedium.copyWith(color: AppColors.error),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: AppSpacing.xxl),
                PrimaryButton(
                  key: const Key('reset_password_submit_button'),
                  label: 'Reset Password',
                  isLoading: _isSubmitting,
                  onPressed: _isSubmitting ? null : _submit,
                ),
                const SizedBox(height: AppSpacing.xxl),
                GestureDetector(
                  onTap: () => context.go('/sign-in'),
                  child: Text(
                    '← Back to Sign In',
                    style: AppTypography.bodyMedium.copyWith(
                      color: AppColors.teal,
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
