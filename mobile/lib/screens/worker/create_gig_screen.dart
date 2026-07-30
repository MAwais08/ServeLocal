import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// Worker — Create or Edit Service Gig Dedicated Screen.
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

  static const List<String> _priceTypes = ['Flat Rate', 'Visit Fee', 'Hourly'];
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

  void _save() {
    final title = _titleCtl.text.trim();
    final priceStr = _priceCtl.text.trim();
    final desc = _descCtl.text.trim();

    if (title.isEmpty || priceStr.isEmpty) {
      slSnack(context, 'Please enter a gig title and starting price', icon: Icons.info_outline);
      return;
    }

    if (_existingGig != null) {
      _existingGig!.title = title;
      _existingGig!.category = _category;
      _existingGig!.price = '\$$priceStr';
      _existingGig!.priceType = _priceType;
      _existingGig!.turnaround = _turnaround;
      _existingGig!.description = desc.isEmpty ? 'Professional $_category service.' : desc;
      _existingGig!.whatsIncluded = List.from(_points);
      _existingGig!.photos = List.from(_photos);

      slSnack(context, 'Gig "$title" updated successfully!');
      Navigator.pop(context, _existingGig);
    } else {
      final newGig = ServiceGig(
        id: 'gig-${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        category: _category,
        price: '\$$priceStr',
        priceType: _priceType,
        turnaround: _turnaround,
        description: desc.isEmpty ? 'Professional $_category service delivered with high quality.' : desc,
        whatsIncluded: List.from(_points),
        workerName: 'Marcus Johnson',
        workerAvatar: 'MJ',
        workerRating: 5.0,
        reviewCount: 1,
        workerId: 'pro-me',
        workerBio: 'Master Plumber & Local Service Pro.',
        photos: List.from(_photos),
      );
      MockData.mockGigs.insert(0, newGig);

      slSnack(context, 'Gig "$title" published successfully!');
      Navigator.pop(context, newGig);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = _existingGig != null;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Stack(
          children: [
            Column(
              children: [
                // Top Header
                SLHeader(
                  title: isEditing ? 'Edit Service Gig' : 'Create New Service Gig',
                  subtitle: isEditing ? 'Update service details & pricing' : 'Publish a new service gig on ServLocal',
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 16, 22, 30),
                    children: [
                      const SLFieldLabel('Service Category'),
                      const SizedBox(height: 6),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _categories.map((cat) {
                            final isSelected = _category == cat;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(cat,
                                    style: SL.manrope(12,
                                        weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                        color: isSelected ? Colors.white : SL.ink)),
                                selected: isSelected,
                                selectedColor: SL.teal,
                                backgroundColor: SL.bgSubtle,
                                onSelected: (val) {
                                  if (val) setState(() => _category = cat);
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const SLFieldLabel('Gig Title'),
                      SLTextField(
                        controller: _titleCtl,
                        hint: 'e.g. Emergency Pipe Leak & Burst Repair',
                        textCapitalization: TextCapitalization.sentences,
                        fill: SL.bgSubtle,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            flex: 6,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SLFieldLabel('Starting Price'),
                                SLTextField(
                                  controller: _priceCtl,
                                  prefixText: r'$ ',
                                  hint: '95',
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                                  fill: SL.bgSubtle,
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
                                const SLFieldLabel('Rate Type'),
                                DropdownButtonFormField<String>(
                                  initialValue: _priceType,
                                  decoration: InputDecoration(
                                    filled: true,
                                    fillColor: SL.bgSubtle,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: const BorderSide(color: SL.border),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      borderSide: const BorderSide(color: SL.border),
                                    ),
                                  ),
                                  items: _priceTypes
                                      .map((pt) => DropdownMenuItem(
                                            value: pt,
                                            child: Text(pt, style: SL.manrope(12.5, weight: FontWeight.w700)),
                                          ))
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) setState(() => _priceType = v);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const SLFieldLabel('Turnaround Guarantee'),
                      const SizedBox(height: 6),
                      Row(
                        children: _turnarounds.map((t) {
                          final isSel = _turnaround == t;
                          return Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              child: GestureDetector(
                                onTap: () => setState(() => _turnaround = t),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: isSel ? SL.teal.withValues(alpha: .1) : Colors.white,
                                    border: Border.all(color: isSel ? SL.teal : SL.border, width: isSel ? 1.8 : 1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(t,
                                      style: SL.manrope(12,
                                          weight: isSel ? FontWeight.w800 : FontWeight.w600,
                                          color: isSel ? SL.tealDeep : SL.body)),
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 18),
                      const SLFieldLabel('What\'s Included (Feature Checklist)'),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Expanded(
                            child: SLTextField(
                              controller: _bulletCtl,
                              hint: 'e.g. Complete diagnostic check',
                              fill: SL.bgSubtle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _addPoint,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: SL.teal.withValues(alpha: .15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text('+ Add',
                                  style: SL.sora(12.5, weight: FontWeight.w700, color: SL.tealDeep)),
                            ),
                          ),
                        ],
                      ),
                      if (_points.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _points.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final pt = entry.value;
                            return Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: SL.bgSubtle,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: SL.border),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.check_circle_rounded, size: 12, color: SL.teal),
                                  const SizedBox(width: 5),
                                  Text(pt, style: SL.manrope(11.5, color: SL.ink)),
                                  const SizedBox(width: 4),
                                  GestureDetector(
                                    onTap: () => setState(() => _points.removeAt(idx)),
                                    child: const Icon(Icons.close_rounded, size: 13, color: SL.muted),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                      const SizedBox(height: 16),
                      const SLFieldLabel('Gig Detailed Description'),
                      SLTextField(
                        controller: _descCtl,
                        hint: 'Describe what you deliver in this service…',
                        maxLines: 4,
                        fill: SL.bgSubtle,
                      ),
                      const SizedBox(height: 16),
                      const SLFieldLabel('Photos'),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 4,
                        runSpacing: 8,
                        children: [
                          for (final photo in _photos)
                            SizedBox(
                              width: 70,
                              height: 70,
                              child: Stack(
                                children: [
                                  Positioned(
                                    left: 0,
                                    bottom: 0,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.memory(photo, width: 64, height: 64, fit: BoxFit.cover),
                                    ),
                                  ),
                                  Positioned(
                                    top: 0,
                                    right: 0,
                                    child: GestureDetector(
                                      onTap: () => setState(() => _photos.remove(photo)),
                                      child: Container(
                                        width: 19,
                                        height: 19,
                                        decoration:
                                            const BoxDecoration(color: SL.navy, shape: BoxShape.circle),
                                        child: const Icon(Icons.close_rounded, size: 11, color: Colors.white),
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
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFB9C6CD), width: 1.8),
                              ),
                              child: const Icon(Icons.add_rounded, size: 17, color: SL.hint),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      GestureDetector(
                        onTap: _save,
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: SL.teal,
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: SL.cardShadowLg,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(isEditing ? Icons.save_rounded : Icons.rocket_launch_rounded,
                                  size: 18, color: Colors.white),
                              const SizedBox(width: 8),
                              Text(isEditing ? 'Save Gig Changes' : 'Publish Service Gig',
                                  style: SL.sora(14, weight: FontWeight.w800, color: Colors.white)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
