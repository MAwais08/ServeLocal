import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// Worker — Create or Edit Service Gig Dedicated Screen with Modern UI.
class CreateGigScreen extends StatefulWidget {
  const CreateGigScreen({super.key});

  @override
  State<CreateGigScreen> createState() => _CreateGigScreenState();
}

class _CreateGigScreenState extends State<CreateGigScreen> {
  late TextEditingController _titleCtl;
  late TextEditingController _priceCtl;
  late TextEditingController _descCtl;
  late TextEditingController _bulletCtl;

  String _category = 'Plumbing';
  String _priceType = 'Flat Rate';
  String _turnaround = '< 2 hrs';
  List<String> _points = [];
  List<Uint8List> _photos = [];
  final List<String> _photoUrls = [];
  bool _isSaving = false;
  bool _initialized = false;
  ServiceGig? _existingGig;

  static const List<String> _categories = [
    'Plumbing',
    'Electrical',
    'Appliance Repair',
    'Cleaning',
    'HVAC',
    'Lawn Care',
    'Carpentry',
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
        _titleCtl = TextEditingController(text: args.title);
        _priceCtl = TextEditingController(text: args.price.replaceAll(RegExp(r'[^0-9]'), ''));
        _descCtl = TextEditingController(text: args.description);
      } else {
        _titleCtl = TextEditingController();
        _priceCtl = TextEditingController();
        _descCtl = TextEditingController();
        _points = [
          'Complete diagnostic & inspection',
          'Standard labor & fittings included',
          '90-Day Workmanship Guarantee',
        ];
      }
      _bulletCtl = TextEditingController();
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
    if (text.isNotEmpty) {
      setState(() {
        _points.add(text);
        _bulletCtl.clear();
      });
    }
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
                            padding: const EdgeInsets.all(7),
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

