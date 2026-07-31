import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// 04a — Booking · Date & Time. Selections are written into the booking draft.
class BookingTimeScreen extends StatefulWidget {
  const BookingTimeScreen({super.key});

  @override
  State<BookingTimeScreen> createState() => _BookingTimeScreenState();
}

class _BookingTimeScreenState extends State<BookingTimeScreen> {
  static const _dates = [
    ('Mon', '25'),
    ('Tue', '26'),
    ('Wed', '27'),
    ('Thu', '28'),
    ('Fri', '29'),
  ];
  static const _slots = ['8:00 AM', '9:00 AM', '10:30 AM', '12:00 PM', '1:30 PM', '3:00 PM'];
  int _date = 1;
  int _slot = 1;

  void _continue() {
    final label = '${_dates[_date].$1}, May ${_dates[_date].$2}';
    context.read<BookingController>().update((d) {
      d.dateLabel = label;
      d.timeLabel = _slots[_slot];
    });
    Navigator.pushNamed(context, Routes.bookingDetails);
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.read<BookingController>().draft.pro;
    final name = pro?.name ?? 'your pro';
    final firstName = name.split(' ').first;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            SLHeader(
              title: 'Book $name',
              subtitle: 'Step 1 of 3 · Date & time',
              bottom: const _BookingProgress(step: 1),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 26),
                children: [
                  // Select Date Section
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.calendar_month_rounded, size: 18, color: SL.teal),
                            const SizedBox(width: 8),
                            Text('Select a Date', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            for (var i = 0; i < _dates.length; i++) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() => _date = i),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(vertical: 13),
                                    decoration: BoxDecoration(
                                      color: _date == i ? SL.teal : SL.bgSubtle,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                          color: _date == i ? SL.teal : SL.border, width: 1.6),
                                      boxShadow: _date == i ? SL.ctaShadow : null,
                                    ),
                                    child: Column(
                                      children: [
                                        Text(_dates[i].$1,
                                            style: SL.manrope(11,
                                                weight: FontWeight.w700,
                                                color: _date == i
                                                    ? Colors.white.withValues(alpha: .85)
                                                    : SL.hint)),
                                        const SizedBox(height: 3),
                                        Text(_dates[i].$2,
                                            style: SL.sora(17,
                                                weight: FontWeight.w800,
                                                color: _date == i ? Colors.white : SL.ink)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Select Time Slot Section
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: 18,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.access_time_filled_rounded, size: 18, color: SL.teal),
                            const SizedBox(width: 8),
                            Text('Available Time Slots', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                          ],
                        ),
                        const SizedBox(height: 14),
                        GridView.count(
                          crossAxisCount: 3,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 9,
                          crossAxisSpacing: 9,
                          childAspectRatio: 2.4,
                          children: [
                            for (var i = 0; i < _slots.length; i++)
                              GestureDetector(
                                onTap: () => setState(() => _slot = i),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _slot == i ? SL.teal : Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: _slot == i ? SL.teal : SL.border, width: 1.5),
                                    boxShadow: _slot == i ? SL.cardShadow : null,
                                  ),
                                  child: Text(_slots[i],
                                      style: SL.sora(12,
                                          weight: FontWeight.w800,
                                          color: _slot == i ? Colors.white : SL.label)),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Pro Fast Response Banner
                  SLBanner(
                    '$firstName typically confirms booking requests in under 30 minutes.',
                    bold: '⚡ Fast response time.',
                    icon: Icons.bolt_rounded,
                    green: true,
                  ),
                  const SizedBox(height: 22),

                  // Primary Continue Button
                  SLPrimaryButton('Continue to Details →', onTap: _continue),
                ],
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
