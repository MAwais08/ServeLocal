import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';
import '../../widgets/sl_text_field.dart';

/// I — Rate & Review. The client reviews the pro after a completed job:
/// a star rating, quick highlight chips, and a free-text review.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  static const _chips = ['On time', 'Professional', 'Clean work', 'Good value', 'Would rehire'];
  static const _labels = ['Poor', 'Fair', 'Good', 'Very good', 'Great job!'];
  final _review = TextEditingController();
  int _stars = 5;
  final Set<int> _selectedChips = {0, 1};

  @override
  void initState() {
    super.initState();
    _review.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _review.dispose();
    super.dispose();
  }

  void _submit() {
    if (_stars == 0) {
      slSnack(context, 'Please pick a star rating', icon: Icons.star_border_rounded);
      return;
    }
    final controller = context.read<BookingController>();
    final booking = controller.active;
    if (booking != null && booking.status == BookingStatus.awaitingClientReview) {
      controller.completeAndReview(booking);
    }
    FocusScope.of(context).unfocus();
    slSnack(context, 'Thanks! Review submitted — job marked complete');
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    final booking = context.watch<BookingController>().active;
    final pro = booking?.pro ?? MockData.marcus;
    final firstName = pro.name.split(' ').first;
    final jobLabel = booking?.service ?? 'Kitchen sink repair';
    final dateLabel = booking?.dateLabel ?? 'May 26';
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(title: 'Leave a review', subtitle: '$jobLabel · $dateLabel'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
                children: [
                  SLCard(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        SLAvatar(pro.initials, gradient: pro.gradient, size: 46),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(pro.name, style: SL.manrope(14.5, weight: FontWeight.w800)),
                            Text('${pro.trade}${booking != null ? ' · ${booking.ref}' : ''}',
                                style: SL.manrope(12, color: SL.muted)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Center(child: Text('How was $firstName?', style: SL.sora(16))),
                  const SizedBox(height: 12),
                  Center(
                    child: SLStars(filled: _stars, size: 36, onTap: (n) => setState(() => _stars = n)),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(_stars == 0 ? 'Tap to rate' : _labels[_stars - 1],
                        style: SL.manrope(13, weight: FontWeight.w800, color: SL.teal)),
                  ),
                  const SizedBox(height: 20),
                  Text('What stood out?', style: SL.manrope(13, weight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < _chips.length; i++)
                        SLPill(
                          _selectedChips.contains(i) ? '✓ ${_chips[i]}' : _chips[i],
                          selected: _selectedChips.contains(i),
                          onTap: () => setState(() {
                            _selectedChips.contains(i)
                                ? _selectedChips.remove(i)
                                : _selectedChips.add(i);
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const SLFieldLabel('Write a review'),
                  SLTextField(
                    controller: _review,
                    hint: 'Share the details of your experience — what went well, would you rehire?…',
                    maxLines: 4,
                  ),
                  const SizedBox(height: 5),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Text('${_review.text.length} / 500', style: SL.manrope(11, color: SL.hint)),
                  ),
                  const SizedBox(height: 16),
                  SLPrimaryButton('Submit Review', onTap: _submit),
                  const SizedBox(height: 12),
                  Center(
                    child: Text('Your review helps other clients make great choices',
                        style: SL.manrope(12, color: SL.hint)),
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
