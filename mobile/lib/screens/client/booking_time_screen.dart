import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/booking_flow.dart';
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

  // Categorized time slots from availability endpoint
  List<String> _morningSlots = ['8:00 AM', '9:30 AM', '11:00 AM'];
  List<String> _afternoonSlots = ['12:30 PM', '2:00 PM', '3:30 PM'];
  List<String> _eveningSlots = ['5:00 PM', '6:30 PM'];
  bool _loadingSlots = false;
  // The worker's zone and its UTC offset on the selected date, from the availability call.
  String? _zone;
  int? _offsetMin;

  late String _selectedTime;
  String? _customTime;

  static const List<String> _weekdayNames = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
  static const List<String> _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const List<String> _fullMonthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

  String _format24to12(String slot24) {
    final parts = slot24.split(':');
    if (parts.length < 2) return slot24;
    int h = int.tryParse(parts[0]) ?? 0;
    final m = parts[1].padLeft(2, '0');
    final period = h >= 12 ? 'PM' : 'AM';
    final displayH = h % 12 == 0 ? 12 : h % 12;
    return '$displayH:$m $period';
  }

  Future<void> _fetchSlots() async {
    final pro = context.read<BookingController>().draft.pro;
    final workerId = pro?.id;
    final d = _selectedDate;
    final dateYmd = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    if (workerId == null || workerId.isEmpty) {
      _morningSlots = ['8:00 AM', '9:30 AM', '11:00 AM'];
      _afternoonSlots = ['12:30 PM', '2:00 PM', '3:30 PM'];
      _eveningSlots = ['5:00 PM', '6:30 PM'];
      _reconcileSelectedTime();
      return;
    }

    setState(() => _loadingSlots = true);
    try {
      final avail = await context.read<BookingController>().getWorkerAvailability(workerId, dateYmd);
      final rawSlots = avail.slots;
      final mList = <String>[];
      final aList = <String>[];
      final eList = <String>[];

      for (final raw in rawSlots) {
        final parts = raw.split(':');
        final h = int.tryParse(parts[0]) ?? 0;
        final slot12 = _format24to12(raw);
        if (h < 12) {
          mList.add(slot12);
        } else if (h < 17) {
          aList.add(slot12);
        } else {
          eList.add(slot12);
        }
      }

      if (mounted) {
        setState(() {
          _zone = avail.timeZone;
          _offsetMin = avail.utcOffsetMinutes;
          _morningSlots = mList;
          _afternoonSlots = aList;
          _eveningSlots = eList;
          _loadingSlots = false;
          _reconcileSelectedTime();
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingSlots = false);
    }
  }

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _dates = List.generate(14, (i) => today.add(Duration(days: i)));
    // Nothing is preselected: the summary bar must not show a time the user never picked.
    _selectedTime = '';
    WidgetsBinding.instance.addPostFrameCallback((_) => _fetchSlots());
  }

  @override
  void dispose() {
    _dateStripController.dispose();
    super.dispose();
  }

  DateTime get _selectedDate => _dates[_selectedDateIdx];

  List<String> get _allSlots => [..._morningSlots, ..._afternoonSlots, ..._eveningSlots];

  /// Combines a "H:MM AM/PM" slot label with [date] into a concrete DateTime.
  DateTime _slotDateTime(String slot, DateTime date) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)$', caseSensitive: false).firstMatch(slot.trim());
    if (m == null) return date;
    var h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2)!);
    final period = m.group(3)!.toUpperCase();
    if (period == 'PM' && h != 12) h += 12;
    if (period == 'AM' && h == 12) h = 0;
    // Slots are the worker's wall clock: turn them into the exact instant so a phone
    // in any other zone books the right time. No offset yet = device-local fallback.
    final off = _offsetMin;
    if (off == null) return DateTime(date.year, date.month, date.day, h, min);
    return DateTime.utc(date.year, date.month, date.day, h, min).subtract(Duration(minutes: off));
  }

  /// A slot is disabled once it falls inside the pro's 2-hour minimum-notice
  /// window. Always false for any date beyond today, since the comparison is
  /// against wall-clock "now", not a hardcoded slot list.
  bool _isSlotDisabled(String slot) {
    final cutoff = DateTime.now().add(const Duration(hours: 2));
    return _slotDateTime(slot, _selectedDate).isBefore(cutoff);
  }

  /// First slot (in chronological order) that clears the notice window for
  /// the currently selected date, or null if every slot today is too soon.
  String? _earliestAvailableSlot() {
    for (final slot in _allSlots) {
      if (!_isSlotDisabled(slot)) return slot;
    }
    return null;
  }

  String _fmtClock(DateTime t) {
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m ${t.hour >= 12 ? 'PM' : 'AM'}';
  }

  /// Keeps the current selection valid after the selected date changes —
  /// jumps forward to the new date's earliest available slot if the
  /// previously-selected time now falls inside the notice window.
  void _reconcileSelectedTime() {
    if (_selectedTime.isEmpty) return;
    // A pick that is no longer offered (other day, or inside the notice window) is cleared, not silently moved.
    final offered = _allSlots.contains(_selectedTime) || _selectedTime == _customTime;
    if (!offered || _isSlotDisabled(_selectedTime)) _selectedTime = '';
  }

  Future<void> _pickCustomDate() async {
    final picked = await showBookingDatePickerSheet(
      context,
      initialMonth: DateTime(_selectedDate.year, _selectedDate.month),
      selectedDate: _selectedDate,
      minDate: DateTime.now(),
    );
    if (picked == null) return;
    setState(() {
      final existingIdx = _dates.indexWhere(
          (d) => d.year == picked.year && d.month == picked.month && d.day == picked.day);
      if (existingIdx != -1) {
        _selectedDateIdx = existingIdx;
      } else {
        _dates.add(picked);
        _dates.sort((a, b) => a.compareTo(b));
        _selectedDateIdx = _dates.indexWhere(
            (d) => d.year == picked.year && d.month == picked.month && d.day == picked.day);
      }
      _reconcileSelectedTime();
    });
    _fetchSlots();
    if (_dateStripController.hasClients) {
      _dateStripController.animateTo(
        (_selectedDateIdx * 72).toDouble(),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _pickCustomTime() async {
    final pro = context.read<BookingController>().draft.pro;
    final firstName = (pro?.name ?? 'Your pro').split(' ').first;
    final earliest = _earliestAvailableSlot();
    final dateLabel =
        '${_weekdayNames[_selectedDate.weekday % 7]}, ${_fullMonthNames[_selectedDate.month - 1]} ${_selectedDate.day}';
    final notice = earliest != null
        ? '$firstName needs 2 hrs notice — earliest today is $earliest.'
        : '$firstName needs 2 hrs notice — no more slots today.';

    final result = await showBookingTimePickerSheet(
      context,
      dateLabel: dateLabel,
      noticeText: notice,
      initialTime: _selectedTime.isNotEmpty ? _selectedTime : '9:00 AM',
    );
    if (result == null) return;

    // Enforce the 2-hour minimum-notice window on custom times too
    final cutoff = DateTime.now().add(const Duration(hours: 2));
    final picked = _slotDateTime(result, _selectedDate);
    if (picked.isBefore(cutoff)) {
      if (!mounted) return;
      slSnack(
        context,
        '$firstName needs at least 2 hrs notice. Please pick a later time.',
        icon: Icons.timer_off_outlined,
      );
      return;
    }

    setState(() {
      _customTime = result;
      _selectedTime = result;
    });
  }

  void _continue() {
    // Guard: a time must be selected
    if (_selectedTime.isEmpty) {
      slSnack(
        context,
        'Please select a time slot before continuing.',
        icon: Icons.error_outline,
      );
      return;
    }

    // Guard: selected time must clear the 2-hour minimum-notice window
    final cutoff = DateTime.now().add(const Duration(hours: 2));
    final resolved = _slotDateTime(_selectedTime, _selectedDate);
    if (resolved.isBefore(cutoff)) {
      slSnack(
        context,
        'That time is too soon — at least 2 hrs notice required. Pick a later slot.',
        icon: Icons.timer_off_outlined,
      );
      return;
    }

    final selDate = _selectedDate;
    final dayName = _weekdayNames[selDate.weekday % 7];
    final monthName = _monthNames[selDate.month - 1];
    final label = '$dayName, $monthName ${selDate.day}, ${selDate.year}';

    context.read<BookingController>().update((d) {
      d.dateLabel = label;
      d.timeLabel = _selectedTime;
      d.selectedDateTime = resolved;
      d.timeZone = _zone;
    });
    Navigator.pushNamed(context, Routes.bookingDetails);
  }

  Widget _dateChip(int i) {
    final selected = _selectedDateIdx == i;
    final isToday = i == 0;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedDateIdx = i;
        });
        _fetchSlots();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 58,
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          gradient: selected ? SL.tealButtonGradient : null,
          color: selected ? null : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: selected ? null : Border.all(color: SL.border, width: 1.4),
          boxShadow: selected ? SL.ctaShadow : null,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isToday) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: selected ? Colors.white.withValues(alpha: .25) : SL.teal.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'Today',
                  style: SL.manrope(8, weight: FontWeight.w800, color: selected ? Colors.white : SL.teal),
                ),
              ),
              const SizedBox(height: 3),
            ],
            Text(
              _weekdayNames[_dates[i].weekday % 7],
              style: SL.manrope(10.5,
                  weight: FontWeight.w700, color: selected ? Colors.white.withValues(alpha: .85) : SL.muted),
            ),
            const SizedBox(height: 3),
            Text(
              '${_dates[i].day}',
              style: SL.sora(15, weight: FontWeight.w800, color: selected ? Colors.white : SL.ink),
            ),
          ],
        ),
      ),
    );
  }

  Widget _calendarChip() {
    return GestureDetector(
      onTap: _pickCustomDate,
      child: Container(
        width: 54,
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: SL.border, width: 1.4),
          boxShadow: SL.cardShadow,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.calendar_month_rounded, size: 18, color: SL.teal),
            const SizedBox(height: 4),
            Text('More', style: SL.manrope(9, weight: FontWeight.w800, color: SL.tealDark)),
          ],
        ),
      ),
    );
  }

  Widget _timeChip(String slot) {
    final disabled = _isSlotDisabled(slot);
    final selected = !disabled && _selectedTime == slot;
    return GestureDetector(
      onTap: disabled
          ? null
          : () => setState(() {
                _selectedTime = slot;
                _customTime = null;
              }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          gradient: selected ? SL.tealButtonGradient : null,
          color: selected ? null : (disabled ? const Color(0xFFF1ECE1) : Colors.white),
          borderRadius: BorderRadius.circular(11),
          border: (selected || disabled) ? null : Border.all(color: SL.border, width: 1.4),
          boxShadow: selected ? SL.cardShadow : null,
        ),
        child: Text(
          slot,
          style: SL.sora(
            11.5,
            weight: FontWeight.w800,
            color: selected ? Colors.white : (disabled ? const Color(0xFFB9AF9C) : SL.label),
          ).copyWith(decoration: disabled ? TextDecoration.lineThrough : null),
        ),
      ),
    );
  }

  Widget _buildTimeCategory(IconData icon, String label, List<String> slots) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 13, bottom: 8),
          child: Row(
            children: [
              Icon(icon, size: 14, color: SL.muted),
              const SizedBox(width: 6),
              Text(label, style: SL.sora(10.5, weight: FontWeight.w800, color: SL.muted, spacing: .3)),
            ],
          ),
        ),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: slots.map(_timeChip).toList(),
        ),
      ],
    );
  }

  Widget _customTimeRow() {
    final selected = _customTime != null && _selectedTime == _customTime;
    return GestureDetector(
      onTap: _pickCustomTime,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: selected ? SL.tealButtonGradient : null,
          color: selected ? null : Colors.white,
          border: selected ? null : Border.all(color: SL.border, width: 1.4),
          borderRadius: BorderRadius.circular(12),
          boxShadow: selected ? SL.ctaShadow : SL.cardShadow,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? Icons.access_time_filled_rounded : Icons.access_time_rounded,
              size: 16,
              color: selected ? Colors.white : SL.tealDeep,
            ),
            const SizedBox(width: 8),
            Text(
              selected ? 'Custom Time: $_customTime' : 'Choose Custom Time',
              style: SL.sora(12, weight: FontWeight.w700, color: selected ? Colors.white : SL.tealDeep),
            ),
          ],
        ),
      ),
    );
  }

  Widget _noticeBanner() {
    final earliest = _earliestAvailableSlot();
    // Slots are in the pro's zone, so the clock must be too (the phone may be elsewhere).
    final off = _offsetMin;
    final now = off == null ? DateTime.now() : DateTime.now().toUtc().add(Duration(minutes: off));
    final text = "It's ${_fmtClock(now)}${off == null ? '' : ' for the pro'} — 2-hr notice needed, "
        '${earliest != null ? 'earliest is $earliest.' : 'no slots left today.'}';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(color: const Color(0xFFFDF0DC), borderRadius: BorderRadius.circular(12)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_rounded, size: 16, color: SL.amber),
          const SizedBox(width: 9),
          Expanded(
            child: Text(text, style: SL.manrope(11, weight: FontWeight.w600, color: const Color(0xFF8A5A2E))),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pro = context.read<BookingController>().draft.pro;
    final name = pro?.name ?? 'your pro';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.paperBg,
        body: Column(
          children: [
            SLFlowHeader(
              title: 'Book $name',
              subtitle: 'Step 1 of 3 · Date & time',
              totalSteps: 3,
              currentStep: 1,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(22, 20, 22, 12),
                children: [
                  // Select Date Section Card
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: SL.rCardLg,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.calendar_month_rounded, size: 18, color: SL.teal),
                            const SizedBox(width: 8),
                            Text('Select a Date', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                            const Spacer(),
                            Text(
                              '${_monthNames[_selectedDate.month - 1]} ${_selectedDate.year}',
                              style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.muted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 13),
                        SingleChildScrollView(
                          controller: _dateStripController,
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (var i = 0; i < _dates.length; i++) _dateChip(i),
                              _calendarChip(),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Select Time Slot Section Card
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: SL.rCardLg,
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
                        if (_loadingSlots)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Center(child: CircularProgressIndicator(color: SL.teal)),
                          )
                        else if (_morningSlots.isEmpty && _afternoonSlots.isEmpty && _eveningSlots.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                              child: Text(
                                'No slots available for this date. Please pick another date.',
                                style: SL.manrope(13, color: SL.muted),
                              ),
                            ),
                          )
                        else ...[
                          if (_morningSlots.isNotEmpty)
                            _buildTimeCategory(Icons.wb_twilight_rounded, 'MORNING', _morningSlots),
                          if (_afternoonSlots.isNotEmpty)
                            _buildTimeCategory(Icons.wb_sunny_rounded, 'AFTERNOON', _afternoonSlots),
                          if (_eveningSlots.isNotEmpty)
                            _buildTimeCategory(Icons.nights_stay_rounded, 'EVENING', _eveningSlots),
                        ],
                        const SizedBox(height: 13),
                        _customTimeRow(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Minimum-notice banner
                  _noticeBanner(),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SLStickyContinueBar(
          summary: _selectedTime.isEmpty
              ? 'Select a time slot to continue'
              : '${_weekdayNames[_selectedDate.weekday % 7]}, ${_monthNames[_selectedDate.month - 1]} ${_selectedDate.day}  ·  ${formatBookingTimeInZone(_selectedTime, _zone)}',
          ctaLabel: 'Continue to details',
          onTap: _continue,
        ),
      ),
    );
  }
}
