import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme.dart';
import 'common.dart';
import 'motion.dart';

/// Dark "ink header" chrome shared by every screen in the multi-step Book Now
/// flow (and its branch screens) — back button, title/subtitle, and an
/// optional N-segment progress bar. Matches the warm-paper + dark-header
/// system already used by the Bookings tab (see bookings_screen.dart).
class SLFlowHeader extends StatelessWidget {
  const SLFlowHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.onBack,
    this.totalSteps = 0,
    this.currentStep = 1,
  });

  final String title;
  final String subtitle;
  final VoidCallback? onBack;

  /// Number of progress segments to draw; 0 hides the bar entirely (used by
  /// branch screens that aren't part of the numbered 3-step flow).
  final int totalSteps;

  /// 1-indexed — segments before this fill solid white.
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
      child: DecoratedBox(
        decoration: const BoxDecoration(gradient: SL.inkHeaderGradient),
        child: CustomPaint(
          painter: const SLDottedTexturePainter(),
          child: Padding(
            padding: EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 14, 22, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: onBack ?? () => Navigator.maybePop(context),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .14),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 16),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: SL.sora(17, spacing: -.3, color: Colors.white),
                          ),
                          const SizedBox(height: 3),
                          Text(subtitle, style: SL.manrope(12, color: const Color(0xFFB9C9CD))),
                        ],
                      ),
                    ),
                  ],
                ),
                if (totalSteps > 0) ...[
                  const SizedBox(height: 15),
                  Row(
                    children: [
                      for (var i = 0; i < totalSteps; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: Container(
                            height: 4,
                            decoration: BoxDecoration(
                              color: i < currentStep ? Colors.white : Colors.white.withValues(alpha: .25),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum SLAccordionState { done, active, locked }

/// One section of the Step-2 "progressive accordion" — collapsed+done (green
/// check, value, Edit link), expanded+active (teal border, numbered badge,
/// content), or collapsed+locked (dimmed, muted number, chevron). Exactly one
/// section is active at a time; the caller owns that invariant.
class SLAccordionSection extends StatefulWidget {
  const SLAccordionSection({
    super.key,
    required this.state,
    required this.index,
    required this.title,
    this.doneLabel,
    this.doneValue,
    this.onEdit,
    this.onLockedTap,
    this.child,
  });

  final SLAccordionState state;
  final int index;
  final String title;
  final String? doneLabel;
  final String? doneValue;
  final VoidCallback? onEdit;
  final VoidCallback? onLockedTap;
  final Widget? child;

  @override
  State<SLAccordionSection> createState() => _SLAccordionSectionState();
}

class _SLAccordionSectionState extends State<SLAccordionSection> {
  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: SizeTransition(
            sizeFactor: CurvedAnimation(parent: animation, curve: Curves.easeOut),
            alignment: Alignment.topCenter,
            child: child,
          ),
        ),
        child: KeyedSubtree(
          key: ValueKey('${widget.state.name}_${widget.index}'),
          child: switch (widget.state) {
            SLAccordionState.done => _doneRow(),
            SLAccordionState.locked => _lockedRow(),
            SLAccordionState.active => _activeCard(),
          },
        ),
      ),
    );
  }

  Widget _doneRow() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: SL.cardShadow,
        ),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(color: Color(0xFFE4F6EA), shape: BoxShape.circle),
              child: const Icon(Icons.check_rounded, size: 14, color: SL.green),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.doneLabel != null)
                    Text(widget.doneLabel!, style: SL.manrope(10, weight: FontWeight.w600, color: SL.hint)),
                  Text(
                    widget.doneValue ?? widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SL.sora(12.5, color: SL.ink),
                  ),
                ],
              ),
            ),
            if (widget.onEdit != null)
              GestureDetector(
                onTap: widget.onEdit,
                child: Text('Edit', style: SL.manrope(10.5, weight: FontWeight.w800, color: SL.tealText)),
              ),
          ],
        ),
      );

  Widget _lockedRow() => Opacity(
        opacity: .5,
        child: GestureDetector(
          onTap: widget.onLockedTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: SL.bgSubtle, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: const BoxDecoration(color: Color(0xFFEFE8DA), shape: BoxShape.circle),
                  child: Center(child: Text('${widget.index}', style: SL.sora(11, color: SL.faint))),
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(widget.title, style: SL.sora(12.5, color: SL.hint))),
                const Icon(Icons.chevron_right_rounded, size: 16, color: SL.faint),
              ],
            ),
          ),
        ),
      );

  Widget _activeCard() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(SL.rCardLg),
          border: Border.all(color: SL.teal.withValues(alpha: .35), width: 1.4),
          boxShadow: SL.cardShadowLg,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(color: SL.teal, shape: BoxShape.circle),
                  child: Center(child: Text('${widget.index}', style: SL.sora(11, color: Colors.white))),
                ),
                const SizedBox(width: 9),
                Expanded(child: Text(widget.title, style: SL.sora(13.5, color: SL.ink))),
              ],
            ),
            if (widget.child != null) ...[const SizedBox(height: 12), widget.child!],
          ],
        ),
      );
}


