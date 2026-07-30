import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// V — Worker · Calendar.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  bool _vacation = false;

  static const _days = [
    ('Mon', '25'),
    ('Tue', '26'),
    ('Wed', '27'),
    ('Thu', '28'),
    ('Fri', '29'),
    ('Sat', '30'),
    ('Sun', '31'),
  ];

  bool _hasJobOn(List<Booking> bookings, String weekday, String day) =>
      bookings.any((b) => b.dateLabel.contains(weekday) && b.dateLabel.contains(day));

  static const _hours = [
    ('Mon', '9:00 AM – 6:00 PM'),
    ('Tue', '9:00 AM – 6:00 PM'),
    ('Wed', '9:00 AM – 6:00 PM'),
    ('Thu', '9:00 AM – 6:00 PM'),
    ('Fri', '9:00 AM – 6:00 PM'),
    ('Sat', '10:00 AM – 4:00 PM'),
    ('Sun', 'Day off'),
  ];

  static const _blockable = [
    'Mon, May 25', 'Tue, May 26', 'Wed, May 27', 'Thu, May 28', 'Fri, May 29', 'Sat, May 30',
    'Sun, May 31', 'Mon, Jun 1', 'Tue, Jun 2', 'Wed, Jun 3', 'Thu, Jun 4', 'Fri, Jun 5',
    'Sat, Jun 6', 'Sun, Jun 7',
  ];

  Future<void> _blockDates(BuildContext context) async {
    final calendar = context.read<CalendarController>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.viewInsetsOf(ctx).bottom + 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: SL.dividerDark, borderRadius: BorderRadius.circular(99)),
              ),
            ),
            const SizedBox(height: 16),
            Text('Block dates', style: SL.sora(17)),
            const SizedBox(height: 4),
            Text('Blocked days are hidden from your availability.',
                style: SL.manrope(12.5, color: SL.muted)),
            const SizedBox(height: 16),
            AnimatedBuilder(
              animation: calendar,
              builder: (context, _) => Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in _blockable)
                    SLPill(d, selected: calendar.isBlocked(d), onTap: () => calendar.toggle(d)),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SLPrimaryButton('Done', onTap: () => Navigator.pop(ctx)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final upcoming = context.watch<BookingController>().upcoming;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            const SLHeader(title: 'My Calendar'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
                children: [
                  Row(
                    children: [
                      for (var i = 0; i < _days.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: _hasJobOn(upcoming, _days[i].$1, _days[i].$2) ? SL.teal : Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: _hasJobOn(upcoming, _days[i].$1, _days[i].$2) ? null : Border.all(color: SL.border),
                            ),
                            child: Column(
                              children: [
                                Text(_days[i].$1,
                                    style: SL.manrope(9.5,
                                        weight: FontWeight.w700,
                                        color: _hasJobOn(upcoming, _days[i].$1, _days[i].$2)
                                            ? Colors.white.withValues(alpha: .8)
                                            : SL.hint)),
                                const SizedBox(height: 2),
                                Text(_days[i].$2,
                                    style: SL.sora(14,
                                        color: _hasJobOn(upcoming, _days[i].$1, _days[i].$2) ? Colors.white : SL.ink)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration:
                            const BoxDecoration(color: SL.teal, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 7),
                      Text('Days with scheduled jobs',
                          style: SL.manrope(11.5, color: SL.hint)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const SLSectionLabel('Working hours'),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: SL.cardShadow,
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (var i = 0; i < _hours.length; i++)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 15, vertical: 12),
                            decoration: BoxDecoration(
                              border: i == _hours.length - 1
                                  ? null
                                  : const Border(
                                      bottom: BorderSide(color: SL.divider)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(_hours[i].$1,
                                      style:
                                          SL.manrope(13, weight: FontWeight.w800)),
                                ),
                                Text(
                                  _hours[i].$2,
                                  style: _hours[i].$2 == 'Day off'
                                      ? SL.manrope(12.5,
                                          weight: FontWeight.w700, color: SL.hint)
                                      : SL.manrope(12.5,
                                          weight: FontWeight.w700, color: SL.label),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SLOutlineButton('＋ Block a Date', onTap: () => _blockDates(context)),
                  Consumer<CalendarController>(
                    builder: (context, calendar, _) {
                      if (calendar.blocked.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: SL.cardShadow,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              for (var i = 0; i < calendar.blocked.length; i++)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
                                  decoration: BoxDecoration(
                                    border: i == calendar.blocked.length - 1
                                        ? null
                                        : const Border(bottom: BorderSide(color: SL.divider)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.event_busy_rounded, size: 16, color: SL.redDark),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(calendar.blocked[i],
                                            style: SL.manrope(13, weight: FontWeight.w700)),
                                      ),
                                      GestureDetector(
                                        onTap: () => calendar.remove(calendar.blocked[i]),
                                        child: const Icon(Icons.close_rounded, size: 17, color: SL.hint),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 14),
                  SLCard(
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: SL.teal.withValues(alpha: .09),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Icon(Icons.beach_access_outlined,
                              size: 18, color: SL.teal),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Vacation Mode',
                                  style: SL.manrope(13.5, weight: FontWeight.w800)),
                              Text('Hide your profile from search',
                                  style: SL.manrope(11.5, color: SL.hint)),
                            ],
                          ),
                        ),
                        Switch(
                          value: _vacation,
                          activeThumbColor: SL.teal,
                          onChanged: (v) {
                            setState(() => _vacation = v);
                            slSnack(context,
                                v ? 'Vacation mode on — profile hidden' : 'Vacation mode off');
                          },
                        ),
                      ],
                    ),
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
