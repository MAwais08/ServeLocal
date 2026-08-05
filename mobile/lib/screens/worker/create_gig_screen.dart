import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../widgets/common.dart';
import '../../widgets/gig_photo_card.dart';
import '../../widgets/sl_text_field.dart';

/// Worker — Create or Edit Service Gig Screen with 4 Step-Wise Sections & Strict Validation.
class CreateGigScreen extends StatefulWidget {
  const CreateGigScreen({super.key});

  @override
  State<CreateGigScreen> createState() => _CreateGigScreenState();
}

class _CreateGigScreenState extends State<CreateGigScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titleCtl;
  late TextEditingController _priceCtl;
  late TextEditingController _descCtl;
  late TextEditingController _bulletCtl;

  // ignore: prefer_final_fields
  int _currentStep = 0;

  String _category = 'Plumbing';
  String _priceType = 'Flat Rate';
  String _turnaround = '< 2 hrs';
  List<String> _points = [];
  List<Uint8List> _photos = [];
  bool _isSaving = false;
  bool _initialized = false;
  ServiceGig? _existingGig;

  static const List<String> _stepTitles = [
    'Category & Title',
    'Pricing & Turnaround',
    'Description & Checklist',
    'Photos & Portfolio',
  ];

  static const List<({String name, IconData icon})> _categoryDetails = [
    (name: 'Plumbing', icon: Icons.water_drop_rounded),
    (name: 'Electrical', icon: Icons.bolt_rounded),
    (name: 'Appliance Repair', icon: Icons.home_repair_service_rounded),
    (name: 'Cleaning', icon: Icons.cleaning_services_rounded),
    (name: 'HVAC', icon: Icons.ac_unit_rounded),
    (name: 'Lawn Care', icon: Icons.grass_rounded),
    (name: 'Carpentry', icon: Icons.carpenter_rounded),
    (name: 'Painting', icon: Icons.format_paint_rounded),
  ];

  static const List<({String type, IconData icon, String description})> _priceTypeDetails = [
    (
      type: 'Flat Rate',
      icon: Icons.sell_rounded,
      description: 'Fixed total price for the entire job',
    ),
    (
      type: 'Visit Fee',
      icon: Icons.directions_car_rounded,
      description: 'Base fee for travel & diagnostic inspection',
    ),
    (
      type: 'Hourly',
      icon: Icons.schedule_rounded,
      description: 'Billed per hour of active service labor',
    ),
  ];

  static const List<String> _turnarounds = [
    '< 2 hrs',
    '2 - 4 hrs',
    'Same Day',
    '1 - 2 Days',
    '3 - 5 Days',
  ];

  @override
  void initState() {
    super.initState();
    _titleCtl = TextEditingController();
    _priceCtl = TextEditingController();
    _descCtl = TextEditingController();
    _bulletCtl = TextEditingController();

    _titleCtl.addListener(() => setState(() {}));
    _descCtl.addListener(() => setState(() {}));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is ServiceGig) {
        _existingGig = args;
        _category = args.category;
        _priceType = args.priceType;
        _turnaround = args.turnaround;
        _points = List.from(args.whatsIncluded);
        _photos = List.from(args.photos);
        _titleCtl.text = args.title;
        _priceCtl.text = args.price.replaceAll(RegExp(r'[^0-9]'), '');
        _descCtl.text = args.description;
      } else {
        _points = [
          'Complete diagnostic & inspection',
          'Standard labor & fittings included',
          '90-Day Workmanship Guarantee',
        ];
      }
      _initialized = true;
    }
  }

  @override
  void dispose() {
    _titleCtl.dispose();
    _priceCtl.dispose();
    _descCtl.dispose();
    _bulletCtl.dispose();
    super.dispose();
  }

  void _addPoint() {
    final text = _bulletCtl.text.trim();
    if (text.isEmpty) return;
    if (text.length < 3) {
      slSnack(context, 'Checklist item must be at least 3 characters', icon: Icons.info_outline);
      return;
    }
    setState(() {
      _points.add(text);
      _bulletCtl.clear();
    });
  }

  void _openRateTypePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      backgroundColor: Colors.white,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: SL.border,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text('Select Rate Type', style: SL.sora(17, weight: FontWeight.w800, color: SL.ink)),
                const SizedBox(height: 4),
                Text('Choose how clients will be charged for this service',
                    style: SL.manrope(12.5, color: SL.muted)),
                const SizedBox(height: 18),
                for (final pt in _priceTypeDetails) ...[
                  GestureDetector(
                    onTap: () {
                      setState(() => _priceType = pt.type);
                      Navigator.pop(ctx);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: _priceType == pt.type ? const Color(0xFFE0F2F1) : SL.bgSubtle,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: _priceType == pt.type ? SL.teal : SL.border,
                          width: _priceType == pt.type ? 1.6 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: _priceType == pt.type ? Colors.white : const Color(0xFFE0F2F1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(pt.icon,
                                size: 18, color: _priceType == pt.type ? SL.tealDeep : SL.teal),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(pt.type,
                                    style: SL.sora(13.5,
                                        weight: FontWeight.w800,
                                        color: _priceType == pt.type ? SL.tealDeep : SL.ink)),
                                const SizedBox(height: 2),
                                Text(pt.description,
                                    style: SL.manrope(12, color: SL.muted, height: 1.3)),
                              ],
                            ),
                          ),
                          if (_priceType == pt.type)
                            const Icon(Icons.check_circle_rounded, size: 20, color: SL.tealDeep),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  bool _validateCurrentStep() {
    switch (_currentStep) {
      case 0:
        final title = _titleCtl.text.trim();
        if (title.isEmpty) {
          slSnack(context, 'Gig title is required', icon: Icons.info_outline);
          return false;
        }
        if (title.length < 10) {
          slSnack(context, 'Title must be at least 10 characters', icon: Icons.info_outline);
          return false;
        }
        if (title.length > 80) {
          slSnack(context, 'Title cannot exceed 80 characters', icon: Icons.info_outline);
          return false;
        }
        return true;
      case 1:
        final priceStr = _priceCtl.text.trim();
        final numVal = int.tryParse(priceStr);
        if (priceStr.isEmpty || numVal == null || numVal <= 0) {
          slSnack(context, 'Please enter a valid starting price greater than \$0', icon: Icons.info_outline);
          return false;
        }
        return true;
      case 2:
        final desc = _descCtl.text.trim();
        if (desc.isEmpty) {
          slSnack(context, 'Description is required', icon: Icons.info_outline);
          return false;
        }
        if (desc.length < 20) {
          slSnack(context, 'Description must be at least 20 characters', icon: Icons.info_outline);
          return false;
        }
        if (desc.length > 500) {
          slSnack(context, 'Description cannot exceed 500 characters', icon: Icons.info_outline);
          return false;
        }
        return true;
      case 3:
        if (_photos.isEmpty) {
          slSnack(context, 'At least 1 photo is mandatory for your service gig', icon: Icons.image_not_supported_outlined);
          return false;
        }
        return true;
      default:
        return true;
    }
  }

  // ignore: unused_element
  void _nextStep() {
    if (!_validateCurrentStep()) return;
    if (_currentStep < 3) {
      setState(() => _currentStep++);
    }
  }

  // ignore: unused_element
  void _prevStep() {
    if (_currentStep > 0) {
      setState(() => _currentStep--);
    }
  }

  Future<void> _save() async {
    if (_isSaving) return;

    final title = _titleCtl.text.trim();
    if (title.isEmpty) {
      slSnack(context, 'Gig title is required', icon: Icons.info_outline);
      return;
    }
    if (title.length < 10) {
      slSnack(context, 'Title must be at least 10 characters', icon: Icons.info_outline);
      return;
    }
    if (title.length > 80) {
      slSnack(context, 'Title cannot exceed 80 characters', icon: Icons.info_outline);
      return;
    }

    final priceStr = _priceCtl.text.trim();
    final numVal = int.tryParse(priceStr);
    if (priceStr.isEmpty || numVal == null || numVal <= 0) {
      slSnack(context, 'Please enter a valid starting price greater than \$0', icon: Icons.info_outline);
      return;
    }

    final desc = _descCtl.text.trim();
    if (desc.isEmpty) {
      slSnack(context, 'Description is required', icon: Icons.info_outline);
      return;
    }
    if (desc.length < 20) {
      slSnack(context, 'Description must be at least 20 characters', icon: Icons.info_outline);
      return;
    }
    if (desc.length > 500) {
      slSnack(context, 'Description cannot exceed 500 characters', icon: Icons.info_outline);
      return;
    }

    if (_photos.isEmpty) {
      slSnack(context, 'At least 1 photo is mandatory for your service gig', icon: Icons.image_not_supported_outlined);
      return;
    }

    setState(() => _isSaving = true);

    final gigController = context.read<GigController>();
    final priceNum = double.tryParse(priceStr) ?? 0.0;

    try {
      final photoUrls = <String>[];
      for (final bytes in _photos) {
        photoUrls.add(await gigController.uploadPhoto(bytes));
      }

      if (_existingGig != null) {
        final updated = await gigController.updateGig(
          id: _existingGig!.id,
          title: title,
          categoryName: _category,
          price: priceNum,
          priceType: _priceType,
          turnaround: _turnaround,
          whatsIncluded: List.from(_points),
          description: desc.isEmpty ? 'Professional $_category service.' : desc,
          photoUrls: photoUrls,
        );
        updated.photos = List.from(_photos);

        if (mounted) {
          setState(() => _isSaving = false);
          slSnack(context, 'Gig "$title" updated successfully!');
          Navigator.pop(context, updated);
        }
      } else {
        final newGig = await gigController.createGig(
          categoryName: _category,
          title: title,
          description: desc.isEmpty ? 'Professional $_category service delivered with high quality.' : desc,
          price: priceNum,
          priceType: _priceType,
          turnaround: _turnaround,
          whatsIncluded: List.from(_points),
          photoUrls: photoUrls,
        );
        newGig.photos = List.from(_photos);

        if (mounted) {
          setState(() => _isSaving = false);
          slSnack(context, 'Gig "$title" published successfully!');
          Navigator.pop(context, newGig);
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        slSnack(context, 'Failed to save gig: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
            icon: Icons.error_outline);
      }
    }
  }

  Widget _buildProTipBanner({
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFE0F2F1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: SL.teal.withValues(alpha: .3), width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: SL.tealDeep),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: SL.sora(13, weight: FontWeight.w800, color: SL.tealDeep)),
                const SizedBox(height: 3),
                Text(message, style: SL.manrope(12, color: SL.body, height: 1.35)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStep1() {
    return SLCard(
      padding: const EdgeInsets.all(16),
      radius: 18,
      shadow: SL.cardShadow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(color: Color(0xFFE0F2F1), shape: BoxShape.circle),
                child: const Icon(Icons.category_rounded, size: 16, color: SL.tealDeep),
              ),
              const SizedBox(width: 8),
              Text('Step 1 · Category & Title',
                  style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
            ],
          ),
          const SizedBox(height: 12),
          Text('Select Category:', style: SL.manrope(12, weight: FontWeight.w700, color: SL.muted)),
          const SizedBox(height: 8),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 2.5,
            ),
            itemCount: _categoryDetails.length,
            itemBuilder: (context, index) {
              final cat = _categoryDetails[index];
              final isSelected = _category == cat.name;
              return GestureDetector(
                onTap: () => setState(() => _category = cat.name),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFFE0F2F1) : SL.bgSubtle,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? SL.teal : SL.border,
                      width: isSelected ? 1.6 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(cat.icon,
                          size: 16,
                          color: isSelected ? SL.tealDeep : SL.muted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          cat.name,
                          style: SL.sora(12.5,
                              weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                              color: isSelected ? SL.tealDeep : SL.ink),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (isSelected)
                        const Icon(Icons.check_circle_rounded,
                            size: 16, color: SL.tealDeep),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Gig Title', style: SL.sora(13.5, weight: FontWeight.w800, color: SL.ink)),
              Text('${_titleCtl.text.length}/80 chars',
                  style: SL.manrope(11.5,
                      weight: FontWeight.w600,
                      color: _titleCtl.text.length > 80
                          ? SL.redDark
                          : _titleCtl.text.length >= 10
                              ? SL.tealDeep
                              : SL.muted)),
            ],
          ),
          const SizedBox(height: 8),
          SLTextField(
            controller: _titleCtl,
            icon: Icons.title_rounded,
            hint: 'e.g. Emergency Pipe Leak & Burst Repair',
            textCapitalization: TextCapitalization.sentences,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Gig title is required';
              if (v.trim().length < 10) return 'Title must be at least 10 characters';
              if (v.trim().length > 80) return 'Title cannot exceed 80 characters';
              return null;
            },
          ),
          const SizedBox(height: 14),
          _buildProTipBanner(
            icon: Icons.lightbulb_outline_rounded,
            title: 'Pro Tip',
            message: 'Specific titles (e.g. "Emergency Pipe Leak & Burst Repair") get 3× more client bookings.',
          ),
        ],
      ),
    );
  }

  Widget _buildStep2() {
    final activeTypeDetail = _priceTypeDetails.firstWhere(
      (d) => d.type == _priceType,
      orElse: () => _priceTypeDetails.first,
    );
    final isFast = _turnaround == '< 2 hrs' || _turnaround == '2 - 4 hrs';
    final isSameDay = _turnaround == 'Same Day';

    return SLCard(
      padding: const EdgeInsets.all(16),
      radius: 18,
      shadow: SL.cardShadow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(color: Color(0xFFE0F2F1), shape: BoxShape.circle),
                child: const Icon(Icons.payments_rounded, size: 16, color: SL.tealDeep),
              ),
              const SizedBox(width: 8),
              Text('Step 2 · Pricing & Turnaround',
                  style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Starting Price',
                        style: SL.sora(13, weight: FontWeight.w800, color: SL.ink)),
                    const SizedBox(height: 8),
                    SLTextField(
                      controller: _priceCtl,
                      prefixText: r'$ ',
                      hint: '95',
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Required';
                        final numVal = int.tryParse(v.trim());
                        if (numVal == null || numVal <= 0) return 'Must be > \$0';
                        return null;
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Rate Type',
                        style: SL.sora(13, weight: FontWeight.w800, color: SL.ink)),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: _openRateTypePicker,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: SL.border, width: 1.4),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Icon(activeTypeDetail.icon, size: 15, color: SL.teal),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _priceType,
                                      style: SL.sora(12.5, weight: FontWeight.w800, color: SL.ink),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(Icons.keyboard_arrow_down_rounded, size: 19, color: SL.teal),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.bolt_rounded, size: 17, color: SL.teal),
              const SizedBox(width: 6),
              Text('Turnaround Guarantee',
                  style: SL.sora(13, weight: FontWeight.w800, color: SL.ink)),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _turnarounds.map((t) {
                final isSel = _turnaround == t;
                IconData icon;
                if (t == '< 2 hrs') {
                  icon = Icons.bolt_rounded;
                } else if (t == '2 - 4 hrs') {
                  icon = Icons.timer_outlined;
                } else if (t == 'Same Day') {
                  icon = Icons.today_rounded;
                } else if (t == '1 - 2 Days') {
                  icon = Icons.calendar_today_rounded;
                } else {
                  icon = Icons.date_range_rounded;
                }

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => setState(() => _turnaround = t),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: isSel ? const Color(0xFFE0F2F1) : SL.bgSubtle,
                        border: Border.all(
                          color: isSel ? SL.teal : SL.border,
                          width: isSel ? 1.6 : 1,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 15, color: isSel ? SL.tealDeep : SL.muted),
                          const SizedBox(width: 6),
                          Text(
                            t,
                            style: SL.sora(12.5,
                                weight: isSel ? FontWeight.w800 : FontWeight.w600,
                                color: isSel ? SL.tealDeep : SL.body),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),
          _buildProTipBanner(
            icon: isFast
                ? Icons.bolt_rounded
                : (isSameDay ? Icons.today_rounded : Icons.date_range_rounded),
            title: isFast
                ? 'Speed Badge Advantage'
                : (isSameDay ? 'Same Day Service' : 'Project Turnaround'),
            message: isFast
                ? 'Gigs with fast turnaround are highlighted with an active badge in client search results.'
                : (isSameDay
                    ? 'Same day delivery is ideal for urgent repair requests and standard diagnostic inspections.'
                    : 'Multi-day turnaround gives you adequate time for custom labor, parts sourcing, and quality checks.'),
          ),
        ],
      ),
    );
  }

  Widget _buildStep3() {
    return SLCard(
      padding: const EdgeInsets.all(16),
      radius: 18,
      shadow: SL.cardShadow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(color: Color(0xFFE0F2F1), shape: BoxShape.circle),
                child: const Icon(Icons.description_rounded, size: 16, color: SL.tealDeep),
              ),
              const SizedBox(width: 8),
              Text('Step 3 · Description & Checklist',
                  style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Detailed Description',
                  style: SL.sora(13, weight: FontWeight.w800, color: SL.ink)),
              Text('${_descCtl.text.length}/500 chars',
                  style: SL.manrope(11.5,
                      weight: FontWeight.w600,
                      color: _descCtl.text.length > 500
                          ? SL.redDark
                          : _descCtl.text.length >= 20
                              ? SL.tealDeep
                              : SL.muted)),
            ],
          ),
          const SizedBox(height: 8),
          SLTextField(
            controller: _descCtl,
            hint: 'Describe what you deliver in this service, labor included, materials, guarantees…',
            maxLines: 4,
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Description is required';
              if (v.trim().length < 20) return 'Must be at least 20 characters';
              if (v.trim().length > 500) return 'Cannot exceed 500 characters';
              return null;
            },
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Icon(Icons.checklist_rtl_rounded, size: 18, color: SL.teal),
              const SizedBox(width: 8),
              Text("What's Included Checklist",
                  style: SL.sora(13, weight: FontWeight.w800, color: SL.ink)),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SLTextField(
                  controller: _bulletCtl,
                  hint: 'e.g. Complete diagnostic check',
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _addPoint,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: SL.teal,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: SL.cardShadow,
                  ),
                  child: Text('+ Add',
                      style: SL.sora(12.5, weight: FontWeight.w800, color: Colors.white)),
                ),
              ),
            ],
          ),
          if (_points.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _points.asMap().entries.map((entry) {
                final idx = entry.key;
                final pt = entry.value;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2F1),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: const Color(0xFF80CBC4), width: 1.2),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_rounded, size: 14, color: SL.tealDeep),
                      const SizedBox(width: 6),
                      Text(pt, style: SL.sora(11.5, weight: FontWeight.w700, color: SL.tealDeep)),
                      const SizedBox(width: 6),
                      GestureDetector(
                        onTap: () => setState(() => _points.removeAt(idx)),
                        child: const Icon(Icons.close_rounded, size: 14, color: SL.tealDeep),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 14),
          _buildProTipBanner(
            icon: Icons.verified_outlined,
            title: 'Transparency Tip',
            message: 'Listing 3+ included items builds client trust and boosts conversion rate.',
          ),
        ],
      ),
    );
  }

  Widget _buildStep4() {
    return SLCard(
      padding: const EdgeInsets.all(16),
      radius: 18,
      shadow: SL.cardShadow,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(color: Color(0xFFE0F2F1), shape: BoxShape.circle),
                      child: const Icon(Icons.photo_library_rounded, size: 16, color: SL.tealDeep),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Step 4 · Photos & Portfolio',
                        style: SL.sora(14, weight: FontWeight.w800, color: SL.ink),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: _photos.isEmpty ? const Color(0xFFFFEBEE) : const Color(0xFFE0F2F1),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '${_photos.length}/3 Photos (1 min)',
                  style: SL.sora(10.5,
                      weight: FontWeight.w800,
                      color: _photos.isEmpty ? SL.redDark : SL.tealDeep),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Add 1 to 3 high-quality photos. Recommended resolution: 1280 × 720 px (16:9 ratio, max 5MB PNG/JPG).',
            style: SL.manrope(11.5, color: SL.muted),
          ),
          const SizedBox(height: 14),

          // Image Gallery Cards with 16:9 Aspect Ratio & Proper Preview
          Column(
            children: [
              for (var i = 0; i < _photos.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    width: double.infinity,
                    height: 160,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: SL.border, width: 1.4),
                      boxShadow: SL.cardShadow,
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(13),
                            child: Image.memory(_photos[i], fit: BoxFit.cover),
                          ),
                        ),
                        Positioned(
                          top: 10,
                          left: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: .6),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text('Photo ${i + 1}',
                                style: SL.sora(10.5, weight: FontWeight.w800, color: Colors.white)),
                          ),
                        ),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: GestureDetector(
                            onTap: () => setState(() => _photos.removeAt(i)),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: const BoxDecoration(
                                  color: Colors.black54, shape: BoxShape.circle),
                              child: const Icon(Icons.close_rounded, size: 16, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_photos.length < 3)
                GestureDetector(
                  onTap: () async {
                    final bytes = await pickImageBytes(context);
                    if (bytes != null) {
                      setState(() => _photos.add(bytes));
                    }
                  },
                  child: Container(
                    width: double.infinity,
                    height: 120,
                    decoration: BoxDecoration(
                      color: SL.bgSubtle,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: SL.teal.withValues(alpha: .5), width: 1.6),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.add_a_photo_rounded, size: 24, color: SL.teal),
                        const SizedBox(height: 6),
                        Text('+ Upload Photo (${_photos.length}/3)',
                            style: SL.sora(12.5, weight: FontWeight.w800, color: SL.tealDeep)),
                        const SizedBox(height: 2),
                        Text('PNG / JPG / WEBP up to 5MB',
                            style: SL.manrope(11, color: SL.muted)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Icon(Icons.remove_red_eye_rounded, size: 16, color: SL.teal),
              const SizedBox(width: 6),
              Text('Live Marketplace Card Preview', style: SL.sora(13, weight: FontWeight.w800, color: SL.ink)),
            ],
          ),
          const SizedBox(height: 8),
          SLGigPhotoCard(
            categoryLabel: _category,
            title: _titleCtl.text.trim().isEmpty ? 'Your Gig Title Here' : _titleCtl.text.trim(),
            descriptionText: _descCtl.text.trim().isEmpty ? 'Professional service description.' : _descCtl.text.trim(),
            photoUrl: null,
            infoRow: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: '\$${_priceCtl.text.trim().isEmpty ? '0' : _priceCtl.text.trim()}',
                        style: SL.sora(16.5, weight: FontWeight.w800, color: SL.teal)),
                    TextSpan(
                        text: ' ${_priceType.toLowerCase()} · $_turnaround',
                        style: SL.manrope(11, color: SL.muted)),
                  ]),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.visibility_outlined, size: 13, color: SL.muted),
                    const SizedBox(width: 4),
                    Text('0 views', style: SL.manrope(11.5, color: SL.muted, weight: FontWeight.w700)),
                    const SizedBox(width: 10),
                    const Icon(Icons.event_available_outlined, size: 13, color: SL.muted),
                    const SizedBox(width: 4),
                    Text('0 bookings', style: SL.manrope(11.5, color: SL.muted, weight: FontWeight.w700)),
                    const SizedBox(width: 10),
                    const Icon(Icons.star_rounded, size: 13, color: SL.amber),
                    const SizedBox(width: 3),
                    Text('5.0 (0)', style: SL.manrope(11.5, color: SL.ink, weight: FontWeight.w700)),
                  ],
                ),
              ],
            ),
            footer: SizedBox(
              width: double.infinity,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: SL.teal, borderRadius: BorderRadius.circular(12)),
                child: Text('Book Service', style: SL.sora(12.5, color: Colors.white, weight: FontWeight.w800)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentStep() {
    switch (_currentStep) {
      case 0:
        return _buildStep1();
      case 1:
        return _buildStep2();
      case 2:
        return _buildStep3();
      case 3:
        return _buildStep4();
      default:
        return _buildStep1();
    }
  }

  Widget _buildBottomDock() {
    final isEditing = _existingGig != null;
    final isLastStep = _currentStep == 3;

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x0C082C34),
            blurRadius: 16,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            if (_currentStep > 0) ...[
              Expanded(
                flex: 4,
                child: SLSecondaryButton(
                  'Back',
                  onTap: _isSaving ? null : () => setState(() => _currentStep--),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              flex: 6,
              child: SLPrimaryButton(
                isLastStep
                    ? (isEditing ? 'Save Gig Changes' : 'Publish Service Gig')
                    : 'Next Step →',
                onTap: _isSaving
                    ? null
                    : () {
                        if (isLastStep) {
                          _save();
                        } else {
                          if (_validateCurrentStep()) {
                            setState(() => _currentStep++);
                          }
                        }
                      },
                loading: isLastStep && _isSaving,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = _existingGig != null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            // Top Navigation Header
            SLHeader(
              title: isEditing ? 'Edit Service Gig' : 'Create New Service Gig',
              subtitle: 'Step ${_currentStep + 1} of 4 · ${_stepTitles[_currentStep]}',
              bottom: Row(
                children: List.generate(
                  4,
                  (i) => Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Container(
                        height: 5,
                        decoration: BoxDecoration(
                          color: i <= _currentStep ? SL.teal : SL.border,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 30),
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: KeyedSubtree(
                        key: ValueKey<int>(_currentStep),
                        child: _buildCurrentStep(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _buildBottomDock(),
          ],
        ),
      ),
    );
  }
}
