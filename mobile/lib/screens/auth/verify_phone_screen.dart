import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// O — Verify Phone. Six editable OTP boxes, a live resend countdown, and a
/// Verify button gated on a complete 6-digit code.
class VerifyPhoneScreen extends StatefulWidget {
  const VerifyPhoneScreen({super.key});

  @override
  State<VerifyPhoneScreen> createState() => _VerifyPhoneScreenState();
}

class _VerifyPhoneScreenState extends State<VerifyPhoneScreen> {
  String _code = '';
  bool _busy = false;
  int _seconds = 42;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCountdown();
    _sendInitialOtp();
  }

  Future<void> _sendInitialOtp() async {
    final phone = context.read<SignupController>().draft.phone;
    try {
      await AuthService().sendOtp(phone);
    } catch (_) {
      // Best-effort — the user can still request a fresh code via "Resend code".
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _seconds = 42);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_seconds <= 1) {
        t.cancel();
        setState(() => _seconds = 0);
      } else {
        setState(() => _seconds--);
      }
    });
  }

  Future<void> _verify() async {
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final phone = context.read<SignupController>().draft.phone;
    try {
      final ok = await AuthService().verifyOtp(phone, _code);
      if (!mounted) return;
      setState(() => _busy = false);
      if (ok) {
        Navigator.pushNamed(context, Routes.preferences);
      } else {
        slSnack(context, 'That code doesn\'t look right', icon: Icons.error_outline);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      slSnack(context, e.message, icon: Icons.error_outline);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      slSnack(context, 'That code doesn\'t look right', icon: Icons.error_outline);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = context.read<SignupController>().draft.phone;
    final display = phone.isEmpty ? '(415) 555-0123' : phone;
    final complete = _code.length == 6;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Verify your number'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 28, 22, 26),
                children: [
                  Column(
                    children: [
                      Container(
                        width: 78,
                        height: 78,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: const [
                            BoxShadow(color: Color(0x2E082C34), blurRadius: 18, offset: Offset(0, 6), spreadRadius: -8),
                          ],
                        ),
                        child: const Icon(Icons.smartphone_rounded, size: 32, color: SL.teal),
                      ),
                      const SizedBox(height: 16),
                      Text('Enter the code', style: SL.sora(20, spacing: -.4)),
                      const SizedBox(height: 5),
                      Text.rich(
                        TextSpan(children: [
                          const TextSpan(text: 'We sent a 6-digit code to\n'),
                          TextSpan(
                              text: display,
                              style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.ink)),
                        ]),
                        textAlign: TextAlign.center,
                        style: SL.manrope(13.5, color: SL.muted, height: 1.5),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  SLOtpField(onChanged: (v) => setState(() => _code = v)),
                  const SizedBox(height: 20),
                  Center(
                    child: _seconds > 0
                        ? Text.rich(
                            TextSpan(children: [
                              const TextSpan(text: 'Resend code in '),
                              TextSpan(
                                  text: '0:${_seconds.toString().padLeft(2, '0')}',
                                  style: SL.manrope(13, weight: FontWeight.w800, color: SL.label)),
                            ]),
                            style: SL.manrope(13, color: SL.hint),
                          )
                        : GestureDetector(
                            onTap: () async {
                              _startCountdown();
                              final phone = context.read<SignupController>().draft.phone;
                              try {
                                await AuthService().sendOtp(phone);
                                if (!context.mounted) return;
                                slSnack(context, 'A new code is on its way');
                              } on ApiException catch (e) {
                                if (!context.mounted) return;
                                slSnack(context, e.message, icon: Icons.error_outline);
                              } catch (_) {
                                if (!context.mounted) return;
                                slSnack(context, 'A new code is on its way');
                              }
                            },
                            child: Text('Resend code',
                                style: SL.manrope(13, weight: FontWeight.w800, color: SL.teal)),
                          ),
                  ),
                  const SizedBox(height: 24),
                  SLPrimaryButton('Verify', loading: _busy, onTap: complete ? _verify : null),
                  const SizedBox(height: 16),
                  Center(
                    child: GestureDetector(
                      onTap: () => Navigator.maybePop(context),
                      child: Text('Change number',
                          style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.teal)),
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
