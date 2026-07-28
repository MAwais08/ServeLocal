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
    _name = TextEditingController(text: session.user?.name ?? 'Jenna Torres');
    _email = TextEditingController(text: session.user?.email ?? 'jenna.torres@email.com');
    _phone = TextEditingController(text: session.user?.phone ?? '+923001234567');
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    context.read<SessionState>().updateProfile(
          name: _name.text.trim(),
          email: _email.text.trim(),
          phone: _phone.text.trim(),
        );
    FocusScope.of(context).unfocus();
    slSnack(context, 'Profile updated');
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();
    final initials = _name.text.trim().isEmpty
        ? 'JT'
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
                            onTap: () async {
                              final bytes = await pickImageBytes(context);
                              if (bytes != null && context.mounted) {
                                context.read<SessionState>().updateAvatar(bytes);
                              }
                            },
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
                      hint: 'e.g. Jenna Torres',
                      textCapitalization: TextCapitalization.words,
                      validator: Validators.name,
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('Email'),
                    SLTextField(
                      controller: _email,
                      hint: 'you@email.com',
                      keyboardType: TextInputType.emailAddress,
                      validator: Validators.email,
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('Phone number'),
                    SLTextField(
                      controller: _phone,
                      hint: '300 1234567',
                      prefixText: '+92  ',
                      keyboardType: TextInputType.phone,
                      validator: Validators.phone,
                    ),
                    const SizedBox(height: 16),
                    const SLBanner(
                      "Pros you book with can see your name and use this number to confirm visits.",
                      icon: Icons.privacy_tip_outlined,
                    ),
                    const SizedBox(height: 18),
                    SLPrimaryButton('Save Changes', onTap: _save),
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
