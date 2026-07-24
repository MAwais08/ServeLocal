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
              bottom: Row(
                children: [
                  for (var i = 1; i <= 3; i++) ...[
                    if (i > 1) const SizedBox(width: 6),
                    Expanded(
                      child: Container(
                        height: 4,
                        decoration: BoxDecoration(
                          color: i <= 2 ? Colors.white : Colors.white.withValues(alpha: .25),
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
                  children: [
                    const SLFieldLabel('Service address'),
                    SLTextField(
                      controller: _address,
                      icon: Icons.location_on_outlined,
                      hint: 'Where should the pro come?',
                      validator: (v) => Validators.required(v, 'Address'),
                    ),
                    const SizedBox(height: 16),
                    const SLFieldLabel('Add a photo of the problem'),
                    Wrap(
                      spacing: 4,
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
                            width: 76,
                            height: 76,
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: const Color(0xFFB9C6CD), width: 1.8),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.add_rounded, size: 18, color: SL.hint),
                                const SizedBox(height: 3),
                                Text('Add photo',
                                    style: SL.manrope(10, weight: FontWeight.w700, color: SL.hint)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const SLFieldLabel("What's the issue?"),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _issues.length; i++)
                          SLPill(_issues[i],
                              selected: i == _issue, onTap: () => setState(() => _issue = i)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const SLFieldLabel('Describe the issue'),
                    SLTextField(
                      controller: _description,
                      hint: 'Tell the pro what needs doing…',
                      maxLines: 4,
                      validator: (v) => Validators.minLength(v, 10, 'Description'),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Icon(Icons.lock_outline_rounded, size: 14, color: SL.muted),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text('Your address is only shared after the pro confirms',
                              style: SL.manrope(12, color: SL.muted)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    SLPrimaryButton('Review booking →', onTap: _review),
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
