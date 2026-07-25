import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../services/api_client.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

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

  Future<void> _finish() async {
    final signup = context.read<SignupController>();
    final session = context.read<SessionState>();
    setState(() => _busy = true);
    try {
      final user = await signup.submit(session.role);
      if (!mounted) return;
      session.adopt(user);
      if (signup.draft.location.trim().isNotEmpty) {
        await session.updateLocation(signup.draft.location.trim());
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

  Future<void> _editLocation() async {
    final signup = context.read<SignupController>();
    final controller = TextEditingController(text: signup.draft.location);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Your location', style: SL.sora(16)),
        content: SLTextField(
          controller: controller,
          icon: Icons.location_on_outlined,
          hint: 'City, State · ZIP',
          fill: SL.bgSubtle,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: Text('Save', style: SL.manrope(13, weight: FontWeight.w800, color: SL.teal)),
          ),
        ],
      ),
    );
    if (result != null && result.isNotEmpty) {
      setState(() => signup.draft.location = result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final signup = context.watch<SignupController>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'Almost there',
              subtitle: 'Help us personalise your experience',
              bottom: Row(
                children: [
                  const Expanded(child: _Segment()),
                  const SizedBox(width: 8),
                  const Expanded(child: _Segment()),
                  const SizedBox(width: 8),
                  Text('Step 2 of 2',
                      style: SL.manrope(11.5,
                          weight: FontWeight.w700, color: Colors.white.withValues(alpha: .85))),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
                children: [
                  Column(
                    children: [
                      GestureDetector(
                        onTap: () async {
                          final bytes = await pickImageBytes(context);
                          if (bytes != null) setState(() => signup.draft.avatarBytes = bytes);
                        },
                        child: Container(
                          width: 92,
                          height: 92,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(color: SL.teal, width: 2, strokeAlign: BorderSide.strokeAlignOutside),
                          ),
                          child: signup.draft.avatarBytes != null
                              ? Image.memory(signup.draft.avatarBytes!, fit: BoxFit.cover)
                              : Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.photo_camera_outlined, size: 26, color: SL.teal),
                                    const SizedBox(height: 4),
                                    Text('Add photo',
                                        style: SL.manrope(10, weight: FontWeight.w700, color: SL.teal)),
                                  ],
                                ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('Optional — builds trust with pros', style: SL.manrope(12, color: SL.hint)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text('What do you need help with?', style: SL.manrope(13, weight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 9,
                    crossAxisSpacing: 9,
                    childAspectRatio: 1.35,
                    children: [
                      for (final (icon, label) in _cats)
                        GestureDetector(
                          onTap: () => signup.toggleCategory(label),
                          child: Container(
                            decoration: BoxDecoration(
                              color: signup.hasCategory(label)
                                  ? SL.teal.withValues(alpha: .08)
                                  : Colors.white,
                              border: Border.all(
                                  color: signup.hasCategory(label) ? SL.teal : SL.border, width: 1.6),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(icon,
                                    size: 21,
                                    color: signup.hasCategory(label) ? SL.tealDeep : SL.hint),
                                const SizedBox(height: 7),
                                Text(label,
                                    style: SL.manrope(11,
                                        weight: FontWeight.w700,
                                        color: signup.hasCategory(label) ? SL.tealDeep : SL.label)),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Text('Your location', style: SL.manrope(13, weight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: _editLocation,
                    child: SLInput(
                      icon: Icons.location_on_outlined,
                      value: signup.draft.location,
                      trailing: Text('Change',
                          style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.teal)),
                    ),
                  ),
                  const SizedBox(height: 22),
                  SLPrimaryButton('Find Pros Near Me →', loading: _busy, onTap: _finish),
                  const SizedBox(height: 13),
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
  const _Segment();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 4,
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(99)),
    );
  }
}
