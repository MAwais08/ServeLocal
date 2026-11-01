import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../services/auth_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// Worker edits the public profile (name, headline, bio, photo) clients see.
class EditPublicProfileScreen extends StatefulWidget {
  const EditPublicProfileScreen({super.key});

  @override
  State<EditPublicProfileScreen> createState() => _EditPublicProfileScreenState();
}

class _EditPublicProfileScreenState extends State<EditPublicProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _headline;
  late final TextEditingController _bio;

  @override
  void initState() {
    super.initState();
    final session = context.read<SessionState>();
    final profile = context.read<WorkerProfileController>();
    _name = TextEditingController(text: session.user?.name ?? '');
    _headline = TextEditingController(text: profile.headline.isNotEmpty ? profile.headline : (session.user?.trade ?? ''));
    _bio = TextEditingController(text: profile.bio);
  }

  @override
  void dispose() {
    _name.dispose();
    _headline.dispose();
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final session = context.read<SessionState>();
    final profile = context.read<WorkerProfileController>();
    FocusScope.of(context).unfocus();
    try {
      await session.updateProfile(name: _name.text.trim());
    } catch (e) {
      if (!mounted) return;
      slSnack(context, 'Could not save your name: ${e.toString().replaceFirst(RegExp(r'^Exception:s*'), '')}', icon: Icons.error_outline);
      return;
    }
    profile.update(headline: _headline.text.trim(), bio: _bio.text.trim());
    if (!mounted) return;
    slSnack(context, 'Public profile updated');
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<WorkerProfileController>();
    final initials = _name.text.trim().isEmpty
        ? 'P'
        : _name.text.trim().split(RegExp(r'\s+')).map((w) => w[0]).take(2).join().toUpperCase();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Edit Public Profile', subtitle: 'How clients see you'),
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
                              if (profile.avatarBytes != null)
                                ClipOval(
                                  child: Image.memory(profile.avatarBytes!,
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
                                context.read<WorkerProfileController>().updateAvatar(bytes);
                                final url = await AuthService().uploadAvatar(bytes);
                                if (url != null && context.mounted) {
                                  slSnack(context, 'Avatar photo updated');
                                }
                              }
                            },
                            child: Text('Change photo',
                                style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 22),
                    const SLFieldLabel('Display name'),
                    SLTextField(
                      controller: _name,
                      hint: 'Full name',
                      textCapitalization: TextCapitalization.words,
                      validator: Validators.name,
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('Professional headline'),
                    SLTextField(
                      controller: _headline,
                      hint: 'e.g. Licensed Electrician',
                      textCapitalization: TextCapitalization.words,
                      validator: (v) => Validators.required(v, 'Headline'),
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('About you'),
                    SLTextField(
                      controller: _bio,
                      hint: 'Tell clients about your experience, specialities and what sets you apart…',
                      maxLines: 5,
                      validator: (v) => Validators.minLength(v, 20, 'Bio'),
                    ),
                    const SizedBox(height: 16),
                    const SLBanner(
                      'This appears on your public profile and in search results.',
                      icon: Icons.visibility_outlined,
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
