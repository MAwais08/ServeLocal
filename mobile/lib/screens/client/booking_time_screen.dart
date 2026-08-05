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
  late List<DateTime> _dates;
  int _selectedDateIdx = 0;

  // Categorized time slots
  static const List<String> _morningSlots = ['8:00 AM', '9:30 AM', '11:00 AM'];
  static const List<String> _afternoonSlots = ['12:30 PM', '2:00 PM', '3:30 PM'];
  static const List<String> _eveningSlots = ['5:00 PM', '6:30 PM'];

  String _selectedTime = '9:00 AM';
  String? _customTime;

  static const List<String> _weekdayNames = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  static const List<String> _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const List<String> _fullMonthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _dates = List.generate(14, (i) => today.add(Duration(days: i)));
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    DateTime initial = _dates[_selectedDateIdx];
    if (initial.isBefore(today)) {
      initial = today;
    }

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: today.add(const Duration(days: 90)),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(0.9),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: SL.teal,
                onPrimary: Colors.white,
                onSurface: SL.ink,
                surface: Colors.white,
              ),
              dialogTheme: const DialogThemeData(backgroundColor: Colors.white),
            ),
            child: child!,
          ),
        );
      },
    );
    if (picked != null) {
      final clean = DateTime(picked.year, picked.month, picked.day);
      setState(() {
        int existingIdx = _dates.indexWhere((d) => d.year == clean.year && d.month == clean.month && d.day == clean.day);
        if (existingIdx != -1) {
          _selectedDateIdx = existingIdx;
        } else {
          _dates.add(clean);
          _dates.sort((a, b) => a.compareTo(b));
          _selectedDateIdx = _dates.indexWhere((d) => d.year == clean.year && d.month == clean.month && d.day == clean.day);
        }
      });
    }
  }

  Future<void> _pickCustomTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(0.9),
          ),
          child: Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: SL.teal,
                onPrimary: Colors.white,
                onSurface: SL.ink,
                surface: Colors.white,
              ),
              timePickerTheme: TimePickerThemeData(
                backgroundColor: Colors.white,
                dialBackgroundColor: const Color(0xFFE0F2F1),
                dialHandColor: SL.teal,
                hourMinuteColor: const Color(0xFFE0F2F1),
                hourMinuteTextColor: SL.tealDeep,
                dayPeriodColor: const Color(0xFFE0F2F1),
                dayPeriodTextColor: SL.tealDeep,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
            ),
            child: child!,
          ),
        );
      },
    );
    if (picked != null) {
      final hour = picked.hourOfPeriod == 0 ? 12 : picked.hourOfPeriod;
      final minute = picked.minute.toString().padLeft(2, '0');
      final period = picked.period == DayPeriod.am ? 'AM' : 'PM';
      final formatted = '$hour:$minute $period';
      setState(() {
        _customTime = formatted;
        _selectedTime = formatted;
      });
    }
  }

  void _continue() {
    final selDate = _dates[_selectedDateIdx];
    final dayName = _weekdayNames[selDate.weekday % 7];
    final monthName = _monthNames[selDate.month - 1];
    final label = '$dayName, $monthName ${selDate.day}, ${selDate.year}';

    context.read<BookingController>().update((d) {
      d.dateLabel = label;
      d.timeLabel = _selectedTime;
    });
    Navigator.pushNamed(context, Routes.bookingDetails);
  }

  Widget _buildTimeCategory(String title, List<String> slots) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 8),
          child: Text(
            title,
            style: SL.manrope(12, weight: FontWeight.w800, color: SL.muted),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: slots.map((slot) {
            final isSelected = _selectedTime == slot;
            return GestureDetector(
              onTap: () => setState(() => _selectedTime = slot),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? SL.teal : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected ? SL.teal : SL.border,
                    width: 1.5,
                  ),
                  boxShadow: isSelected ? SL.cardShadow : null,
                ),
                child: Text(
                  slot,
                  style: SL.sora(12,
                      weight: FontWeight.w800,
                      color: isSelected ? Colors.white : SL.label),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.read<BookingController>().draft.pro;
    final name = pro?.name ?? 'your pro';
    final firstName = name.split(' ').first;
    final selDate = _dates[_selectedDateIdx];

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
                  // Select Date Section Card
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
                            GestureDetector(
                              onTap: _pickCustomDate,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE0F2F1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Pick Date 📅',
                                  style: SL.manrope(12, weight: FontWeight.w800, color: SL.tealDeep),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${_fullMonthNames[selDate.month - 1]} ${selDate.year}',
                          style: SL.manrope(12, weight: FontWeight.w700, color: SL.muted),
                        ),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (var i = 0; i < _dates.length; i++) ...[
                                GestureDetector(
                                  onTap: () => setState(() => _selectedDateIdx = i),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    width: 64,
                                    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                                    margin: const EdgeInsets.only(right: 8),
                                    decoration: BoxDecoration(
                                      color: _selectedDateIdx == i ? SL.teal : SL.bgSubtle,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color: _selectedDateIdx == i ? SL.teal : SL.border,
                                        width: 1.6,
                                      ),
                                      boxShadow: _selectedDateIdx == i ? SL.ctaShadow : null,
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        if (i == 0) ...[
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: _selectedDateIdx == i
                                                  ? Colors.white.withValues(alpha: .25)
                                                  : SL.teal.withValues(alpha: .12),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              'Today',
                                              style: SL.manrope(9,
                                                  weight: FontWeight.w800,
                                                  color: _selectedDateIdx == i ? Colors.white : SL.teal),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                        ],
                                        Text(
                                          _weekdayNames[_dates[i].weekday % 7],
                                          style: SL.manrope(11,
                                              weight: FontWeight.w700,
                                              color: _selectedDateIdx == i
                                                  ? Colors.white.withValues(alpha: .85)
                                                  : SL.hint),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${_dates[i].day}',
                                          style: SL.sora(16,
                                              weight: FontWeight.w800,
                                              color: _selectedDateIdx == i ? Colors.white : SL.ink),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              // Calendar Card at end of date strip
                              GestureDetector(
                                onTap: _pickCustomDate,
                                child: Container(
                                  width: 64,
                                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    color: SL.bgSubtle,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: SL.border, width: 1.6),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.calendar_month_rounded, size: 18, color: SL.teal),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Calendar 📅',
                                        textAlign: TextAlign.center,
                                        style: SL.manrope(10, weight: FontWeight.w700, color: SL.teal),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Select Time Slot Section Card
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
                        _buildTimeCategory('🌅 Morning', _morningSlots),
                        _buildTimeCategory('☀️ Afternoon', _afternoonSlots),
                        _buildTimeCategory('🌙 Evening', _eveningSlots),
                        const SizedBox(height: 14),
                        // Custom Time Button Row
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap: _pickCustomTime,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: (_customTime != null && _selectedTime == _customTime) ? SL.teal : SL.bgSubtle,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: (_customTime != null && _selectedTime == _customTime) ? SL.teal : SL.border,
                                      width: 1.5,
                                    ),
                                    boxShadow: (_customTime != null && _selectedTime == _customTime) ? SL.cardShadow : null,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.schedule_rounded,
                                        size: 16,
                                        color: (_customTime != null && _selectedTime == _customTime) ? Colors.white : SL.teal,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          _customTime != null && _selectedTime == _customTime
                                              ? 'Custom Time: $_customTime'
                                              : 'Custom Time 🕒',
                                          style: SL.sora(12,
                                              weight: FontWeight.w800,
                                              color: (_customTime != null && _selectedTime == _customTime) ? Colors.white : SL.teal),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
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