/// Bottom bar pinned under the Step-2 accordion (replaces the tab bar during
/// the flow) — a running "SO FAR" summary on the left, a compact gradient
/// Continue button on the right. Keeps the multi-step form from feeling like
/// blind data entry.
class SLStickyContinueBar extends StatelessWidget {
  const SLStickyContinueBar({super.key, required this.summary, required this.ctaLabel, this.onTap});

  final String summary;
  final String ctaLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFEAF0F0), width: 1)),
        boxShadow: [BoxShadow(color: Color(0x18082C34), blurRadius: 24, offset: Offset(0, -8))],
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, bottom > 0 ? bottom : 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // SO FAR summary — full width, never truncated by button
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5F4),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text('SO FAR', style: SL.manrope(9, weight: FontWeight.w800, color: SL.tealDeep)),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: SL.sora(11.5, color: SL.ink),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // Full-width primary CTA
            GestureDetector(
              onTap: onTap,
              child: Opacity(
                opacity: onTap == null ? .5 : 1,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: SL.tealButtonGradient,
                    borderRadius: BorderRadius.circular(SL.rBtn),
                    boxShadow: SL.ctaShadow,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(ctaLabel, style: SL.sora(13, weight: FontWeight.w700, color: Colors.white)),
                      const SizedBox(width: 6),
                      const Icon(Icons.arrow_forward_rounded, size: 15, color: Colors.white),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// Opens the full-screen-over-scrim Date Picker sheet (calendar-chip "More"
/// entry point on Step 1). Returns the confirmed date, or null if dismissed.
Future<DateTime?> showBookingDatePickerSheet(
  BuildContext context, {
  required DateTime initialMonth,
  DateTime? selectedDate,
  DateTime? minDate,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _DatePickerSheet(initialMonth: initialMonth, selectedDate: selectedDate, minDate: minDate),
  );
}

class _DatePickerSheet extends StatefulWidget {
  const _DatePickerSheet({required this.initialMonth, this.selectedDate, this.minDate});
  final DateTime initialMonth;
  final DateTime? selectedDate;
  final DateTime? minDate;

  @override
  State<_DatePickerSheet> createState() => _DatePickerSheetState();
}

class _DatePickerSheetState extends State<_DatePickerSheet> {
  late DateTime _month;
  DateTime? _selected;

  static const _weekdayHeaders = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];
  static const _monthNames = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  static const _shortWeekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _shortMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  void initState() {
    super.initState();
    _month = DateTime(widget.initialMonth.year, widget.initialMonth.month);
    _selected = widget.selectedDate;
  }

  bool _isPast(DateTime day) {
    final min = widget.minDate ?? DateTime.now();
    final minDay = DateTime(min.year, min.month, min.day);
    return day.isBefore(minDay);
  }

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final leadingBlanks = DateTime(_month.year, _month.month, 1).weekday % 7;

    return Container(
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      padding: EdgeInsets.fromLTRB(22, 14, 22, MediaQuery.paddingOf(context).bottom + 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 4.5,
            decoration: BoxDecoration(color: const Color(0xFFE3DFD3), borderRadius: BorderRadius.circular(99)),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Text('Select a Date', style: SL.sora(18, color: SL.ink))),
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(color: SL.bgSubtle, shape: BoxShape.circle),
                  child: const Icon(Icons.close_rounded, size: 16, color: SL.body),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _navBtn(Icons.chevron_left_rounded, () => setState(() => _month = DateTime(_month.year, _month.month - 1))),
              Text('${_monthNames[_month.month - 1]} ${_month.year}', style: SL.sora(14, color: SL.ink)),
              _navBtn(Icons.chevron_right_rounded, () => setState(() => _month = DateTime(_month.year, _month.month + 1))),
            ],
          ),
          const SizedBox(height: 14),
          GridView.count(
            padding: EdgeInsets.zero,
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (final h in _weekdayHeaders) Center(child: Text(h, style: SL.sora(10, color: SL.faint))),
              for (var i = 0; i < leadingBlanks; i++) const SizedBox.shrink(),
              for (var d = 1; d <= daysInMonth; d++) _dayCell(DateTime(_month.year, _month.month, d)),
            ],
          ),
          const SizedBox(height: 16),
          SLPrimaryButton(
            _selected == null ? 'Select a date' : 'Confirm — ${_fmt(_selected!)}',
            onTap: _selected == null ? null : () => Navigator.pop(context, _selected),
          ),
        ],
      ),
    );
  }

  Widget _navBtn(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          decoration: const BoxDecoration(color: SL.bgSubtle, shape: BoxShape.circle),
          child: Icon(icon, size: 18, color: SL.teal),
        ),
      );

  Widget _dayCell(DateTime day) {
    final past = _isPast(day);
    final sel = _selected != null &&
        _selected!.year == day.year &&
        _selected!.month == day.month &&
        _selected!.day == day.day;
    return Center(
      child: GestureDetector(
        onTap: past ? null : () => setState(() => _selected = day),
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: sel ? SL.tealButtonGradient : null,
            boxShadow: sel ? [BoxShadow(color: SL.teal.withValues(alpha: .4), blurRadius: 10, offset: const Offset(0, 4))] : null,
          ),
          child: Text(
            '${day.day}',
            style: sel
                ? SL.sora(13, color: Colors.white)
                : (past
                    ? SL.manrope(12, weight: FontWeight.w600, color: SL.faint)
                    : SL.manrope(12, weight: FontWeight.w700, color: SL.ink)),
          ),
        ),
      ),
    );
  }

  String _fmt(DateTime d) => '${_shortWeekdays[d.weekday - 1]}, ${_shortMonths[d.month - 1]} ${d.day}';
}

