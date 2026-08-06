import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// 04a — Booking · Date & Time. Dynamic real calendar date & custom time selection.
class BookingTimeScreen extends StatefulWidget {
  const BookingTimeScreen({super.key});

  @override
  State<BookingTimeScreen> createState() => _BookingTimeScreenState();
}

class _BookingTimeScreenState extends State<BookingTimeScreen> {
  static const _slots = ['8:00 AM', '9:00 AM', '10:30 AM', '12:00 PM', '1:30 PM', '3:00 PM'];

  late List<DateTime> _dynamicDates;
  int _selectedDateIdx = 0; // 0..4 for quick chips, -1 for custom date
  DateTime? _customDate;

  int _selectedSlotIdx = 1; // 0..5 for preset slots, -1 for custom time
  TimeOfDay? _customTimeOfDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _dynamicDates = List.generate(5, (i) => now.add(Duration(days: i)));
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _customDate ?? _dynamicDates[_selectedDateIdx < 0 ? 0 : _selectedDateIdx],
      firstDate: now,
      lastDate: now.add(const Duration(days: 90)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: SL.teal,
              onPrimary: Colors.white,
              onSurface: SL.ink,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _customDate = picked;
        _selectedDateIdx = -1;
      });
    }
  }

  Future<void> _pickCustomTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _customTimeOfDay ?? const TimeOfDay(hour: 10, minute: 0),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.light(
              primary: SL.teal,
              onPrimary: Colors.white,
              onSurface: SL.ink,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        _customTimeOfDay = picked;
        _selectedSlotIdx = -1;
      });
    }
  }

  void _continue() {
    final baseDate = _selectedDateIdx == -1
        ? (_customDate ?? DateTime.now())
        : _dynamicDates[_selectedDateIdx];

    int hour = 10;
    int minute = 0;

    if (_selectedSlotIdx == -1 && _customTimeOfDay != null) {
      hour = _customTimeOfDay!.hour;
      minute = _customTimeOfDay!.minute;
    } else {
      final slotStr = _slots[_selectedSlotIdx < 0 ? 0 : _selectedSlotIdx];
      final timeLower = slotStr.toLowerCase();
      final match = RegExp(r'(\d+)(?::(\d+))?').firstMatch(slotStr);
      if (match != null) {
        hour = int.parse(match.group(1)!);
        if (match.group(2) != null) {
          minute = int.parse(match.group(2)!);
        }
        if (timeLower.contains('pm') && hour < 12) hour += 12;
        if (timeLower.contains('am') && hour == 12) hour = 0;
      }
    }

    final finalDateTime = DateTime(baseDate.year, baseDate.month, baseDate.day, hour, minute);
    final dateLabel = '${_dayName(baseDate.weekday)}, ${_monthName(baseDate.month)} ${baseDate.day}';
    final timeLabel = _formatTime(hour, minute);

    context.read<BookingController>().update((d) {
      d.selectedDateTime = finalDateTime;
      d.dateLabel = dateLabel;
      d.timeLabel = timeLabel;
    });

    Navigator.pushNamed(context, Routes.bookingDetails);
  }

  String _dayName(int weekday) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[(weekday - 1) % 7];
  }

  String _monthName(int month) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return months[(month - 1) % 12];
  }

  String _formatTime(int hour, int minute) {
    final period = hour >= 12 ? 'PM' : 'AM';
    final h = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour);
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m $period';
  }

  String _formatTimeOfDay(TimeOfDay tod) {
    return _formatTime(tod.hour, tod.minute);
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
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.calendar_month_rounded, size: 18, color: SL.teal),
                                const SizedBox(width: 8),
                                Text('Select a Date', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                              ],
                            ),
                            InkWell(
                              onTap: _pickCustomDate,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                child: Row(
                                  children: [
                                    const Icon(Icons.date_range_rounded, size: 15, color: SL.teal),
                                    const SizedBox(width: 4),
                                    Text('Calendar', style: SL.manrope(12, weight: FontWeight.w700, color: SL.teal)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            for (var i = 0; i < _dynamicDates.length; i++) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => setState(() {
                                    _selectedDateIdx = i;
                                    _customDate = null;
                                  }),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(vertical: 13),
                                    decoration: BoxDecoration(
                                      color: _selectedDateIdx == i ? SL.teal : SL.bgSubtle,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                          color: _selectedDateIdx == i ? SL.teal : SL.border, width: 1.6),
                                      boxShadow: _selectedDateIdx == i ? SL.ctaShadow : null,
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          i == 0 ? 'Today' : (i == 1 ? 'Tomorrow' : _dayName(_dynamicDates[i].weekday)),
                                          style: SL.manrope(11,
                                              weight: FontWeight.w700,
                                              color: _selectedDateIdx == i
                                                  ? Colors.white.withValues(alpha: .85)
                                                  : SL.hint),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${_dynamicDates[i].day}',
                                          style: SL.sora(17,
                                              weight: FontWeight.w800,
                                              color: _selectedDateIdx == i ? Colors.white : SL.ink),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (_customDate != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: SL.teal.withValues(alpha: .1),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: SL.teal),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle_rounded, size: 16, color: SL.teal),
                                const SizedBox(width: 8),
                                Text(
                                  'Custom Date: ${_dayName(_customDate!.weekday)}, ${_monthName(_customDate!.month)} ${_customDate!.day}, ${_customDate!.year}',
                                  style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.tealDeep),
                                ),
                              ],
                            ),
                          ),
                        ],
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
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.access_time_filled_rounded, size: 18, color: SL.teal),
                                const SizedBox(width: 8),
                                Text('Available Time Slots', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                              ],
                            ),
                            InkWell(
                              onTap: _pickCustomTime,
                              borderRadius: BorderRadius.circular(8),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                child: Row(
                                  children: [
                                    const Icon(Icons.edit_calendar_rounded, size: 15, color: SL.teal),
                                    const SizedBox(width: 4),
                                    Text('Custom Time', style: SL.manrope(12, weight: FontWeight.w700, color: SL.teal)),
                                  ],
                                ),
                              ),
                            ),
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
                                onTap: () => setState(() {
                                  _selectedSlotIdx = i;
                                  _customTimeOfDay = null;
                                }),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _selectedSlotIdx == i ? SL.teal : Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: _selectedSlotIdx == i ? SL.teal : SL.border, width: 1.5),
                                    boxShadow: _selectedSlotIdx == i ? SL.cardShadow : null,
                                  ),
                                  child: Text(_slots[i],
                                      style: SL.sora(12,
                                          weight: FontWeight.w800,
                                          color: _selectedSlotIdx == i ? Colors.white : SL.label)),
                                ),
                              ),
                          ],
                        ),
                        if (_customTimeOfDay != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: SL.teal.withValues(alpha: .1),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: SL.teal),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.check_circle_rounded, size: 16, color: SL.teal),
                                const SizedBox(width: 8),
                                Text(
                                  'Custom Time: ${_formatTimeOfDay(_customTimeOfDay!)}',
                                  style: SL.manrope(12.5, weight: FontWeight.w700, color: SL.tealDeep),
                                ),
                              ],
                            ),
                          ),
                        ],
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

