import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/features/auth/auth_repository.dart';

class VerifyPhoneScreen extends ConsumerStatefulWidget {
  const VerifyPhoneScreen({super.key});

  @override
  ConsumerState<VerifyPhoneScreen> createState() => _VerifyPhoneScreenState();
}

class _VerifyPhoneScreenState extends ConsumerState<VerifyPhoneScreen> {
  final _codeController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  bool _isSubmitting = false;
  String? _errorMessage;
  int _secondsRemaining = 42;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _codeController.dispose();
    _focusNode.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsRemaining = 42);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        _timer?.cancel();
      }
    });
  }

  String get _phone => (GoRouterState.of(context).extra as String?) ?? '+14155550123';

  Future<void> _submit() async {
    if (_codeController.text.length < 4) {
      setState(() => _errorMessage = 'Invalid or expired code');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final success = await ref.read(authRepositoryProvider).verifyOtp(
            phone: _phone,
            code: _codeController.text.trim(),
          );
      if (success) {
        if (mounted) context.go('/location');
      } else {
        setState(() => _errorMessage = 'Invalid or expired code');
      }
    } catch (e) {
      setState(() => _errorMessage = 'Invalid or expired code');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _resend() async {
    try {
      await ref.read(authRepositoryProvider).sendOtp(_phone);
      _startTimer();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Code resent successfully!')),
        );
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final code = _codeController.text;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.lightTextPrimary),
          onPressed: () => context.go('/create-account'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 10.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              Center(
                child: Column(
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(
                        color: AppColors.teal.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: AppColors.teal.withOpacity(0.2), width: 2),
                      ),
                      child: const Icon(Icons.phone_android_rounded, color: AppColors.teal, size: 34),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Verify your number',
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontWeight: FontWeight.w800,
                        fontSize: 24,
                        letterSpacing: -0.5,
                        color: AppColors.lightTextPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'We sent a code to\n$_phone',
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.lightTextSecondary,
                        height: 1.45,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              // Custom Input Boxes Grid (6 boxes)
              GestureDetector(
                onTap: () => _focusNode.requestFocus(),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Invisible real input field
                    Opacity(
                      opacity: 0,
                      child: SizedBox(
                        height: 56,
                        child: TextField(
                          key: const Key('verify_phone_code_field'),
                          controller: _codeController,
                          focusNode: _focusNode,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ),
                    // Visual boxes layout
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: List.generate(6, (index) {
                        String char = '';
                        if (code.length > index) {
                          char = code[index];
                        }
                        final isFocused = code.length == index && _focusNode.hasFocus;

                        return Container(
                          width: 48,
                          height: 54,
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isFocused ? AppColors.teal : const Color(0xFFE6EAF0),
                              width: isFocused ? 2.0 : 1.2,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            char,
                            style: const TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppColors.lightTextPrimary,
                            ),
                          ),
                        );
                      }),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // Resend code timer or button
              Center(
                child: GestureDetector(
                  key: const Key('verify_phone_resend_button'),
                  onTap: _resend,
                  child: Text(
                    _secondsRemaining > 0
                        ? 'Resend code in 0:${_secondsRemaining.toString().padLeft(2, '0')}'
                        : 'Resend code',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: _secondsRemaining > 0 ? AppColors.lightTextTertiary : AppColors.teal,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(_errorMessage!, style: const TextStyle(color: AppColors.error, fontSize: 13.5), textAlign: TextAlign.center),
              ],
              const SizedBox(height: 26),
              FilledButton(
                key: const Key('verify_phone_verify_button'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(56),
                  backgroundColor: AppColors.teal,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 2,
                  shadowColor: AppColors.teal.withOpacity(0.4),
                ),
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Verify', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 16)),
              ),
              const SizedBox(height: 18),
              GestureDetector(
                key: const Key('verify_phone_skip_button'),
                onTap: () => context.go('/location'),
                child: const Text(
                  'Skip for now',
                  style: TextStyle(color: AppColors.lightTextSecondary, fontWeight: FontWeight.bold, fontSize: 13.5),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () => context.go('/create-account'),
                child: const Text(
                  'Change number',
                  style: TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700, fontSize: 13.5),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
