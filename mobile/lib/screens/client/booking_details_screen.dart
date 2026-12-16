import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../services/location_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../widgets/booking_flow.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// 04b — Booking · Job Details. Step 2 of 3: a 4-section progressive
/// accordion (Address → Issue → Access notes → Photos & description).
/// Address, issue type and description are written into the booking draft.
class BookingDetailsScreen extends StatefulWidget {
  const BookingDetailsScreen({super.key});

  @override
  State<BookingDetailsScreen> createState() => _BookingDetailsScreenState();
}

class _BookingDetailsScreenState extends State<BookingDetailsScreen> {
  static const _accessNoteOptions = [
    (Icons.pets_rounded, 'Pet in home'),
    (Icons.vpn_key_rounded, 'Gate code'),
    (Icons.local_parking_rounded, 'Parking info'),
    (Icons.phone_in_talk_rounded, 'Call on arrival'),
  ];

  late final TextEditingController _addressCtl;
  late final TextEditingController _issueCtl;
  late final TextEditingController _accessDetailCtl;
  late final TextEditingController _descriptionCtl;
  late final FocusNode _addressFocusNode;
  late final List<Uint8List> _photos;
  bool _locating = false;

  /// 1-4: which accordion section is expanded (0 = all collapsed).
  int _activeSection = 1;
  /// Highest section user has unlocked (1 to 4).
  int _maxUnlockedSection = 1;
  bool _isSection4Confirmed = false;
  bool _addressError = false;
  bool _issueError = false;
  // Set when Confirm/Review is tapped, so an empty description shows the red counter + hint.
  bool _descTried = false;

  // Section-3 "access notes" — presentational/local only.
  final Set<String> _selectedAccessNotes = {};

  bool get _isAddressValid => _addressCtl.text.trim().length >= 5;
  bool get _isIssueValid =>
      _issueCtl.text.trim().length >= 3 && _issueCtl.text.trim().length <= 60;
  bool get _isDescriptionValid =>
      _descriptionCtl.text.trim().length >= 10 &&
      _descriptionCtl.text.trim().length <= 500;

  int get _completedCount {
    var count = 0;
    if (_isAddressValid && _maxUnlockedSection >= 2) count++;
    if (_isIssueValid && _maxUnlockedSection >= 3) count++;
    if (_maxUnlockedSection >= 4) count++;
    if (_isSection4Confirmed && _isDescriptionValid) count++;
    return count;
  }

