import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/mock_data.dart';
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
    final selectedTags = _selectedChips.map((i) => _chips[i]).toList();
    if (booking != null) {
      controller.completeAndReview(
        booking,
        rating: _stars,
        tags: selectedTags,
        comment: _review.text.trim(),
      );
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
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                children: [
                  // Pro Info Header Card
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Row(
                      children: [
                        SLAvatar(pro.initials, gradient: pro.gradient, size: 46),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(pro.name, style: SL.sora(14.5, weight: FontWeight.w800, color: SL.ink)),
                            Text('${pro.trade}${booking != null ? ' · ${booking.ref}' : ''}',
                                style: SL.manrope(12, color: SL.muted, weight: FontWeight.w600)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Star Rating Surface Card with dynamic verbal label
                  SLCard(
                    padding: const EdgeInsets.all(20),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      children: [
                        Text('How was your experience with $firstName?',
                            textAlign: TextAlign.center,
                            style: SL.sora(14.5, weight: FontWeight.w800, color: SL.ink)),
                        const SizedBox(height: 16),
                        SLStars(filled: _stars, size: 36, onTap: (n) => setState(() => _stars = n)),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0F2F1),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            _stars == 0 ? 'Tap stars to rate' : _labels[_stars - 1],
                            style: SL.sora(12.5, weight: FontWeight.w800, color: SL.tealDeep),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // What Stood Out Highlight Chips
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('What stood out most?', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                        const SizedBox(height: 12),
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Written Review Section with character counter
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.rate_review_rounded, size: 18, color: SL.teal),
                            const SizedBox(width: 8),
                            Text('Write a Review', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        SLTextField(
                          controller: _review,
                          hint: 'Share details about your experience — what went well, would you rehire $firstName?…',
                          maxLines: 4,
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text('${_review.text.length}/500 chars',
                              style: SL.manrope(11, color: SL.hint)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Submit CTA
                  SLPrimaryButton('Submit Review', onTap: _submit),
                  const SizedBox(height: 12),
                  Center(
                    child: Text('Your review helps other clients make confident choices',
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
