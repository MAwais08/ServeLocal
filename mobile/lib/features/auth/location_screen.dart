import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/features/auth/auth_repository.dart';

class LocationScreen extends ConsumerStatefulWidget {
  const LocationScreen({super.key});

  @override
  ConsumerState<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends ConsumerState<LocationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _locationController = TextEditingController();
  bool _isSubmitting = false;
  final List<String> _selectedServices = ['Plumbing', 'Electrical'];

  final List<Map<String, String>> _services = [
    {'label': 'Plumbing', 'icon': '🔧'},
    {'label': 'Electrical', 'icon': '⚡'},
    {'label': 'Cleaning', 'icon': '🧴'},
    {'label': 'Lawn Care', 'icon': '🌲'},
    {'label': 'Carpentry', 'icon': '🔨'},
    {'label': 'AC Repair', 'icon': '❄️'},
  ];

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _openMapPicker() async {
    final result = await context.push('/choose-location');
    if (result != null && result is String) {
      setState(() {
        _locationController.text = result;
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      await ref.read(authRepositoryProvider).updateLocation(_locationController.text.trim());
      if (mounted) {
        context.go('/home');
      }
    } catch (e) {
      if (mounted) {
        context.go('/home');
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 40,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.lightTextPrimary),
          onPressed: () => context.go('/verify-phone'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 22.0, vertical: 2.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Almost there! 🎈',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontWeight: FontWeight.w800,
                    fontSize: 24,
                    letterSpacing: -0.5,
                    color: AppColors.lightTextPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                // Progress Bar (Step 2 of 2)
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(color: AppColors.teal, borderRadius: BorderRadius.circular(99)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(color: AppColors.teal, borderRadius: BorderRadius.circular(99)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Text('Step 2 of 2', style: TextStyle(fontSize: 12, color: AppColors.teal, fontWeight: FontWeight.bold)),
                  ],
                ),
                const SizedBox(height: 24),

                // Add Profile Photo Box (Dotted Circle)
                Center(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFE6EAF0), width: 1.5, style: BorderStyle.solid),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            const Icon(Icons.camera_alt_outlined, color: AppColors.lightTextTertiary, size: 24),
                            Positioned(
                              bottom: 2,
                              right: 2,
                              child: Container(
                                padding: const EdgeInsets.all(2),
                                decoration: const BoxDecoration(color: AppColors.teal, shape: BoxShape.circle),
                                child: const Icon(Icons.add, color: Colors.white, size: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: const [
                          Text('Add photo', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary)),
                          Text('Optional — builds trust with pros', style: TextStyle(fontSize: 12, color: AppColors.lightTextTertiary)),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                const Text('What do you need help with?', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary)),
                const SizedBox(height: 10),

                // Categories grid
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _services.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    mainAxisExtent: 38,
                  ),
                  itemBuilder: (context, index) {
                    final s = _services[index];
                    final label = s['label']!;
                    final isSel = _selectedServices.contains(label);
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          if (isSel) {
                            _selectedServices.remove(label);
                          } else {
                            _selectedServices.add(label);
                          }
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                        decoration: BoxDecoration(
                          color: isSel ? AppColors.teal.withOpacity(0.06) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isSel ? AppColors.teal : const Color(0xFFE6EAF0), width: 1.5),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(s['icon']!, style: const TextStyle(fontSize: 14)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isSel ? AppColors.teal : AppColors.lightTextSecondary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),

                const Text('Your location', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.lightTextPrimary)),
                const SizedBox(height: 8),

                // Location display card styled as input field with "Change" button
                TextFormField(
                  key: const Key('location_field'),
                  controller: _locationController,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.location_on_rounded, color: AppColors.teal, size: 18),
                    hintText: 'e.g. San Francisco, CA',
                    hintStyle: const TextStyle(color: AppColors.lightTextTertiary),
                    suffixIcon: TextButton(
                      onPressed: _openMapPicker,
                      child: const Text(
                        'Change',
                        style: TextStyle(color: AppColors.teal, fontWeight: FontWeight.bold, fontSize: 13.5),
                      ),
                    ),
                    fillColor: const Color(0xFFF8FAFC),
                    filled: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE6EAF0))),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFE6EAF0))),
                    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: AppColors.teal, width: 1.5)),
                  ),
                  validator: (value) => (value == null || value.trim().isEmpty) ? 'Enter your location' : null,
                ),
                const SizedBox(height: 12),

                FilledButton(
                  key: const Key('location_submit_button'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    backgroundColor: AppColors.teal,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 2,
                    shadowColor: AppColors.teal.withOpacity(0.4),
                  ),
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Text('Find Pros Near Me →', style: TextStyle(fontFamily: 'Poppins', fontWeight: FontWeight.w700, fontSize: 16)),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  key: const Key('location_skip_button'),
                  onTap: () => context.go('/home'),
                  child: const Text(
                    'You can always update this later',
                    style: TextStyle(color: AppColors.lightTextTertiary, fontWeight: FontWeight.bold, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