  void _save() async {
    if (_isSaving) return;

    final title = _titleCtl.text.trim();
    final priceStr = _priceCtl.text.trim();
    final desc = _descCtl.text.trim();
    final priceNum = double.tryParse(priceStr) ?? 0.0;

    if (title.isEmpty || priceStr.isEmpty) {
      slSnack(context, 'Please enter a gig title and starting price', icon: Icons.info_outline);
      return;
    }

    setState(() => _isSaving = true);

    final gigController = context.read<GigController>();

    try {
      if (_existingGig != null) {
        final updatedGig = await gigController.updateGig(
          id: _existingGig!.id,
          title: title,
          categoryName: _category,
          price: priceNum,
          priceType: _priceType,
          turnaround: _turnaround,
          whatsIncluded: List.from(_points),
          description: desc.isEmpty ? 'Professional $_category service.' : desc,
          photoUrls: _photoUrls,
        );
        _existingGig!.title = updatedGig.title;
        _existingGig!.category = updatedGig.category;
        _existingGig!.price = updatedGig.price;
        _existingGig!.priceType = updatedGig.priceType;
        _existingGig!.turnaround = updatedGig.turnaround;
        _existingGig!.description = updatedGig.description;
        _existingGig!.whatsIncluded = List.from(_points);
        _existingGig!.photos = List.from(_photos);
        _existingGig!.photoUrls = List.from(_photoUrls);

        if (mounted) {
          slSnack(context, 'Gig "$title" updated successfully!');
          Navigator.pop(context, _existingGig);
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
          photoUrls: _photoUrls,
        );
        newGig.whatsIncluded = List.from(_points);
        newGig.photos = List.from(_photos);

        if (mounted) {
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
            // Top Header
            SLHeader(
              title: isEditing ? 'Edit Service Gig' : 'Create New Service Gig',
              subtitle: isEditing ? 'Update service details & pricing' : 'Publish a new service gig on ServLocal',
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 30),
                children: [
                  // CARD 1: CATEGORY & TITLE
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.category_rounded, size: 18, color: SL.teal),
                            const SizedBox(width: 8),
                            Text('Service Category', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: _categories.map((cat) {
                              final isSelected = _category == cat;
                              return Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  showCheckmark: true,
                                  label: Text(cat,
                                      style: SL.sora(12,
                                          weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                          color: isSelected ? Colors.white : SL.ink)),
                                  selected: isSelected,
                                  selectedColor: SL.teal,
                                  backgroundColor: SL.bgSubtle,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(99),
                                    side: BorderSide(
                                      color: isSelected ? SL.teal : SL.border,
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  onSelected: (val) {
                                    if (val) setState(() => _category = cat);
                                  },
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Icon(Icons.title_rounded, size: 18, color: SL.teal),
                            const SizedBox(width: 8),
                            Text('Gig Title', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SLTextField(
                          controller: _titleCtl,
                          hint: 'e.g. Emergency Pipe Leak & Burst Repair',
                          textCapitalization: TextCapitalization.sentences,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // CARD 2: PRICING & TURNAROUND WITH MODERN DROPDOWN
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              flex: 6,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.payments_rounded, size: 18, color: SL.teal),
                                      const SizedBox(width: 6),
                                      Text('Starting Price',
                                          style: SL.sora(13.5, weight: FontWeight.w800, color: SL.ink)),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  SLTextField(
                                    controller: _priceCtl,
                                    prefixText: r'$ ',
                                    hint: '95',
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
                                      style: SL.sora(13.5, weight: FontWeight.w800, color: SL.ink)),
                                  const SizedBox(height: 8),

                                  // MODERN CUSTOM DROPDOWN SELECTOR
                                  GestureDetector(
                                    onTap: _openRateTypePicker,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: SL.border, width: 1.4),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: .03),
                                            blurRadius: 6,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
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
                            const Icon(Icons.bolt_rounded, size: 18, color: SL.teal),
                            const SizedBox(width: 6),
                            Text('Turnaround Guarantee',
                                style: SL.sora(13.5, weight: FontWeight.w800, color: SL.ink)),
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
                                      boxShadow: isSel ? SL.cardShadow : null,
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

                  // CARD 3: WHAT'S INCLUDED / CHECKLIST
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.checklist_rtl_rounded, size: 20, color: SL.teal),
                            const SizedBox(width: 8),
                            Text("What's Included (Feature Checklist)",
                                style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                          ],
                        ),
                        const SizedBox(height: 12),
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

                  // CARD 4: DESCRIPTION & GALLERY
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.description_rounded, size: 18, color: SL.teal),
                            const SizedBox(width: 8),
                            Text('Gig Detailed Description', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SLTextField(
                          controller: _descCtl,
                          hint: 'Describe what you deliver in this service, labor included, materials, guarantees…',
                          maxLines: 4,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Icon(Icons.photo_library_rounded, size: 18, color: SL.teal),
                            const SizedBox(width: 8),
                            Text('Photos & Work Portfolio', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final photo in _photos)
                              SizedBox(
                                width: 76,
                                height: 76,
                                child: Stack(
                                  children: [
                                    Positioned(
                                      left: 0,
                                      bottom: 0,
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(13),
                                        child: Image.memory(photo, width: 70, height: 70, fit: BoxFit.cover),
                                      ),
                                    ),
                                    Positioned(
                                      top: 0,
                                      right: 0,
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
                            GestureDetector(
                              onTap: () async {
                                final bytes = await pickImageBytes(context);
                                if (bytes != null) setState(() => _photos.add(bytes));
                              },
                              child: Container(
                                width: 70,
                                height: 70,
                                decoration: BoxDecoration(
                                  color: SL.bgSubtle,
                                  borderRadius: BorderRadius.circular(13),
                                  border: Border.all(color: SL.border, width: 1.6),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.add_a_photo_rounded, size: 20, color: SL.teal),
                                    const SizedBox(height: 3),
                                    Text('Add Photo',
                                        style: SL.sora(10, weight: FontWeight.w800, color: SL.tealDeep)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // PUBLISH / SAVE CTA BUTTON
                  SLPrimaryButton(
                    isEditing ? 'Save Gig Changes' : 'Publish Service Gig',
                    onTap: _save,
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