  void _onFieldChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    final draft = context.read<BookingController>().draft;
    _photos = draft.photos;
    _addressCtl = TextEditingController(
        text: draft.address.isEmpty ? '' : draft.address);
    _issueCtl = TextEditingController(
        text: draft.issueType.isEmpty ? '' : draft.issueType);
    _accessDetailCtl = TextEditingController();
    _descriptionCtl = TextEditingController(
      text: draft.description.isEmpty ? '' : draft.description,
    );
    _addressFocusNode = FocusNode();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<AddressController>().ensureLoaded();
    });

    if (draft.description.isNotEmpty && draft.description.length >= 10) {
      _isSection4Confirmed = true;
      _maxUnlockedSection = 4;
    } else if (draft.address.isNotEmpty) {
      // The issue type is pre-filled from the service title, so it is never counted as confirmed by itself.
      _maxUnlockedSection = 2;
    }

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
    _accessDetailCtl.dispose();
    _descriptionCtl.dispose();
    _addressFocusNode.dispose();
    super.dispose();
  }

  Future<void> _getLiveLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    try {
      final loc = await LocationService.getCurrentLocation();
      if (loc != null && mounted) {
        setState(() {
          _addressCtl.text = loc;
          _addressError = false;
        });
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

  SLAccordionState _stateFor(int index) {
    if (index == _activeSection) return SLAccordionState.active;
    if (index == 4) {
      return _isSection4Confirmed ? SLAccordionState.done : SLAccordionState.locked;
    }
    // Done = confirmed. The section equal to _maxUnlockedSection is unlocked but not confirmed yet.
    if (index < _maxUnlockedSection) return SLAccordionState.done;
    return SLAccordionState.locked;
  }

  // ---- Per-section confirm / advance ----

  void _confirmAddress() {
    final v = _addressCtl.text.trim();
    if (v.isEmpty || v.length < 5) {
      setState(() => _addressError = true);
      slSnack(context, 'Enter a valid address (at least 5 characters)', icon: Icons.error_outline);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _addressError = false;
      if (_isSection4Confirmed) {
        _activeSection = 0;
      } else if (_maxUnlockedSection >= 4) {
        _activeSection = 4;
      } else {
        if (_maxUnlockedSection < 2) _maxUnlockedSection = 2;
        _activeSection = 2;
      }
    });
  }

  void _confirmIssue() {
    final v = _issueCtl.text.trim();
    if (v.isEmpty || v.length < 3) {
      setState(() => _issueError = true);
      slSnack(context, 'Enter a valid issue title (at least 3 characters)', icon: Icons.error_outline);
      return;
    }
    if (v.length > 60) {
      slSnack(context, 'Issue title cannot exceed 60 characters', icon: Icons.error_outline);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _issueError = false;
      if (_isSection4Confirmed) {
        _activeSection = 0;
      } else if (_maxUnlockedSection >= 4) {
        _activeSection = 4;
      } else {
        if (_maxUnlockedSection < 3) _maxUnlockedSection = 3;
        _activeSection = 3;
      }
    });
  }

  void _confirmAccessNotes() {
    FocusScope.of(context).unfocus();
    setState(() {
      if (_isSection4Confirmed) {
        _activeSection = 0;
      } else {
        _maxUnlockedSection = 4;
        _activeSection = 4;
      }
    });
  }

  void _confirmSection4() {
    final desc = _descriptionCtl.text.trim();
    if (desc.length < 10 || desc.length > 500) {
      setState(() => _descTried = true);
      slSnack(
          context,
          desc.length > 500
              ? 'Description cannot exceed 500 characters'
              : 'Description must be at least 10 characters',
          icon: Icons.error_outline);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _isSection4Confirmed = true;
      _maxUnlockedSection = 4;
      _activeSection = 0;
    });
  }

  Future<void> _review() async {
    final desc = _descriptionCtl.text.trim();
    if (desc.isEmpty || desc.length < 10) {
      slSnack(context, 'Description must be at least 10 characters', icon: Icons.error_outline);
      return;
    }
    if (desc.length > 500) {
      slSnack(context, 'Description cannot exceed 500 characters', icon: Icons.error_outline);
      return;
    }
    context.read<BookingController>().update((d) {
      d.address = _addressCtl.text.trim();
      d.issueType = _issueCtl.text.trim().isEmpty ? 'General Service' : _issueCtl.text.trim();
      d.description = desc;
      d.accessNotes = (_selectedAccessNotes.isEmpty && _accessDetailCtl.text.trim().isEmpty)
          ? ''
          : _accessNotesSummary;
      d.photos.clear();
      d.photos.addAll(_photos);
    });
    FocusScope.of(context).unfocus();
    final result = await Navigator.pushNamed<dynamic>(context, Routes.bookingConfirm);
    if (result is int && mounted) {
      if (result == 0) {
        // Go back to Step 1 (BookingTimeScreen)
        Navigator.pop(context);
      } else if (result >= 1 && result <= 4) {
        setState(() {
          _maxUnlockedSection = 4;
          _activeSection = result;
        });
      }
    }
  }

  // ---- Section content builders ----

  Widget _gpsPill() => GestureDetector(
        onTap: _getLiveLocation,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: const Color(0xFFE0F2F1),
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: const Color(0xFF80CBC4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _locating
                  ? const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 2, color: SL.tealDeep),
                    )
                  : const Icon(Icons.my_location_rounded, size: 13, color: SL.tealDeep),
              const SizedBox(width: 5),
              Text(_locating ? 'Locating…' : 'Use live location',
                  style: SL.sora(11, weight: FontWeight.w800, color: SL.tealDeep)),
            ],
          ),
        ),
      );

  Widget _addressChip({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE0F2F1) : SL.bgSubtle,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: selected ? SL.teal : SL.border, width: selected ? 1.4 : 1),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: selected ? SL.tealDeep : SL.muted),
            const SizedBox(width: 5),
            Text(label,
                style: SL.sora(11.5,
                    weight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? SL.tealDeep : SL.ink)),
          ],
        ),
      ),
    );
  }

  Widget _sectionConfirmButton(String label, VoidCallback onTap) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SL.rBtn),
        child: Ink(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 13),
          decoration: BoxDecoration(
            gradient: SL.tealButtonGradient,
            borderRadius: BorderRadius.circular(SL.rBtn),
            boxShadow: SL.ctaShadow,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: SL.sora(13, weight: FontWeight.w700, color: Colors.white)),
              const SizedBox(width: 6),
              const Icon(Icons.arrow_forward_rounded, size: 15, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }

  Widget _addressSectionContent(List<SavedAddress> savedAddresses) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Align(alignment: Alignment.centerRight, child: _gpsPill()),
        const SizedBox(height: 10),
        if (savedAddresses.isNotEmpty) ...[
          Text('Quick select saved address:',
              style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.muted)),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final a in savedAddresses) ...[
                  _addressChip(
                    icon: a.kind == AddressKind.home
                        ? Icons.home_rounded
                        : (a.kind == AddressKind.work ? Icons.work_rounded : Icons.place_rounded),
                    label: a.label,
                    selected: _addressCtl.text.trim() == a.line.trim(),
                    onTap: () => setState(() {
                      _addressCtl.text = a.line;
                      _addressError = false;
                    }),
                  ),
                  const SizedBox(width: 8),
                ],
                _addressChip(
                  icon: Icons.add_rounded,
                  label: 'Add new',
                  selected: false,
                  onTap: () {
                    setState(() {
                      _addressCtl.clear();
                      _addressError = false;
                    });
                    _addressFocusNode.requestFocus();
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        SLTextField(
          controller: _addressCtl,
          focusNode: _addressFocusNode,
          icon: Icons.location_on_outlined,
          hint: 'Street, city, ZIP',
          hasError: _addressError,
          onChanged: (_) {
            if (_addressError) setState(() => _addressError = false);
          },
        ),
        const SizedBox(height: 12),
        _sectionConfirmButton('Confirm Address', _confirmAddress),
      ],
    );
  }

  List<String> _getSuggestionsForTrade(String trade) {
    final t = trade.toLowerCase();
    if (t.contains('electr')) {
      return const [
        'Circuit Breaker Tripping',
        'Outlet Not Working',
        'Light Fixture Install',
        'Ceiling Fan Issue',
        'Wiring Inspection',
      ];
    }
    if (t.contains('plumb')) {
      return const [
        'Leaking Pipe / Faucet',
        'Clogged Drain',
        'Running Toilet',
        'Water Heater Issue',
        'Garbage Disposal',
      ];
    }
    if (t.contains('clean')) {
      return const [
        'Deep Home Clean',
        'Move-in / Move-out',
        'Kitchen & Bathroom',
        'Window Cleaning',
        'Carpet Stain Removal',
      ];
    }
    if (t.contains('handy') || t.contains('carpenter') || t.contains('assembl')) {
      return const [
        'Furniture Assembly',
        'TV Wall Mounting',
        'Door & Lock Repair',
        'Drywall Patching',
        'Shelf Installation',
      ];
    }
    if (t.contains('paint')) {
      return const [
        'Interior Room Painting',
        'Wall Touch-up',
        'Trim & Molding',
        'Ceiling Painting',
        'Cabinet Refinishing',
      ];
    }
    if (t.contains('hvac') || t.contains('air') || t.contains('heat')) {
      return const [
        'AC Not Cooling',
        'Heater Not Working',
        'Thermostat Fault',
        'Filter Replacement',
        'Duct Inspection',
      ];
    }
    return const [
      'Repair / Fix Issue',
      'New Installation',
      'Troubleshooting Fault',
      'General Maintenance',
      'Emergency Repair',
    ];
  }

  Widget _issueSectionContent(String trade) {
    final suggestions = _getSuggestionsForTrade(trade);
    final len = _issueCtl.text.trim().length;
    final hasTyped = len > 0;
    final over = len > 60;
    // Only show error colour once user has started typing
    final counterColor = over
        ? SL.redDark
        : (hasTyped && len >= 3 ? SL.tealDeep : SL.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text('What problem are you experiencing?',
                  style: SL.manrope(11.5, color: SL.muted)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: over ? SL.redBg : const Color(0xFFEEF7F6),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: over ? SL.redBorder : const Color(0xFFB2DDD9)),
              ),
              child: Text('$len / 60',
                  style: SL.manrope(10.5, weight: FontWeight.w800, color: counterColor)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SLTextField(
          controller: _issueCtl,
          icon: Icons.construction_rounded,
          hint: 'e.g. Leaking kitchen faucet, sparking outlet, running toilet…',
          hasError: _issueError,
          onChanged: (_) {
            if (_issueError) setState(() => _issueError = false);
          },
        ),
        const SizedBox(height: 12),
        // Quick-fill hint chips
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: suggestions.map((suggestion) {
            final isSelected = _issueCtl.text.trim() == suggestion;
            return GestureDetector(
              onTap: () => setState(() => _issueCtl.text = suggestion),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFFDEF5F3) : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isSelected ? SL.teal : SL.border,
                    width: isSelected ? 1.5 : 1,
                  ),
                  boxShadow: isSelected ? null : SL.cardShadow,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isSelected ? Icons.check_circle_rounded : Icons.lightbulb_outline_rounded,
                      size: 13,
                      color: isSelected ? SL.tealDeep : SL.muted,
                    ),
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
        const SizedBox(height: 14),
        _sectionConfirmButton('Confirm issue', _confirmIssue),
      ],
    );
  }

  Widget _accessNotesSectionContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Optional — lets the pro arrive fully prepared.',
            style: SL.manrope(11.5, color: SL.muted)),
        const SizedBox(height: 12),
        // 2-column grid of toggleable access note tiles
        LayoutBuilder(
          builder: (context, constraints) {
            final tileW = (constraints.maxWidth - 10) / 2;
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _accessNoteOptions.map((opt) {
                final icon = opt.$1;
                final label = opt.$2;
                final selected = _selectedAccessNotes.contains(label);
                return GestureDetector(
                  onTap: () => setState(() {
                    selected
                        ? _selectedAccessNotes.remove(label)
                        : _selectedAccessNotes.add(label);
                  }),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: tileW,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: selected ? const Color(0xFFDEF5F3) : Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected ? SL.teal : SL.border,
                        width: selected ? 1.5 : 1,
                      ),
                      boxShadow: SL.cardShadow,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: selected
                                ? SL.teal.withValues(alpha: .12)
                                : const Color(0xFFF0F4F4),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(icon, size: 15,
                              color: selected ? SL.tealDeep : SL.muted),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(label,
                              style: SL.sora(11,
                                  weight: selected
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: selected ? SL.tealDeep : SL.body)),
                        ),
                        if (selected)
                          const Icon(Icons.check_circle_rounded,
                              size: 14, color: SL.teal),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 14),
        SLTextField(
          controller: _accessDetailCtl,
          icon: Icons.sticky_note_2_outlined,
          hint: 'Any other details for the pro? (optional)',
          maxLines: 3,
          minLines: 2,
        ),
        const SizedBox(height: 14),
        _sectionConfirmButton('Save & continue', _confirmAccessNotes),
      ],
    );
  }

  Widget _photosAndDescriptionContent() {
    final descLen = _descriptionCtl.text.length;
    final hasTyped = descLen > 0;
    // Only show error state once user has started typing
    final descErr = (hasTyped || _descTried) && (descLen < 10 || descLen > 500);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ── Photos row ──
        Row(
          children: [
            const Icon(Icons.photo_library_outlined, size: 16, color: SL.teal),
            const SizedBox(width: 6),
            Text('Problem photos',
                style: SL.sora(12.5, weight: FontWeight.w700, color: SL.ink)),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFEEF7F6),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFB2DDD9)),
              ),
              child: Text(
                '${_photos.length} / 3',
                style: SL.manrope(10.5, weight: FontWeight.w800, color: SL.tealDeep),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text('Optional — helps the pro arrive ready.',
            style: SL.manrope(11, color: SL.muted)),
        const SizedBox(height: 10),
        // Responsive 3-column photo grid
        LayoutBuilder(
          builder: (context, constraints) {
            final slotW = (constraints.maxWidth - 16) / 3;
            final slotH = slotW * 0.62;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final photo in _photos)
                  SizedBox(
                    width: slotW,
                    height: slotH,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.memory(photo,
                              width: slotW, height: slotH, fit: BoxFit.cover),
                        ),
                        Positioned(
                          top: -6,
                          right: -6,
                          child: GestureDetector(
                            onTap: () => setState(() => _photos.remove(photo)),
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: const BoxDecoration(
                                  color: SL.navy, shape: BoxShape.circle),
                              child: const Icon(Icons.close_rounded,
                                  size: 13, color: Colors.white),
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
                      width: slotW,
                      height: slotH,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4FAFA),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: const Color(0xFFB2DDD9), width: 1.5),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: SL.teal.withValues(alpha: .12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.add_photo_alternate_outlined,
                                size: 17, color: SL.tealDeep),
                          ),
                          const SizedBox(height: 5),
                          Text('Add photo',
                              style: SL.sora(9.5,
                                  weight: FontWeight.w700, color: SL.tealDeep)),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        // ── Description ──
        Row(
          children: [
            const Icon(Icons.edit_note_rounded, size: 16, color: SL.teal),
            const SizedBox(width: 6),
            Text('Describe the issue',
                style: SL.sora(12.5, weight: FontWeight.w700, color: SL.ink)),
            const SizedBox(width: 6),
            Text('Required', style: SL.manrope(11, weight: FontWeight.w700, color: SL.red)),
            const Spacer(),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: descErr ? SL.redBg : const Color(0xFFEEF7F6),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                    color: descErr ? SL.redBorder : const Color(0xFFB2DDD9)),
              ),
              child: Text(
                '$descLen / 500',
                style: SL.manrope(10.5,
                    weight: FontWeight.w800,
                    color: descErr ? SL.red : SL.tealDeep),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SLTextField(
          controller: _descriptionCtl,
          hint:
              'Describe what needs doing — what\'s broken, when it started, any relevant details…',
          maxLines: 5,
          minLines: 4,
        ),
        if (descErr) ...[
          const SizedBox(height: 6),
          Text(
              descLen > 500
                  ? 'Keep it under 500 characters.'
                  : 'Required: describe the issue in at least 10 characters.',
              style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.red)),
        ],
        const SizedBox(height: 18),
        _sectionConfirmButton('Confirm details', _confirmSection4),
      ],
    );
  }

  String get _descriptionSummary {
    final desc = _descriptionCtl.text.trim();
    if (desc.isEmpty) return 'Photos & description added';
    if (_photos.isNotEmpty) {
      return '$desc (${_photos.length} photo${_photos.length > 1 ? 's' : ''})';
    }
    return desc;
  }

  String get _accessNotesSummary {
    final detail = _accessDetailCtl.text.trim();
    if (_selectedAccessNotes.isEmpty && detail.isEmpty) return 'No special notes';
    final parts = <String>[
      if (_selectedAccessNotes.isNotEmpty) _selectedAccessNotes.join(', '),
      if (detail.isNotEmpty) detail,
    ];
    return parts.join(' — ');
  }

  @override
  Widget build(BuildContext context) {
    final savedAddresses = context.watch<AddressController>().addresses;
    final draft = context.watch<BookingController>().draft;
    final proFirstName = (draft.pro?.name ?? 'your pro').split(' ').first;

    final isAllCompleted =
        _isAddressValid && _isIssueValid && _isDescriptionValid && _isSection4Confirmed;
    final doneCount = isAllCompleted ? 4 : _completedCount;

    final summary = isAllCompleted
        ? '${draft.dateLabel} · ${formatBookingTimeInZone(draft.timeLabel, draft.timeZone)} · ${_issueCtl.text.trim()}'
        : '$doneCount of 4 sections confirmed · Confirm all to review';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.paperBg,
        body: Column(
          children: [
            SLFlowHeader(
              title: 'Job details',
              subtitle: 'Step 2 of 3 · $doneCount of 4 done',
              totalSteps: 3,
              currentStep: 2,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
                children: [
                  SLAccordionSection(
                    state: _stateFor(1),
                    index: 1,
                    title: 'Service address',
                    doneLabel: 'Address',
                    doneValue: _addressCtl.text.trim(),
                    onEdit: () => setState(() => _activeSection = 1),
                    onLockedTap: _maxUnlockedSection >= 1 ? () => setState(() => _activeSection = 1) : null,
                    child: _addressSectionContent(savedAddresses),
                  ),
                  const SizedBox(height: 12),
                  SLAccordionSection(
                    state: _stateFor(2),
                    index: 2,
                    title: "What's the issue?",
                    doneLabel: 'Issue',
                    doneValue: _issueCtl.text.trim(),
                    onEdit: () => setState(() => _activeSection = 2),
                    onLockedTap: _maxUnlockedSection >= 2 ? () => setState(() => _activeSection = 2) : null,
                    child: _issueSectionContent(draft.pro?.trade ?? ''),
                  ),
                  const SizedBox(height: 12),
                  SLAccordionSection(
                    state: _stateFor(3),
                    index: 3,
                    title: 'Anything $proFirstName should know?',
                    doneLabel: 'Access notes',
                    doneValue: _accessNotesSummary,
                    onEdit: () => setState(() => _activeSection = 3),
                    onLockedTap: _maxUnlockedSection >= 3 ? () => setState(() => _activeSection = 3) : null,
                    child: _accessNotesSectionContent(),
                  ),
                  const SizedBox(height: 12),
                  SLAccordionSection(
                    state: _stateFor(4),
                    index: 4,
                    title: 'Photos & description',
                    doneLabel: 'Details',
                    doneValue: _descriptionSummary,
                    onEdit: () => setState(() => _activeSection = 4),
                    onLockedTap: _maxUnlockedSection >= 4 ? () => setState(() => _activeSection = 4) : null,
                    child: _photosAndDescriptionContent(),
                  ),
                  const SizedBox(height: 16),
                  SLBanner(
                    'Your address is kept private and only shared after the pro accepts your request.',
                    bold: 'Address Privacy Protected.',
                    icon: Icons.shield_outlined,
                    green: true,
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SLStickyContinueBar(
          summary: summary,
          // The bar draws its own arrow icon; a "→" in the label made it appear twice.
          ctaLabel: 'Review booking',
          onTap: isAllCompleted ? _review : null,
        ),
      ),
    );
  }
}
