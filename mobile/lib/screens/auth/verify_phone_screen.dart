import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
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
  bool _sending = true;
  int _seconds = 0;
  Timer? _timer;
  String? _verificationId;
  int? _resendToken;
  final _otpKey = GlobalKey<SLOtpFieldState>();

  @override
  void initState() {
    super.initState();
    _sendOtpViaFirebase();
  }

  Future<void> _sendOtpViaFirebase({int? resendToken}) async {
    final rawPhone = context.read<SignupController>().draft.phone;
    final phone = ApiClient.formatE164(rawPhone);
    setState(() => _sending = true);
    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: phone,
        forceResendingToken: resendToken,
        verificationCompleted: (PhoneAuthCredential credential) async {
          if (_busy || !mounted) return;
          if (credential.smsCode != null && mounted) {
            setState(() => _code = credential.smsCode!);
          }
          // Delegates to the same completion path as manual entry (_verify) so
          // Android's automatic SMS-retrieval can't drift from it again — this used
          // to duplicate that logic inline, always land on Preferences regardless
          // of role, and skip signup.submit()/session.adopt() entirely, so a worker
          // whose phone auto-verified never got a real account or worker onboarding.
          await _completeWithCredential(credential);
        },
        verificationFailed: (FirebaseAuthException e) {
          if (!mounted) return;
          // No silent fallback: a phone that Firebase couldn't text can't be
          // verified, and signup needs a Firebase identity. Say why, and let
          // the countdown-less Resend button retry.
          setState(() => _sending = false);
          slSnack(context, AuthService.friendlyFirebaseError(e.code), icon: Icons.error_outline);
        },
        codeSent: (String verificationId, int? resendToken) {
          if (!mounted) return;
          setState(() {
            _verificationId = verificationId;
            _resendToken = resendToken;
            _sending = false;
          });
          slSnack(context, 'SMS code sent to $phone');
          _startCountdown();
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      slSnack(
        context,
        e is FirebaseAuthException
            ? AuthService.friendlyFirebaseError(e.code)
            : 'Couldn\'t send the code. Please try again',
        icon: Icons.error_outline,
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    _timer?.cancel();
    setState(() => _seconds = 60);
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
    final verificationId = _verificationId;
    if (verificationId == null || verificationId.isEmpty) {
      slSnack(context, 'The code hasn\'t been sent yet — try Resend code', icon: Icons.error_outline);
      return;
    }
    await _completeWithCredential(
      PhoneAuthProvider.credential(verificationId: verificationId, smsCode: _code.trim()),
    );
  }

  /// Shared by manual code entry and Android's automatic SMS-retrieval
  /// callback — both end up with a verified phone credential that must be tied
  /// to a Firebase identity and a ServLocal profile before moving on, and both
  /// must land on the same next screen (worker registration vs. preferences).
  ///
  /// Fresh signup: the phone credential creates the Firebase user, the
  /// email/password from the form is linked onto it, then the profile is
  /// created. Google user adding a number: the credential is linked to the
  /// Firebase user who is already signed in, then attached to the profile.
  Future<void> _completeWithCredential(PhoneAuthCredential credential) async {
    final signup = context.read<SignupController>();
    final session = context.read<SessionState>();
    final auth = AuthService();
    final isPro = signup.role == UserRole.pro;
    if (!mounted) return;
    setState(() => _busy = true);
    try {
      if (signup.isCompletingSocialProfile) {
        final user = await auth.applyPhoneCredential(credential, linkToCurrent: true);
        final idToken = await user.getIdToken(true);
        if (idToken == null) {
          throw ApiException(statusCode: 401, message: 'Could not read your sign-in. Please try again');
        }
        await auth.attachVerifiedPhone(
          phone: ApiClient.formatE164(signup.draft.phone),
          firebaseIdToken: idToken,
        );
        await session.tryRestoreSession();
      } else {
        final user = await auth.applyPhoneCredential(credential, linkToCurrent: false);
        await auth.linkEmailPassword(user, signup.draft.email, signup.draft.password);
        session.adopt(await signup.submit(isPro ? UserRole.pro : UserRole.client));
      }

      if (!mounted) return;
      setState(() => _busy = false);
      _goNext(isPro);
    } catch (e) {
      if (!mounted) return;
      _otpKey.currentState?.clear();
      setState(() {
        _busy = false;
        _code = '';
      });
      final message = e is FirebaseAuthException
          ? AuthService.friendlyFirebaseError(e.code)
          : e is ApiException
              ? e.message
              : e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      slSnack(context, message, icon: Icons.error_outline);
    }
  }

  void _goNext(bool isPro) {
    if (isPro) {
      Navigator.pushNamed(context, Routes.workerRegistration, arguments: {'step': 3});
    } else {
      Navigator.pushNamed(context, Routes.preferences);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phone = context.read<SignupController>().draft.phone;
    final display = phone.isEmpty ? '+1 (555) 012-3456' : phone;
    final complete = _code.length == 6;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.bg,
        body: Column(
          children: [
            const SLHeader(
              title: 'Verify your number',
              subtitle: 'We sent a verification code to your phone',
              radius: 28,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 26),
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x0E082C34),
                          blurRadius: 18,
                          offset: Offset(0, 5),
                          spreadRadius: -2,
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        // Polished hero ring icon badge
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
                            child: const Icon(Icons.mark_email_unread_rounded, size: 34, color: SL.teal),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text('Enter 6-digit code', style: SL.sora(20, spacing: -.4)),
                        const SizedBox(height: 8),
                        Text(
                          'Enter the verification code sent to',
                          style: SL.manrope(13, color: SL.muted),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: SL.teal.withValues(alpha: .08),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: SL.teal.withValues(alpha: .2)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.phone_iphone_rounded, size: 14, color: SL.teal),
                              const SizedBox(width: 6),
                              Text(
                                display,
                                style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.tealDark),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        SLOtpField(
                          key: _otpKey,
                          onChanged: (v) => setState(() => _code = v),
                          onCompleted: (v) {
                            if (!_busy) _verify();
                          },
                        ),
                        const SizedBox(height: 12),
                        if (_sending)
                          Text('Sending code…', style: SL.manrope(12.5, color: SL.hint)),
                        const SizedBox(height: 10),
                        if (!_sending)
                        Center(
                          child: _seconds > 0
                              ? Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                  decoration: BoxDecoration(
                                    color: SL.bgSubtle,
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(color: SL.border),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.timer_outlined, size: 14, color: SL.hint),
                                      const SizedBox(width: 6),
                                      Text.rich(
                                        TextSpan(children: [
                                          const TextSpan(text: 'Resend code in '),
                                          TextSpan(
                                            text: '0:${_seconds.toString().padLeft(2, '0')}',
                                            style: SL.manrope(13, weight: FontWeight.w800, color: SL.ink),
                                          ),
                                        ]),
                                        style: SL.manrope(12.5, color: SL.body),
                                      ),
                                    ],
                                  ),
                                )
                              : GestureDetector(
                                  onTap: () => _sendOtpViaFirebase(resendToken: _resendToken),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: SL.teal.withValues(alpha: .1),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      'Resend code',
                                      style: SL.manrope(13, weight: FontWeight.w800, color: SL.teal),
                                    ),
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SLPrimaryButton('Verify', loading: _busy, onTap: complete ? _verify : null),
                  const SizedBox(height: 16),
                  Center(
                    child: GestureDetector(
                      onTap: () => Navigator.maybePop(context),
                      child: Text('Change phone number',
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
