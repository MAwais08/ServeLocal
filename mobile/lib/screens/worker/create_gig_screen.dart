import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../widgets/common.dart';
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

  static const List<String> _turnarounds = ['< 2 hrs', 'Same Day', '1-2 Days'];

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

  Future<void> _save() async {
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) return;

    // Strict Validation: Minimum 1 Mandatory Photo (Up to 3 Max)
    if (_photos.isEmpty) {
      slSnack(context, 'At least 1 photo is mandatory for your service gig', icon: Icons.image_not_supported_outlined);
      return;
    }

    setState(() => _isSaving = true);

    final gigController = context.read<GigController>();
    final title = _titleCtl.text.trim();
    final priceStr = _priceCtl.text.trim();
    final priceNum = double.tryParse(priceStr) ?? 0.0;
    final desc = _descCtl.text.trim();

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

  @override
  Widget build(BuildContext context) {
    final isEditing = _existingGig != null;
    final activeTypeDetail = _priceTypeDetails.firstWhere(
      (d) => d.type == _priceType,
      orElse: () => _priceTypeDetails.first,
    );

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
                    // SECTION 1: SERVICE CATEGORY & GIG TITLE
                    SLCard(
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
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: _categoryDetails.map((cat) {
                                final isSelected = _category == cat.name;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: GestureDetector(
                                    onTap: () => setState(() => _category = cat.name),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 150),
                                      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                                      decoration: BoxDecoration(
                                        color: isSelected ? const Color(0xFFE0F2F1) : SL.bgSubtle,
                                        borderRadius: BorderRadius.circular(99),
                                        border: Border.all(
                                          color: isSelected ? SL.teal : SL.border,
                                          width: isSelected ? 1.6 : 1,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(cat.icon,
                                              size: 15,
                                              color: isSelected ? SL.tealDeep : SL.muted),
                                          const SizedBox(width: 6),
                                          Text(cat.name,
                                              style: SL.sora(12,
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
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // SECTION 2: PRICING & TURNAROUND GUARANTEE
                    SLCard(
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
                          Row(
                            children: _turnarounds.map((t) {
                              final isSel = _turnaround == t;
                              return Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 3),
                                  child: GestureDetector(
                                    onTap: () => setState(() => _turnaround = t),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 150),
                                      padding: const EdgeInsets.symmetric(vertical: 11),
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: isSel ? const Color(0xFFE0F2F1) : SL.bgSubtle,
                                        border: Border.all(color: isSel ? SL.teal : SL.border, width: isSel ? 1.8 : 1.2),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(t,
                                          style: SL.sora(12,
                                              weight: isSel ? FontWeight.w800 : FontWeight.w600,
                                              color: isSel ? SL.tealDeep : SL.body)),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // SECTION 3: DESCRIPTION & CHECKLIST (Length Validation)
                    SLCard(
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
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // SECTION 4: PHOTOS & PORTFOLIO (Up to 3 Photos Limit, 1 Mandatory, 16:9 Aspect Ratio)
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
                                  Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: const BoxDecoration(color: Color(0xFFE0F2F1), shape: BoxShape.circle),
                                    child: const Icon(Icons.photo_library_rounded, size: 16, color: SL.tealDeep),
                                  ),
                                  const SizedBox(width: 8),
                                  Text('Step 4 · Photos & Portfolio',
                                      style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _photos.isEmpty ? const Color(0xFFFFEBEE) : const Color(0xFFE0F2F1),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  '${_photos.length}/3 Photos (1 min)',
                                  style: SL.sora(11,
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
                                    height: 160, // Matching 16:9 hero photo height of SLGigPhotoCard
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
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // PUBLISH / SAVE CTA BUTTON WITH PROCESSING STATE
                    SLPrimaryButton(
                      isEditing ? 'Save Gig Changes' : 'Publish Service Gig',
                      onTap: _isSaving ? null : _save,
                      loading: _isSaving,
                    ),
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
