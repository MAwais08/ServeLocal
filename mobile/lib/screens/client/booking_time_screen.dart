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
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 26),
                children: [
                  Text('Select a date', style: SL.manrope(13, weight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (var i = 0; i < _dates.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _date = i),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 150),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: _date == i ? SL.teal : Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                    color: _date == i ? SL.teal : SL.border, width: 1.4),
                                boxShadow: _date == i ? SL.ctaShadow : null,
                              ),
                              child: Column(
                                children: [
                                  Text(_dates[i].$1,
                                      style: SL.manrope(11,
                                          weight: FontWeight.w700,
                                          color: _date == i
                                              ? Colors.white.withValues(alpha: .8)
                                              : SL.hint)),
                                  const SizedBox(height: 3),
                                  Text(_dates[i].$2,
                                      style: SL.sora(17,
                                          color: _date == i ? Colors.white : SL.ink)),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 22),
                  Text('Available time slots', style: SL.manrope(13, weight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 9,
                    crossAxisSpacing: 9,
                    childAspectRatio: 2.5,
                    children: [
                      for (var i = 0; i < _slots.length; i++)
                        GestureDetector(
                          onTap: () => setState(() => _slot = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: _slot == i ? SL.teal : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                  color: _slot == i ? SL.teal : SL.border, width: 1.4),
                            ),
                            child: Text(_slots[i],
                                style: SL.manrope(12.5,
                                    weight: FontWeight.w700,
                                    color: _slot == i ? Colors.white : SL.label)),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  SLBanner('$name typically responds in under 30 min',
                      icon: Icons.schedule_rounded),
                  const SizedBox(height: 22),
                  SLPrimaryButton('Continue →', onTap: _continue),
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
