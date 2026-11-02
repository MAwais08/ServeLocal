import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_location_card.dart';

/// E — Create Account · Step 2. Category picks + location write into the shared
/// signup draft; finishing registers the user and lands on Home.
class PreferencesScreen extends StatefulWidget {
  const PreferencesScreen({super.key});

  @override
  State<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends State<PreferencesScreen> {
  static const _cats = [
    (Icons.plumbing_outlined, 'Plumbing'),
    (Icons.bolt_outlined, 'Electrical'),
    (Icons.cleaning_services_outlined, 'Cleaning'),
    (Icons.grass_outlined, 'Lawn Care'),
    (Icons.handyman_outlined, 'Carpentry'),
    (Icons.ac_unit_outlined, 'AC Repair'),
  ];

  bool _busy = false;

  // AuthService.uploadAvatar swallows errors and returns null; say so instead of landing on Home as if it worked.
  Future<void> _uploadPhoto(SignupController signup) async {
    final bytes = signup.draft.avatarBytes;
    if (bytes == null) return;
    final url = await AuthService().uploadAvatar(bytes);
    if (url == null && mounted) {
      slSnack(context, "Couldn't upload your photo. You can add it later from Edit profile.", icon: Icons.error_outline);
    }
  }

  Future<void> _finish() async {
    final signup = context.read<SignupController>();
    final session = context.read<SessionState>();
    setState(() => _busy = true);
    try {
      if (signup.isCompletingSocialProfile || session.isSignedIn) {
        await _uploadPhoto(signup);
        if (signup.draft.location.trim().isNotEmpty) {
          await session.updateLocation(signup.draft.location.trim());
        }
        final refreshed = await AuthService().fetchCurrentUser();
        if (!mounted) return;
        if (refreshed != null) session.adopt(refreshed);
        signup.isCompletingSocialProfile = false;
      } else {
        final user = await signup.submit(session.role);
        if (!mounted) return;
        session.adopt(user);
        await _uploadPhoto(signup);
        if (signup.draft.location.trim().isNotEmpty) {
          await session.updateLocation(signup.draft.location.trim());
        }
      }
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, Routes.home, (route) => false);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      final msg = e is ApiException
          ? e.message
          : e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      slSnack(context, msg, icon: Icons.error_outline);
    }
  }



  @override
  Widget build(BuildContext context) {
    final signup = context.watch<SignupController>();
    final session = context.watch<SessionState>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.bg,
        body: Column(
          children: [
            SLHeader(
              title: 'Almost there',
              subtitle: 'Help us personalise your experience',
              radius: 28,
              bottom: Row(
                children: [
                  const Expanded(child: _Segment(filled: true)),
                  const SizedBox(width: 8),
                  const Expanded(child: _Segment(filled: true)),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      'Step 2 of 2',
                      style: SL.manrope(11, weight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
                children: [
                  // Polished Avatar Picker Section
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
                                                const Icon(Icons.person_add_alt_1_rounded, size: 28, color: SL.teal),
                                                const SizedBox(height: 3),
                                                Text(
                                                  'Add photo',
                                                  style: SL.manrope(10, weight: FontWeight.w800, color: SL.teal),
                                                ),
                                              ],
                                            )),
                                ),
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: SL.teal,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: Colors.white, width: 2),
                                    boxShadow: const [
                                      BoxShadow(color: Color(0x30000000), blurRadius: 6, offset: Offset(0, 2)),
                                    ],
                                  ),
                                  child: const Icon(Icons.camera_alt_rounded, size: 15, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Profile Photo (Optional)',
                          style: SL.manrope(13, weight: FontWeight.w700, color: SL.ink),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Builds instant trust with top pros',
                          style: SL.manrope(12, color: SL.hint),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  // Category Grid Selection Card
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('What do you need help with?', style: SL.sora(15, spacing: -.2)),
                        const SizedBox(height: 4),
                        Text('Select categories to see relevant local pros',
                            style: SL.manrope(12, color: SL.muted)),
                        const SizedBox(height: 14),
                        GridView.count(
                          crossAxisCount: 3,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 1.25,
                          children: [
                            for (final (icon, label) in _cats)
                              GestureDetector(
                                onTap: () => signup.toggleCategory(label),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  decoration: BoxDecoration(
                                    color: signup.hasCategory(label)
                                        ? const Color(0xFFF0FDFD)
                                        : Colors.white,
                                    border: Border.all(
                                      color: signup.hasCategory(label) ? SL.teal : SL.border,
                                      width: signup.hasCategory(label) ? 1.8 : 1.2,
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                    boxShadow: signup.hasCategory(label)
                                        ? const [
                                            BoxShadow(
                                              color: Color(0x200097A7),
                                              blurRadius: 8,
                                              offset: Offset(0, 3),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Stack(
                                    children: [
                                      Center(
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Icon(
                                              icon,
                                              size: 22,
                                              color: signup.hasCategory(label) ? SL.teal : SL.hint,
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              label,
                                              style: SL.manrope(11,
                                                  weight: signup.hasCategory(label)
                                                      ? FontWeight.w800
                                                      : FontWeight.w600,
                                                  color: signup.hasCategory(label)
                                                      ? SL.tealDark
                                                      : SL.label),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (signup.hasCategory(label))
                                        Positioned(
                                          top: 6,
                                          right: 6,
                                          child: Container(
                                            width: 16,
                                            height: 16,
                                            decoration: const BoxDecoration(
                                              color: SL.teal,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(Icons.check_rounded,
                                                size: 11, color: Colors.white),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  SLLocationCard(
                    location: signup.draft.location,
                    onChanged: (loc) => setState(() => signup.draft.location = loc),
                  ),
                  const SizedBox(height: 24),
                  SLPrimaryButton('Find Pros Near Me →', loading: _busy, onTap: _finish),
                  const SizedBox(height: 14),
                  Center(
                    child: Text('You can always update this later',
                        style: SL.manrope(12.5, color: SL.hint)),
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

class _Segment extends StatelessWidget {
  const _Segment({this.filled = false});
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      height: 5,
      decoration: BoxDecoration(
        color: filled ? Colors.white : Colors.white.withValues(alpha: .28),
        borderRadius: BorderRadius.circular(99),
        boxShadow: filled
            ? const [
                BoxShadow(color: Color(0x30FFFFFF), blurRadius: 4, offset: Offset(0, 1)),
              ]
            : null,
      ),
    );
  }
}
