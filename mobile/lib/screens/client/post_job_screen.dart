import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../services/location_service.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../utils/image_pick.dart';
import '../../utils/validators.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// Z1 — Post a Job (client). Writes a validated draft into the JobController.
class PostJobScreen extends StatefulWidget {
  const PostJobScreen({super.key});

  @override
  State<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends State<PostJobScreen> {
  static const _categories = ['Plumbing', 'Electrical', 'Cleaning', 'More'];
  static const _urgencies = ['ASAP', 'This week', 'Flexible'];
  static const _budgets = ['Open to quotes', 'Set budget'];

  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController(text: 'Kitchen sink is leaking');
  final _description = TextEditingController(
      text: 'Leaky pipe under the kitchen sink — dripping constantly into the cabinet. Started yesterday. Need it fixed ASAP.');
  final _location = TextEditingController(text: '142 Market St, San Francisco');
  int _category = 0;
  int _when = 0;
  int _budget = 0;
  bool _busy = false;
  late final List<Uint8List> _photos;

  @override
  void initState() {
    super.initState();
    _photos = context.read<JobController>().draft.photos;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _location.dispose();
    super.dispose();
  }

  Future<void> _post() async {
    if (!_formKey.currentState!.validate()) return;
    final jobs = context.read<JobController>();
    jobs.update((d) {
      d.category = _categories[_category];
      d.title = _title.text.trim();
      d.description = _description.text.trim();
      d.location = _location.text.trim();
      d.urgency = _urgencies[_when];
      d.budget = _budgets[_budget];
    });
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    await jobs.post();
    if (!mounted) return;
    setState(() => _busy = false);
    Navigator.pushNamed(context, Routes.jobOffers);
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'Post a job', subtitle: 'Describe it once — pros come to you'),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                  children: [
                    const SLFieldLabel('Category'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _categories.length; i++)
                          SLPill(i == 3 ? 'More ▾' : _categories[i],
                              selected: i == _category, onTap: () => setState(() => _category = i)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const SLFieldLabel('Job title'),
                    SLTextField(
                      controller: _title,
                      hint: 'e.g. Kitchen sink is leaking',
                      textCapitalization: TextCapitalization.sentences,
                      validator: (v) => Validators.required(v, 'Job title'),
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('Describe the issue'),
                    SLTextField(
                      controller: _description,
                      hint: 'Tell pros what needs doing…',
                      maxLines: 3,
                      validator: (v) => Validators.minLength(v, 10, 'Description'),
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('Photos'),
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
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const SLFieldLabel('Location'),
                        GestureDetector(
                          onTap: () async {
                            final loc = await LocationService.getCurrentLocation();
                            if (loc != null && mounted) {
                              setState(() => _location.text = loc);
                            }
                          },
                          child: Row(
                            children: [
                              const Icon(Icons.my_location_rounded, size: 13, color: SL.teal),
                              const SizedBox(width: 4),
                              Text('Use current location',
                                  style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.teal)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SLTextField(
                      controller: _location,
                      icon: Icons.location_on_outlined,
                      hint: 'Your address',
                      validator: (v) => Validators.required(v, 'Location'),
                    ),
                    const SizedBox(height: 6),
                    Text('Only your area is shown publicly — exact address after you accept an offer',
                        style: SL.manrope(11.5, color: SL.hint)),
                    const SizedBox(height: 14),
                    const SLFieldLabel('When do you need it?'),
                    Row(
                      children: [
                        for (var i = 0; i < _urgencies.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(
                            child: _urgencyChip(_urgencies[i], i,
                                selectedBg: i == 0 ? SL.redBg : const Color(0x140097A7),
                                selectedBorder: i == 0 ? const Color(0xFFE5B5B2) : SL.teal,
                                selectedText: i == 0 ? SL.redDark : SL.tealDeep),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    const SLFieldLabel('Budget'),
                    Row(
                      children: [
                        Expanded(child: _budgetChip(_budgets[0], 0)),
                        const SizedBox(width: 8),
                        Expanded(child: _budgetChip(_budgets[1], 1)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const SLBanner('can send offers. You choose who to hire.',
                        bold: 'Only verified pros', icon: Icons.shield_outlined),
                    const SizedBox(height: 16),
                    SLPrimaryButton("Post Job — It's Free", loading: _busy, onTap: _post),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _urgencyChip(String label, int index,
      {required Color selectedBg, required Color selectedBorder, required Color selectedText}) {
    final selected = _when == index;
    return GestureDetector(
      onTap: () => setState(() => _when = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? selectedBg : Colors.white,
          border: Border.all(color: selected ? selectedBorder : SL.border, width: selected ? 1.4 : 1),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(label,
            style: SL.manrope(12,
                weight: selected ? FontWeight.w800 : FontWeight.w700,
                color: selected ? selectedText : SL.label)),
      ),
    );
  }

  Widget _budgetChip(String label, int index) {
    final selected = _budget == index;
    return GestureDetector(
      onTap: () => setState(() => _budget = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? SL.teal.withValues(alpha: .08) : Colors.white,
          border: Border.all(color: selected ? SL.teal : SL.border, width: selected ? 1.4 : 1),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(label,
            style: SL.manrope(12,
                weight: selected ? FontWeight.w800 : FontWeight.w700,
                color: selected ? SL.tealDeep : SL.label)),
      ),
    );
  }
}
