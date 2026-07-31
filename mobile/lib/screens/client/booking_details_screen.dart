import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// 04b — Booking · Job Details. Address, issue type and description are written
/// into the booking draft.
class BookingDetailsScreen extends StatefulWidget {
  const BookingDetailsScreen({super.key});

  @override
  State<BookingDetailsScreen> createState() => _BookingDetailsScreenState();
}

class _BookingDetailsScreenState extends State<BookingDetailsScreen> {
  static const _issues = ['Leak Repair', 'Drain Cleaning', 'Water Heater', 'Pipe Install', 'Emergency'];
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _address;
  late final TextEditingController _description;
  int _issue = 0;
  late final List<Uint8List> _photos;

  @override
  void initState() {
    super.initState();
    final draft = context.read<BookingController>().draft;
    _photos = draft.photos;
    _address = TextEditingController(text: draft.address);
    _description = TextEditingController(
      text: draft.description.isEmpty
          ? 'Leaky pipe under the kitchen sink — dripping constantly into the cabinet. Started yesterday. Need it fixed ASAP before it warps the wood.'
          : draft.description,
    );
  }

  @override
  void dispose() {
    _address.dispose();
    _description.dispose();
    super.dispose();
  }

  void _review() {
    if (!_formKey.currentState!.validate()) return;
    context.read<BookingController>().update((d) {
      d.address = _address.text.trim();
      d.issueType = _issues[_issue];
      d.description = _description.text.trim();
    });
    FocusScope.of(context).unfocus();
    Navigator.pushNamed(context, Routes.bookingConfirm);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'Job details',
              subtitle: 'Step 2 of 3 · Where & what',
              bottom: const _BookingProgress(step: 2),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                  children: [
                    // Location Address Section
                    SLCard(
                      padding: const EdgeInsets.all(16),
                      radius: 18,
                      shadow: SL.cardShadow,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.location_on_rounded, size: 18, color: SL.teal),
                              const SizedBox(width: 8),
                              Text('Service Address', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SLTextField(
                            controller: _address,
                            icon: Icons.my_location_rounded,
                            hint: 'Enter location address for service...',
                            validator: (v) => Validators.required(v, 'Address'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Problem Photos Upload Section
                    SLCard(
                      padding: const EdgeInsets.all(16),
                      radius: 18,
                      shadow: SL.cardShadow,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.add_a_photo_rounded, size: 18, color: SL.teal),
                              const SizedBox(width: 8),
                              Text('Problem Photos (Optional)', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final photo in _photos)
                                SizedBox(
                                  width: 82,
                                  height: 82,
                                  child: Stack(
                                    children: [
                                      Positioned(
                                        left: 0,
                                        bottom: 0,
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(13),
                                          child: Image.memory(photo, width: 76, height: 76, fit: BoxFit.cover),
                                        ),
                                      ),
                                      Positioned(
                                        top: 0,
                                        right: 0,
                                        child: GestureDetector(
                                          onTap: () => setState(() => _photos.remove(photo)),
                                          child: Container(
                                            width: 22,
                                            height: 22,
                                            decoration:
                                                const BoxDecoration(color: SL.navy, shape: BoxShape.circle),
                                            child: const Icon(Icons.close_rounded, size: 13, color: Colors.white),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              GestureDetector(
                                onTap: () async {
                                  final bytes = await pickImageBytes(context);
                                  if (bytes != null) setState(() => _photos.add(bytes));
                                },
                                child: Container(
                                  width: 76,
                                  height: 76,
                                  decoration: BoxDecoration(
                                    color: SL.bgSubtle,
                                    borderRadius: BorderRadius.circular(13),
                                    border: Border.all(color: SL.border, width: 1.6),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.add_rounded, size: 20, color: SL.teal),
                                      const SizedBox(width: 2),
                                      Text('Add Photo',
                                          style: SL.sora(10.5, weight: FontWeight.w800, color: SL.tealDeep)),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Issue Category Selection Chips Section
                    SLCard(
                      padding: const EdgeInsets.all(16),
                      radius: 18,
                      shadow: SL.cardShadow,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.build_circle_rounded, size: 18, color: SL.teal),
                              const SizedBox(width: 8),
                              Text("What's the issue?", style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (var i = 0; i < _issues.length; i++)
                                SLPill(
                                  _issues[i],
                                  selected: i == _issue,
                                  onTap: () => setState(() => _issue = i),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Describe Issue Text Area Section
                    SLCard(
                      padding: const EdgeInsets.all(16),
                      radius: 18,
                      shadow: SL.cardShadow,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.edit_note_rounded, size: 20, color: SL.teal),
                              const SizedBox(width: 8),
                              Text('Describe the issue', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SLTextField(
                            controller: _description,
                            hint: 'Describe what needs doing so the pro can prepare the right tools…',
                            maxLines: 4,
                            validator: (v) => Validators.minLength(v, 10, 'Description'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Privacy Assurance Banner
                    SLBanner(
                      'Your address is kept private and only shared after the pro accepts your request.',
                      bold: '🔒 Address Privacy Protected.',
                      icon: Icons.shield_outlined,
                      green: true,
                    ),
                    const SizedBox(height: 22),

                    // Review Booking Button
                    SLPrimaryButton('Review Booking →', onTap: _review),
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

/// Shared 3-segment progress bar for the booking flow.
class _BookingProgress extends StatelessWidget {
  const _BookingProgress({required this.step});
  final int step;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 1; i <= 3; i++) ...[
          if (i > 1) const SizedBox(width: 6),
          Expanded(
            child: Container(
              height: 4,
              decoration: BoxDecoration(
                color: i <= step ? Colors.white : Colors.white.withValues(alpha: .25),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
