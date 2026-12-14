import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/country_code.dart';
import '../../widgets/sl_location_card.dart';
import '../../widgets/sl_text_field.dart';

/// 08 — Worker Registration.
/// Multi-Step Flow:
/// Step 1: Account Credentials (Name, Email, Phone, Password, Terms) -> Routes.verifyPhone
/// Step 3: Pro Profile Setup (Avatar Picker, Trade Categories, SLLocationCard GPS & Modal, Docs) -> Routes.workerPlan
class WorkerRegistrationScreen extends StatefulWidget {
  const WorkerRegistrationScreen({super.key});

  @override
  State<WorkerRegistrationScreen> createState() => _WorkerRegistrationScreenState();
}

class _WorkerRegistrationScreenState extends State<WorkerRegistrationScreen> {
  final _step1FormKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();

  static const _trades = [
    (Icons.plumbing_outlined, 'Plumbing'),
    (Icons.bolt_outlined, 'Electrical'),
    (Icons.cleaning_services_outlined, 'Cleaning'),
    (Icons.grass_outlined, 'Lawn Care'),
    (Icons.handyman_outlined, 'Carpentry'),
    (Icons.ac_unit_outlined, 'AC Repair'),
    (Icons.build_outlined, 'Handyman'),
    (Icons.format_paint_outlined, 'Painting'),
  ];