/// Opens the full-screen-over-scrim wheel Time Picker sheet ("Custom Time"
/// entry point on Step 1). Returns a formatted "H:MM AM/PM" string, or null
/// if dismissed.
Future<String?> showBookingTimePickerSheet(
  BuildContext context, {
  required String dateLabel,
  String? noticeText,
  String initialTime = '9:00 AM',
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _TimePickerSheet(dateLabel: dateLabel, noticeText: noticeText, initialTime: initialTime),
  );
}

class _TimePickerSheet extends StatefulWidget {
  const _TimePickerSheet({required this.dateLabel, this.noticeText, required this.initialTime});
  final String dateLabel;
  final String? noticeText;
  final String initialTime;

  @override
  State<_TimePickerSheet> createState() => _TimePickerSheetState();
}

class _TimePickerSheetState extends State<_TimePickerSheet> {
  static const _hours = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '10', '11', '12'];
  static const _minutes = ['00', '15', '30', '45'];
  static const _periods = ['AM', 'PM'];

  late final FixedExtentScrollController _hourCtl;
  late final FixedExtentScrollController _minCtl;
  late final FixedExtentScrollController _periodCtl;
  late int _hourIdx, _minIdx, _periodIdx;

  @override
  void initState() {
    super.initState();
    final parsed = _parse(widget.initialTime);
    _hourIdx = parsed.$1;
    _minIdx = parsed.$2;
    _periodIdx = parsed.$3;
    _hourCtl = FixedExtentScrollController(initialItem: _hourIdx);
    _minCtl = FixedExtentScrollController(initialItem: _minIdx);
    _periodCtl = FixedExtentScrollController(initialItem: _periodIdx);
  }

  (int, int, int) _parse(String t) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})\s*(AM|PM)$', caseSensitive: false).firstMatch(t.trim());
    if (m == null) return (7, 0, 0);
    final h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2)!);
    final period = m.group(3)!.toUpperCase();
    final hourIdx = (h % 12 == 0 ? 12 : h % 12) - 1;
    final minIdx = _minutes.indexOf(min.toString().padLeft(2, '0'));
    return (hourIdx, minIdx < 0 ? 0 : minIdx, period == 'PM' ? 1 : 0);
  }

  String get _formatted => '${_hours[_hourIdx]}:${_minutes[_minIdx]} ${_periods[_periodIdx]}';

  @override
  void dispose() {
    _hourCtl.dispose();
    _minCtl.dispose();
    _periodCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      padding: EdgeInsets.fromLTRB(22, 14, 22, MediaQuery.paddingOf(context).bottom + 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 4.5,
            decoration: BoxDecoration(color: const Color(0xFFE3DFD3), borderRadius: BorderRadius.circular(99)),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: Text('Custom Time', style: SL.sora(18, color: SL.ink))),
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(color: SL.bgSubtle, shape: BoxShape.circle),
                  child: const Icon(Icons.close_rounded, size: 16, color: SL.body),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Align(alignment: Alignment.centerLeft, child: Text(widget.dateLabel, style: SL.manrope(12, color: SL.hint))),
          SizedBox(
            height: 150,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  height: 42,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE3F1F0),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: SL.teal.withValues(alpha: .3), width: 1.4),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _wheel(_hours, _hourCtl, _hourIdx, (i) => setState(() => _hourIdx = i)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: Text(':', style: SL.sora(21, color: SL.tealText)),
                    ),
                    _wheel(_minutes, _minCtl, _minIdx, (i) => setState(() => _minIdx = i)),
                    const SizedBox(width: 6),
                    _wheel(_periods, _periodCtl, _periodIdx, (i) => setState(() => _periodIdx = i)),
                  ],
                ),
              ],
            ),
          ),
          if (widget.noticeText != null) ...[
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              decoration: BoxDecoration(color: const Color(0xFFFDF0DC), borderRadius: BorderRadius.circular(12)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.info_rounded, size: 16, color: SL.amber),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(widget.noticeText!, style: SL.manrope(11.5, weight: FontWeight.w600, color: const Color(0xFF8A5A2E))),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          SLPrimaryButton('Set Time — $_formatted', onTap: () => Navigator.pop(context, _formatted)),
        ],
      ),
    );
  }

  Widget _wheel(List<String> values, FixedExtentScrollController ctl, int selectedIndex, ValueChanged<int> onChanged) {
    return SizedBox(
      width: 46,
      height: 150,
      child: ListWheelScrollView.useDelegate(
        controller: ctl,
        itemExtent: 30,
        diameterRatio: 1.3,
        physics: const FixedExtentScrollPhysics(),
        onSelectedItemChanged: onChanged,
        childDelegate: ListWheelChildBuilderDelegate(
          childCount: values.length,
          builder: (context, i) {
            final selected = i == selectedIndex;
            return Center(
              child: Text(
                values[i],
                style: selected
                    ? SL.sora(21, color: SL.tealText)
                    : SL.manrope(15, weight: FontWeight.w700, color: SL.hint),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// "You requested" (struck-through) vs. "$pro proposes" comparison card shown
/// on the proposal-response branch screen.
class SLProposedTimeCompareCard extends StatelessWidget {
  const SLProposedTimeCompareCard({super.key, required this.requestedLabel, required this.proposedLabel, this.proName});

  final String requestedLabel;
  final String proposedLabel;
  final String? proName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), boxShadow: SL.cardShadow),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('You requested', style: SL.manrope(11, weight: FontWeight.w600, color: SL.hint)),
              Text(
                requestedLabel,
                style: SL.manrope(12, weight: FontWeight.w700, color: SL.hint).copyWith(decoration: TextDecoration.lineThrough),
              ),
            ],
          ),
          const Divider(height: 21, color: SL.divider),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${proName ?? 'Pro'} proposes', style: SL.sora(11, color: SL.tealText)),
              Text(proposedLabel, style: SL.sora(14, color: SL.tealText)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Real-time-failure sheet shown when the backend rejects a booking request
/// because someone else took the slot first — surfaces on top of whatever
/// screen triggered the submit (typically Review). Returns the newly-picked
/// alternate time, or null if dismissed.
Future<String?> showSlotConflictSheet(
  BuildContext context, {
  required String conflictLabel,
  required List<String> alternateTimes,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _SlotConflictSheet(conflictLabel: conflictLabel, alternateTimes: alternateTimes),
  );
}

class _SlotConflictSheet extends StatefulWidget {
  const _SlotConflictSheet({required this.conflictLabel, required this.alternateTimes});
  final String conflictLabel;
  final List<String> alternateTimes;

  @override
  State<_SlotConflictSheet> createState() => _SlotConflictSheetState();
}

class _SlotConflictSheetState extends State<_SlotConflictSheet> {
  String? _picked;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      padding: EdgeInsets.fromLTRB(22, 18, 22, MediaQuery.paddingOf(context).bottom + 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4.5,
              decoration: BoxDecoration(color: const Color(0xFFE3DFD3), borderRadius: BorderRadius.circular(99)),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: SL.coralBg,
              border: Border.all(color: const Color(0xFFEAC7B3)),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.error_rounded, size: 19, color: SL.coral),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('This time slot was just booked', style: SL.sora(13.5, color: SL.coralDeep)),
                      const SizedBox(height: 4),
                      Text(widget.conflictLabel, style: SL.manrope(12, color: const Color(0xFF8A5A46), height: 1.45)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in widget.alternateTimes)
                GestureDetector(
                  onTap: () => setState(() => _picked = t),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: _picked == t ? SL.tealButtonGradient : null,
                      color: _picked == t ? null : Colors.white,
                      border: _picked == t ? null : Border.all(color: SL.border, width: 1.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(t, style: SL.sora(12, color: _picked == t ? Colors.white : SL.label)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SLPrimaryButton(
            'Confirm New Time & Continue',
            onTap: _picked == null ? null : () => Navigator.pop(context, _picked),
          ),
        ],
      ),
    );
  }
}

/// Fires an app-wide "pro accepted" toast into [overlay], independent of
/// whatever screen is currently on top. Auto-dismisses after 5s; tapping the
/// card body (not the ×) calls [onTap] before dismissing.
void showBookingAcceptedToast(
  OverlayState overlay, {
  required String proName,
  required String whenLabel,
  required VoidCallback onTap,
}) {
  late OverlayEntry entry;
  void remove() {
    if (entry.mounted) entry.remove();
  }

  entry = OverlayEntry(
    builder: (context) => _BookingAcceptedToast(
      proName: proName,
      whenLabel: whenLabel,
      onTap: () {
        remove();
        onTap();
      },
      onClose: remove,
    ),
  );
  overlay.insert(entry);
  Future.delayed(const Duration(seconds: 5), remove);
}

class _BookingAcceptedToast extends StatelessWidget {
  const _BookingAcceptedToast({required this.proName, required this.whenLabel, required this.onTap, required this.onClose});
  final String proName;
  final String whenLabel;
  final VoidCallback onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.paddingOf(context).top + 12,
      left: 14,
      right: 14,
      child: Material(
        color: Colors.transparent,
        child: GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              color: const Color(0xFF12232A),
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 34, offset: Offset(0, 16))],
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(gradient: SL.tealButtonGradient, shape: BoxShape.circle),
                  child: const Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$proName confirmed your booking!',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SL.sora(12.5, color: Colors.white),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        '$whenLabel · Tap to view',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: SL.manrope(10.5, color: const Color(0xFFB9C9CD)),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: onClose,
                  child: const Icon(Icons.close_rounded, size: 16, color: Color(0xFF8A97A0)),
                ),
              ],
            ),
          ),
        ),
      ),
    )
        .animate()
        .fadeIn(duration: slMotion(context, 260.ms))
        .slideY(begin: -.3, end: 0, curve: Curves.easeOut, duration: slMotion(context, 320.ms));
  }
}
