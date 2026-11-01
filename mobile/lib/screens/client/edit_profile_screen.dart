import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// Client edits their own profile (name / email / phone). A full-screen
/// counterpart to the worker's Edit Public Profile, replacing the old
/// name+email-only dialog on the Account screen.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _phone;

  @override
  void initState() {
    super.initState();
    final session = context.read<SessionState>();
    _name = TextEditingController(text: session.user?.name ?? '');
    _email = TextEditingController(text: session.user?.email ?? '');
    _phone = TextEditingController(text: session.user?.phone ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  bool _busy = false;

  Future<void> _save() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await context.read<SessionState>().updateProfile(name: _name.text.trim());
      if (!mounted) return;
      slSnack(context, 'Profile updated');
      Navigator.maybePop(context);
    } catch (e) {
      if (!mounted) return;
      slSnack(context, 'Could not save: ${e.toString().replaceFirst(RegExp(r'^Exception:s*'), '')}', icon: Icons.error_outline);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePhoto() async {
    final bytes = await pickImageBytes(context);
    if (bytes == null || !mounted) return;
    try {
      await context.read<SessionState>().updateAvatar(bytes);
      if (mounted) slSnack(context, 'Photo updated');
    } catch (e) {
      if (mounted) slSnack(context, e.toString().replaceFirst(RegExp(r'^Exception:s*'), ''), icon: Icons.error_outline);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();
    final initials = _name.text.trim().isEmpty
        ? 'U'
        : _name.text.trim().split(RegExp(r'\s+')).map((w) => w[0]).take(2).join().toUpperCase();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Edit profile', subtitle: 'Your ServLocal account'),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                  children: [
                    Center(
                      child: Column(
                        children: [
                          Stack(
                            children: [
                              if (session.avatarBytes != null)
                                ClipOval(
                                  child: Image.memory(session.avatarBytes!,
                                      width: 84, height: 84, fit: BoxFit.cover),
                                )
                              else if (session.user?.avatarUrl != null && session.user!.avatarUrl!.isNotEmpty)
                                ClipOval(
                                  child: Image.network(session.user!.avatarUrl!,
                                      width: 84, height: 84, fit: BoxFit.cover),
                                )
                              else
                                SLAvatar(initials, size: 84, radius: 26, fontSize: 26),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: SL.teal,
                                    shape: BoxShape.circle,
                                    border: Border.all(color: SL.bg, width: 2),
                                  ),
                                  child: const Icon(Icons.camera_alt_rounded, size: 13, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          GestureDetector(
                            onTap: _changePhoto,
                            child: Text('Change photo',
                                style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    const SLFieldLabel('Full name'),
                    SLTextField(
                      controller: _name,
                      hint: 'Full name',
                      textCapitalization: TextCapitalization.words,
                      validator: Validators.name,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('Email'),
                    // Read-only: the email is the account identity.
                    IgnorePointer(
                      child: SLTextField(controller: _email, hint: 'you@email.com', fill: SL.bgSubtle),
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('Phone number'),
                    // Read-only: a new number has to be verified by a code.
                    IgnorePointer(
                      child: SLTextField(controller: _phone, hint: 'No phone number yet', fill: SL.bgSubtle),
                    ),
                    const SizedBox(height: 16),
                    const SLBanner(
                      "Pros you book with can see your name and use your number to confirm visits. Email and phone can't be changed here.",
                      icon: Icons.privacy_tip_outlined,
                    ),
                    const SizedBox(height: 18),
                    SLPrimaryButton('Save Changes', loading: _busy, onTap: _save),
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
