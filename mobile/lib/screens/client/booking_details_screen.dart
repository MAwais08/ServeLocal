import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../services/location_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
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
  static const _issueSuggestions = [
    'Leak Repair',
    'Drain Cleaning',
    'Water Heater',
    'Pipe Install',
    'Emergency Repair',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _addressCtl;
  late final TextEditingController _issueCtl;
  late final TextEditingController _descriptionCtl;
  late final List<Uint8List> _photos;
  bool _locating = false;

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    final draft = context.read<BookingController>().draft;
    _photos = draft.photos;
    _addressCtl = TextEditingController(
        text: draft.address.isEmpty ? '142 Market St, San Francisco' : draft.address);
    _issueCtl = TextEditingController(
        text: draft.issueType.isEmpty ? 'Leak Repair' : draft.issueType);
    _descriptionCtl = TextEditingController(
      text: draft.description.isEmpty
          ? 'Leaky pipe under the kitchen sink — dripping constantly into the cabinet. Started yesterday. Need it fixed ASAP before it warps the wood.'
          : draft.description,
    );

    _addressCtl.addListener(_onFieldChanged);
    _issueCtl.addListener(_onFieldChanged);
    _descriptionCtl.addListener(_onFieldChanged);
  }

  @override
  void dispose() {
    _addressCtl.removeListener(_onFieldChanged);
    _issueCtl.removeListener(_onFieldChanged);
    _descriptionCtl.removeListener(_onFieldChanged);
    _addressCtl.dispose();
    _issueCtl.dispose();
    _descriptionCtl.dispose();
    super.dispose();
  }

  Future<void> _getLiveLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final loc = await LocationService.getCurrentLocation();
      if (loc != null && mounted) {
        setState(() => _addressCtl.text = loc);
        slSnack(context, 'Location updated: $loc', icon: Icons.my_location_rounded);
      }
    } catch (_) {
      if (mounted) {
        slSnack(context, 'Could not fetch location', icon: Icons.location_off_rounded);
      }
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  void _review() {
    if (!_formKey.currentState!.validate()) return;
    context.read<BookingController>().update((d) {
      d.address = _addressCtl.text.trim();
      d.issueType = _issueCtl.text.trim().isEmpty ? 'General Service' : _issueCtl.text.trim();
      d.description = _descriptionCtl.text.trim();
    });
    FocusScope.of(context).unfocus();
    Navigator.pushNamed(context, Routes.bookingConfirm);
  }

  @override
  Widget build(BuildContext context) {
    final savedAddresses = context.watch<AddressController>().addresses;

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
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
                  children: [
                    // SECTION 1: SERVICE ADDRESS (Matches Signup & Saved Addresses format + Live Location GPS)
                    SLCard(
                      padding: const EdgeInsets.all(16),
                      radius: 18,
                      shadow: SL.cardShadow,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.location_on_rounded, size: 18, color: SL.teal),
                                  const SizedBox(width: 8),
                                  Text('Service Address',
                                      style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                                ],
                              ),
                              // Live GPS Location button (Matches Signup & Preferences)
                              GestureDetector(
                                onTap: _getLiveLocation,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE0F2F1),
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(color: const Color(0xFF80CBC4)),
                                  ),
                                  child: Row(
                                    children: [
                                      _locating
                                          ? const SizedBox(
                                              width: 12,
                                              height: 12,
                                              child: CircularProgressIndicator(
                                                  strokeWidth: 2, color: SL.tealDeep),
                                            )
                                          : const Icon(Icons.my_location_rounded, size: 13, color: SL.tealDeep),
                                      const SizedBox(width: 5),
                                      Text(_locating ? 'Locating…' : 'Use live location',
                                          style: SL.sora(11, weight: FontWeight.w800, color: SL.tealDeep)),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (savedAddresses.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text('Quick Select Saved Address:',
                                style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.muted)),
                            const SizedBox(height: 6),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: savedAddresses.map((a) {
                                  final isSelected = _addressCtl.text.contains(a.line) ||
                                      _addressCtl.text == a.line;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: GestureDetector(
                                      onTap: () => setState(() => _addressCtl.text = a.line),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: isSelected ? const Color(0xFFE0F2F1) : SL.bgSubtle,
                                          borderRadius: BorderRadius.circular(99),
                                          border: Border.all(
                                            color: isSelected ? SL.teal : SL.border,
                                            width: isSelected ? 1.4 : 1,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              a.kind == AddressKind.home
                                                  ? Icons.home_rounded
                                                  : Icons.work_rounded,
                                              size: 13,
                                              color: isSelected ? SL.tealDeep : SL.muted,
                                            ),
                                            const SizedBox(width: 5),
                                            Text(a.label,
                                                style: SL.sora(11.5,
                                                    weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                                    color: isSelected ? SL.tealDeep : SL.ink)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          SLTextField(
                            controller: _addressCtl,
                            icon: Icons.location_on_outlined,
                            hint: 'Enter service address (e.g. 142 Market St, SF)',
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Service address is required';
                              if (v.trim().length < 5) return 'Address must be at least 5 characters';
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // SECTION 2: WHAT'S THE ISSUE (Custom Input Field + Quick Hint Suggestions)
                    SLCard(
                      padding: const EdgeInsets.all(16),
                      radius: 18,
                      shadow: SL.cardShadow,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.build_circle_rounded, size: 18, color: SL.teal),
                                  const SizedBox(width: 8),
                                  Text("What's the issue?",
                                      style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                                ],
                              ),
                              Text(
                                '${_issueCtl.text.length}/60 chars',
                                style: SL.manrope(11.5,
                                    weight: FontWeight.w600,
                                    color: _issueCtl.text.length > 60 || (_issueCtl.text.isNotEmpty && _issueCtl.text.trim().length < 3)
                                        ? SL.redDark
                                        : _issueCtl.text.trim().length >= 3
                                            ? SL.tealDeep
                                            : SL.muted),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('Type custom issue below or tap a common hint suggestion to auto-fill:',
                              style: SL.manrope(11.5, color: SL.muted)),
                          const SizedBox(height: 12),

                          // Custom Issue Input Field
                          SLTextField(
                            controller: _issueCtl,
                            icon: Icons.construction_rounded,
                            hint: 'Type issue title (e.g. Leaky faucet, Water heater fault)...',
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Issue title is required';
                              if (v.trim().length < 3) return 'Issue title must be at least 3 characters';
                              if (v.trim().length > 60) return 'Issue title cannot exceed 60 characters';
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),

                          // Common Suggestion Chips (Hint Fill)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _issueSuggestions.map((suggestion) {
                              final isSelected = _issueCtl.text.trim() == suggestion;
                              return GestureDetector(
                                onTap: () => setState(() => _issueCtl.text = suggestion),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: isSelected ? const Color(0xFFE0F2F1) : SL.bgSubtle,
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(
                                      color: isSelected ? SL.teal : SL.border,
                                      width: isSelected ? 1.4 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text('💡', style: TextStyle(fontSize: 12)),
                                      const SizedBox(width: 5),
                                      Text(suggestion,
                                          style: SL.sora(11.5,
                                              weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                              color: isSelected ? SL.tealDeep : SL.body)),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // SECTION 3: PROBLEM PHOTOS (Optional)
                    SLCard(
                      padding: const EdgeInsets.all(16),
                      radius: 18,
                      shadow: SL.cardShadow,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.add_a_photo_rounded, size: 18, color: SL.teal),
                                  const SizedBox(width: 8),
                                  Text('Problem Photos (Optional)',
                                      style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: SL.bgSubtle,
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(color: SL.border),
                                ),
                                child: Text(
                                  '${_photos.length}/3 Photos',
                                  style: SL.sora(11, weight: FontWeight.w700, color: SL.muted),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final photo in _photos)
                                SizedBox(
                                  width: 96,
                                  height: 54,
                                  child: Stack(
                                    clipBehavior: Clip.none,
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Image.memory(photo, width: 96, height: 54, fit: BoxFit.cover),
                                      ),
                                      Positioned(
                                        top: -6,
                                        right: -6,
                                        child: GestureDetector(
                                          onTap: () => setState(() => _photos.remove(photo)),
                                          child: Container(
                                            width: 20,
                                            height: 20,
                                            decoration:
                                                const BoxDecoration(color: SL.navy, shape: BoxShape.circle),
                                            child: const Icon(Icons.close_rounded, size: 12, color: Colors.white),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              if (_photos.length < 3)
                                GestureDetector(
                                  onTap: () async {
                                    final bytes = await pickImageBytes(context);
                                    if (bytes != null) setState(() => _photos.add(bytes));
                                  },
                                  child: Container(
                                    width: 96,
                                    height: 54,
                                    decoration: BoxDecoration(
                                      color: SL.bgSubtle,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: SL.border, width: 1.5),
                                    ),
                                    child: Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            const Icon(Icons.add_rounded, size: 15, color: SL.teal),
                                            const SizedBox(width: 3),
                                            Text('Add Photo',
                                                style: SL.sora(10.5, weight: FontWeight.w800, color: SL.tealDeep)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // SECTION 4: DESCRIBE THE ISSUE
                    SLCard(
                      padding: const EdgeInsets.all(16),
                      radius: 18,
                      shadow: SL.cardShadow,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.edit_note_rounded, size: 20, color: SL.teal),
                                  const SizedBox(width: 8),
                                  Text('Describe the issue',
                                      style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                                ],
                              ),
                              Builder(
                                builder: (_) {
                                  final descLen = _descriptionCtl.text.length;
                                  final descErr = descLen < 10 || descLen > 500;
                                  return Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: descErr ? SL.redBg : SL.bgSubtle,
                                      borderRadius: BorderRadius.circular(99),
                                      border: Border.all(color: descErr ? SL.redBorder : SL.border),
                                    ),
                                    child: Text(
                                      '$descLen/500 chars',
                                      style: SL.sora(11, weight: FontWeight.w700, color: descErr ? SL.red : SL.muted),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          SLTextField(
                            controller: _descriptionCtl,
                            hint: 'Describe what needs doing so the pro can prepare the right tools…',
                            maxLines: 4,
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) return 'Description is required';
                              if (v.trim().length < 10) return 'Description must be at least 10 characters';
                              if (v.trim().length > 500) return 'Description cannot exceed 500 characters';
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Privacy Assurance Banner
                    SLBanner(
                      'Your address is kept private and only shared after the pro accepts your request.',
                      bold: 'Address Privacy Protected.',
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
