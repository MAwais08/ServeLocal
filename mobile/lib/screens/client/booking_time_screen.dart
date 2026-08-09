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
  final ScrollController _dateStripController = ScrollController();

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

  @override
  void dispose() {
    _dateStripController.dispose();
    super.dispose();
  }

  void _pickCustomDate() {
    _showCalendarModal();
  }

  void _pickCustomTime() {
    _showCustomTimeSheet();
  }

  void _showCalendarModal() {
    final now = DateTime.now();
    DateTime viewMonth = DateTime(_dates[_selectedDateIdx].year, _dates[_selectedDateIdx].month, 1);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final daysInMonth = DateTime(viewMonth.year, viewMonth.month + 1, 0).day;
            final firstWeekday = DateTime(viewMonth.year, viewMonth.month, 1).weekday % 7;

            return Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + MediaQuery.of(ctx).padding.bottom),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Select Booking Date', style: SL.sora(16, weight: FontWeight.w800, color: SL.ink)),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20, color: SL.muted),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Month Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left_rounded, color: SL.teal),
                          onPressed: viewMonth.isAfter(DateTime(now.year, now.month, 1))
                              ? () => setModalState(() {
                                    viewMonth = DateTime(viewMonth.year, viewMonth.month - 1, 1);
                                  })
                              : null,
                        ),
                        Text(
                          '${_fullMonthNames[viewMonth.month - 1]} ${viewMonth.year}',
                          style: SL.sora(14, weight: FontWeight.w800, color: SL.tealDeep),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right_rounded, color: SL.teal),
                          onPressed: viewMonth.isBefore(DateTime(now.year, now.month + 3, 1))
                              ? () => setModalState(() {
                                    viewMonth = DateTime(viewMonth.year, viewMonth.month + 1, 1);
                                  })
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Weekday Labels
                    Row(
                      children: ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
                          .map((w) => Expanded(
                                child: Center(
                                  child: Text(w, style: SL.manrope(11, weight: FontWeight.w800, color: SL.muted)),
                                ),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 8),
                    // Calendar Days Grid
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: firstWeekday + daysInMonth,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 7,
                        childAspectRatio: 1.1,
                      ),
                      itemBuilder: (ctx, index) {
                        if (index < firstWeekday) return const SizedBox.shrink();
                        final day = index - firstWeekday + 1;
                        final dt = DateTime(viewMonth.year, viewMonth.month, day);
                        final today = DateTime(now.year, now.month, now.day);
                        final isBeforeToday = dt.isBefore(today);
                        final isSelected = _dates[_selectedDateIdx].year == dt.year &&
                            _dates[_selectedDateIdx].month == dt.month &&
                            _dates[_selectedDateIdx].day == dt.day;

                        return GestureDetector(
                          onTap: isBeforeToday
                              ? null
                              : () {
                                  setState(() {
                                    int existingIdx = _dates.indexWhere(
                                        (d) => d.year == dt.year && d.month == dt.month && d.day == dt.day);
                                    if (existingIdx != -1) {
                                      _selectedDateIdx = existingIdx;
                                    } else {
                                      _dates.add(dt);
                                      _dates.sort((a, b) => a.compareTo(b));
                                      _selectedDateIdx = _dates.indexWhere(
                                          (d) => d.year == dt.year && d.month == dt.month && d.day == dt.day);
                                    }
                                  });
                                  if (_dateStripController.hasClients) {
                                    _dateStripController.animateTo(
                                      (_selectedDateIdx * 72).toDouble(),
                                      duration: const Duration(milliseconds: 300),
                                      curve: Curves.easeOut,
                                    );
                                  }
                                  Navigator.pop(ctx);
                                },
                          child: Container(
                            margin: const EdgeInsets.all(3),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? SL.teal
                                  : (isBeforeToday ? SL.bgSubtle : Colors.transparent),
                              borderRadius: BorderRadius.circular(10),
                              border: isSelected ? Border.all(color: SL.teal, width: 1.5) : null,
                            ),
                            child: Text(
                              '$day',
                              style: SL.sora(12,
                                  weight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                  color: isSelected
                                      ? Colors.white
                                      : (isBeforeToday ? SL.hint : SL.ink)),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showCustomTimeSheet() {
    int selHour = 9;
    String selMinute = '00';
    String selPeriod = 'AM';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final formatted = '$selHour:$selMinute $selPeriod';

            return Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + MediaQuery.of(ctx).padding.bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Select Preferred Time', style: SL.sora(16, weight: FontWeight.w800, color: SL.ink)),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 20, color: SL.muted),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text('Select Hour', style: SL.manrope(12, weight: FontWeight.w800, color: SL.muted)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: List.generate(12, (i) {
                      final h = i + 1;
                      final isSel = selHour == h;
                      return GestureDetector(
                        onTap: () => setModalState(() => selHour = h),
                        child: Container(
                          width: 44,
                          height: 38,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSel ? SL.teal : SL.bgSubtle,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: isSel ? SL.teal : SL.border),
                          ),
                          child: Text('$h', style: SL.sora(12, weight: FontWeight.w800, color: isSel ? Colors.white : SL.ink)),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 14),
                  Text('Select Minute', style: SL.manrope(12, weight: FontWeight.w800, color: SL.muted)),
                  const SizedBox(height: 8),
                  Row(
                    children: ['00', '15', '30', '45'].map((m) {
                      final isSel = selMinute == m;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setModalState(() => selMinute = m),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSel ? SL.teal : SL.bgSubtle,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: isSel ? SL.teal : SL.border),
                            ),
                            child: Text(':$m', style: SL.sora(12, weight: FontWeight.w800, color: isSel ? Colors.white : SL.ink)),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 14),
                  Text('AM / PM', style: SL.manrope(12, weight: FontWeight.w800, color: SL.muted)),
                  const SizedBox(height: 8),
                  Row(
                    children: ['AM', 'PM'].map((p) {
                      final isSel = selPeriod == p;
                      return Expanded(
                        child: GestureDetector(
                          onTap: () => setModalState(() => selPeriod = p),
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSel ? SL.teal : SL.bgSubtle,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: isSel ? SL.teal : SL.border),
                            ),
                            child: Text(p, style: SL.sora(13, weight: FontWeight.w800, color: isSel ? Colors.white : SL.ink)),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  SLPrimaryButton(
                    'Set Custom Time ($formatted)',
                    onTap: () {
                      setState(() {
                        _customTime = formatted;
                        _selectedTime = formatted;
                      });
                      Navigator.pop(ctx);
                    },
                  ),
                ],
              ),
            );
          },
        );
      },
    );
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
                          controller: _dateStripController,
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

                  // Active Schedule Summary Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0F2F1),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: SL.teal.withValues(alpha: .3), width: 1.4),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                          child: const Icon(Icons.event_available_rounded, size: 18, color: SL.tealDeep),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Selected Schedule', style: SL.sora(12, weight: FontWeight.w800, color: SL.tealDeep)),
                              const SizedBox(height: 2),
                              Text(
                                '${_weekdayNames[selDate.weekday % 7]}, ${_monthNames[selDate.month - 1]} ${selDate.day}, ${selDate.year} at $_selectedTime',
                                style: SL.manrope(13, weight: FontWeight.w800, color: SL.ink),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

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