  int _currentStep = 1;
  CountryCode _country = CountryCode.us;
  String _selectedTrade = 'Plumbing';
  String _selectedRadius = '10 mi';
  bool _obscurePassword = true;
  bool _agree = true;
  bool _busy = false;
  String? _errorMessage;
  bool _stepArgsRead = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Read route arguments here (before the first build) rather than via a
    // postFrameCallback, so a social/verified-phone entrant landing on step 3
    // doesn't flash the step-1 form for a frame first.
    if (_stepArgsRead) return;
    _stepArgsRead = true;
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is Map<String, dynamic> && args.containsKey('step')) {
      _currentStep = args['step'] as int;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  // Step 1: Account Details -> Verify Phone
  Future<void> _continueStep1() async {
    if (!_step1FormKey.currentState!.validate()) return;
    context.read<SignupController>().isCompletingSocialProfile = false;
    if (!_agree) {
      slSnack(context, 'Please accept the Terms of Service & Privacy Policy', icon: Icons.info_outline);
      return;
    }
    final signup = context.read<SignupController>();
    signup.role = UserRole.pro;
    setState(() {
      _errorMessage = null;
      _busy = true;
    });
    try {
      // Matches Create Account's pre-check so a worker signing up with an
      // already-registered email/phone finds out before an OTP is sent, not
      // after they've entered a real code.
      final fullPhone = '${_country.dialCode}${_phone.text.trim().replaceAll(RegExp(r'\D'), '')}';
      await AuthService().checkAvailability(
        email: _email.text.trim(),
        phone: fullPhone,
        role: UserRole.pro,
      );
      if (!mounted) return;
      setState(() => _busy = false);

      signup.draft.name = _name.text.trim();
      signup.draft.email = _email.text.trim();
      signup.draft.phone = fullPhone;
      signup.draft.password = _password.text;

      FocusScope.of(context).unfocus();
      Navigator.pushNamed(context, Routes.verifyPhone);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _busy = false;
      });
      slSnack(context, e.message, icon: Icons.error_outline);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        _busy = false;
      });
      slSnack(context, e.toString(), icon: Icons.error_outline);
    }
  }

  // Step 3: Pro Profile, Location, Docs -> Choose Plan
  Future<void> _continueStep3() async {
    if (_busy) return;
    final signup = context.read<SignupController>();
    final session = context.read<SessionState>();
    final verification = context.read<VerificationController>();

    if (verification.idDoc == null) {
      slSnack(context, 'Please upload a Government-issued ID to continue', icon: Icons.warning_amber_rounded);
      return;
    }

    if (verification.insuranceDoc == null) {
      slSnack(context, 'Please upload Proof of Insurance to continue', icon: Icons.warning_amber_rounded);
      return;
    }

    signup.draft.categories.clear();
    signup.draft.categories.add(_selectedTrade);

    setState(() {
      _errorMessage = null;
      _busy = true;
    });

    try {
      if (signup.draft.avatarBytes != null) {
        await AuthService().uploadAvatar(signup.draft.avatarBytes!);
      }
      if (signup.draft.location.trim().isNotEmpty) {
        await session.updateLocation(signup.draft.location.trim());
      }

      await AuthService().createWorkerProfile(
        trade: _selectedTrade,
        serviceArea: '${signup.draft.location} · $_selectedRadius',
      );

      // Uploads both documents through the shared verification path and moves
      // the worker to PENDING server-side. A failed upload must not let the
      // worker walk on to the plan screen as if the docs were received.
      final uploaded = await verification.submit();
      if (!mounted) return;
      if (!uploaded) {
        setState(() {
          _errorMessage = verification.errorMessage ?? 'Document upload failed. Please try again.';
          _busy = false;
        });
        slSnack(context, _errorMessage!, icon: Icons.error_outline);
        return;
      }

      await _adoptFinalUser(signup, session);
      if (!mounted) return;
      setState(() => _busy = false);
      FocusScope.of(context).unfocus();
      Navigator.pushNamed(context, Routes.workerPlan);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      final msg = e is ApiException ? e.message : e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      slSnack(context, msg, icon: Icons.error_outline);
    }
  }

  Future<void> _adoptFinalUser(SignupController signup, SessionState session) async {
    final refreshed = await AuthService().fetchCurrentUser();
    if (refreshed != null) {
      session.adopt(refreshed);
    } else {
      session.adopt(signup.draft.toUser(UserRole.pro));
    }
    signup.isCompletingSocialProfile = false;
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
              title: _currentStep == 3 ? 'Pro profile setup' : 'Become a pro',
              subtitle: _currentStep == 3
                  ? 'Avatar, trade, service location & verification docs'
                  : 'Set up your worker account & credentials',
              radius: 28,
              bottom: Row(
                children: [
                  Expanded(child: _ProgressSegment(filled: true)),
                  const SizedBox(width: 5),
                  Expanded(child: _ProgressSegment(filled: _currentStep >= 2)),
                  const SizedBox(width: 5),
                  Expanded(child: _ProgressSegment(filled: _currentStep >= 3)),
                  const SizedBox(width: 5),
                  Expanded(child: _ProgressSegment(filled: _currentStep >= 4)),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      'Step $_currentStep of 4',
                      style: SL.manrope(11, weight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _currentStep == 3 ? _buildStep3View() : _buildStep1View(),
            ),
          ],
        ),
      ),
    );
  }

  // STEP 1 VIEW: Account Details Form
  Widget _buildStep1View() {
    return Form(
      key: _step1FormKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
        children: [
          if (_errorMessage != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: BoxDecoration(
                color: const Color(0xFFFEE2E2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFCA5A5)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline_rounded, size: 18, color: Color(0xFF991B1B)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: SL.manrope(13, weight: FontWeight.w600, color: const Color(0xFF991B1B)),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Card 1: Account Credentials
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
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
                const SLSectionLabel('Create your profile'),
                const SizedBox(height: 12),
                const SLFieldLabel('Full Name'),
                SLTextField(
                  controller: _name,
                  icon: Icons.person_outline_rounded,
                  hint: 'Full name',
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  validator: Validators.name,
                ),
                const SizedBox(height: 12),
                const SLFieldLabel('Email Address'),
                SLTextField(
                  controller: _email,
                  icon: Icons.mail_outline_rounded,
                  hint: 'you@example.com',
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: Validators.email,
                ),
                const SizedBox(height: 12),
                const SLFieldLabel('Phone Number'),
                SLTextField(
                  controller: _phone,
                  prefix: CountryCodeChip(
                    country: _country,
                    onTap: () async {
                        final picked = await pickCountryCode(context, _country);
                        if (picked != null) setState(() => _country = picked);
                      },
                  ),
                  hint: '5551234567',
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  validator: (v) => Validators.phoneForCountry(v, _country),
                ),
                const SizedBox(height: 12),
                const SLFieldLabel('Password'),
                SLTextField(
                  controller: _password,
                  icon: Icons.lock_outline_rounded,
                  hint: 'Create a strong password',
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
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Terms & Privacy Checkbox
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: SL.border),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                GestureDetector(
                  onTap: () => setState(() => _agree = !_agree),
                  child: SLCheckbox(checked: _agree),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                        text: 'I agree to the ',
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => setState(() => _agree = !_agree),
                      ),
                      TextSpan(
                        text: 'Terms of Service',
                        style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => Navigator.pushNamed(context, Routes.termsPolicies),
                      ),
                      TextSpan(
                        text: ' & ',
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => setState(() => _agree = !_agree),
                      ),
                      TextSpan(
                        text: 'Privacy Policy',
                        style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => Navigator.pushNamed(context, Routes.privacyPolicy),
                      ),
                    ]),
                    style: SL.manrope(12.5, color: SL.body, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          SLPrimaryButton('Continue → Verify Phone', loading: _busy, onTap: _busy ? null : _continueStep1),
          const SizedBox(height: 18),
          Center(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: 'Already have an account? ',
                    style: SL.manrope(13.5, color: SL.muted)),
                WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.pushNamedAndRemoveUntil(
                        context, Routes.signIn, (r) => r.isFirst),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
                      child: Text('Sign in',
                          style: SL.manrope(13.5, weight: FontWeight.w800, color: SL.teal)),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  // STEP 3 VIEW: Avatar, Trade, Location Card & Docs
  Widget _buildStep3View() {
    final signup = context.watch<SignupController>();
    final verification = context.watch<VerificationController>();
    final session = context.watch<SessionState>();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
      children: [
        // 1. Profile Avatar Picker (Exact same as User side PreferencesScreen!)
        Container(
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
              GestureDetector(
                onTap: () async {
                  final bytes = await pickImageBytes(context);
                  if (bytes != null) setState(() => signup.draft.avatarBytes = bytes);
                },
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 96,
                      height: 96,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SL.avatarTeal,
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x220097A7),
                            blurRadius: 14,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Container(
                        clipBehavior: Clip.antiAlias,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                        ),
                        child: signup.draft.avatarBytes != null
                            ? Image.memory(signup.draft.avatarBytes!, fit: BoxFit.cover)
                            : (session.user?.avatarUrl != null
                                ? Image.network(session.user!.avatarUrl!, fit: BoxFit.cover)
                                : Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.person_rounded, size: 42, color: SL.teal),
                                    ],
                                  )),
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: SL.teal,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Icons.camera_alt_rounded, size: 14, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text('Upload Profile Photo', style: SL.sora(15, spacing: -.3)),
              const SizedBox(height: 2),
              Text('Help clients recognize you on ServLocal', style: SL.manrope(12.5, color: SL.muted)),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // 2. Interactive Trade Categories Grid (Matching User side!)
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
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
              const SLSectionLabel('Select Primary Trade'),
              const SizedBox(height: 4),
              Text('Choose your main service category', style: SL.manrope(12.5, color: SL.muted)),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _trades.map((t) {
                  final sel = _selectedTrade == t.$2;
                  return ChoiceChip(
                    avatar: Icon(t.$1, size: 16, color: sel ? Colors.white : SL.teal),
                    label: Text(t.$2, style: SL.manrope(12.5, weight: FontWeight.w700, color: sel ? Colors.white : SL.ink)),
                    selected: sel,
                    selectedColor: SL.teal,
                    backgroundColor: SL.bgSubtle,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _selectedTrade = t.$2),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),

        // 3. Service Location Card (SLLocationCard: 1-tap GPS & Address Modal!)
        SLLocationCard(
          title: 'Base Location & Service Area',
          subtitle: 'Used to calculate distance to local service clients',
          location: signup.draft.location,
          onChanged: (newLoc) => setState(() => signup.draft.location = newLoc),
        ),
        const SizedBox(height: 12),

        // Coverage Radius Selector (Responsive Column to prevent horizontal overflow)
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: SL.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.radar_rounded, size: 18, color: SL.teal),
                  const SizedBox(width: 8),
                  Text('Coverage Radius', style: SL.manrope(13, weight: FontWeight.w700, color: SL.ink)),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: ['5 mi', '10 mi', '25 mi', '50 mi'].map((r) {
                  final sel = _selectedRadius == r;
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: ChoiceChip(
                        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                        label: Center(
                          child: Text(
                            r,
                            style: SL.manrope(11.5, weight: FontWeight.w700, color: sel ? Colors.white : SL.body),
                          ),
                        ),
                        selected: sel,
                        selectedColor: SL.teal,
                        backgroundColor: SL.bgSubtle,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _selectedRadius = r),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // 4. ID & Insurance Verification Section
        const SLSectionLabel('ID & insurance verification'),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(children: [
            const TextSpan(text: 'Upload a government ID and proof of insurance to earn your '),
            TextSpan(
                text: 'Verified badge',
                style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
            const TextSpan(text: '.'),
          ]),
          style: SL.manrope(12.5, color: SL.muted, height: 1.5),
        ),
        const SizedBox(height: 12),
        SLUploadCard(
          icon: Icons.upload_rounded,
          title: 'Government-issued ID *',
          sub: "Driver's license, passport, or state ID (Required)",
          done: verification.idDoc != null,
          onTap: () async {
            final bytes = await pickImageBytes(context);
            if (bytes != null && mounted) {
              verification.setIdDoc(bytes);
            }
          },
        ),
        const SizedBox(height: 10),
        SLUploadCard(
          icon: Icons.shield_outlined,
          title: 'Proof of Insurance *',
          sub: 'Certificate of Liability Insurance (Required)',
          done: verification.insuranceDoc != null,
          onTap: () async {
            final bytes = await pickImageBytes(context);
            if (bytes != null && mounted) {
              verification.setInsuranceDoc(bytes);
            }
          },
        ),
        const SizedBox(height: 22),
        SLPrimaryButton('Continue → Choose Plan', loading: _busy, onTap: _busy ? null : _continueStep3),
      ],
    );
  }
}

class _ProgressSegment extends StatelessWidget {
  const _ProgressSegment({required this.filled});
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 4,
      decoration: BoxDecoration(
        color: filled ? SL.tealSoft : Colors.white.withValues(alpha: .22),
        borderRadius: BorderRadius.circular(99),
      ),
    );
  }
}



