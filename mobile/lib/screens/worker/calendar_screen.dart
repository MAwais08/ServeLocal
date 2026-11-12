import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

const _weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _iso(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _displayLabel(DateTime d) => '${_weekdayNames[d.weekday - 1]}, ${_monthNames[d.month - 1]} ${d.day}';

String _formatTime12h(String hhmm) {
  final parts = hhmm.split(':');
  var h = int.parse(parts[0]);
  final m = parts[1];
  final period = h >= 12 ? 'PM' : 'AM';
  h %= 12;
  if (h == 0) h = 12;
  return '$h:$m $period';
}

TimeOfDay _timeOfDayFromHHmm(String hhmm) {
  final parts = hhmm.split(':');
  return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
}

String _hhmmFromTimeOfDay(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

List<WorkingHoursDay> _defaultWorkingHours() => [
      for (var w = 1; w <= 7; w++)
        WorkingHoursDay(
          weekday: w,
          isOpen: w != 7,
          startTime: w == 7 ? null : (w == 6 ? '10:00' : '09:00'),
          endTime: w == 7 ? null : (w == 6 ? '16:00' : '18:00'),
        ),
    ];

/// V — Worker · Calendar.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<BookingController>().loadBookings();
        context.read<CalendarController>().ensureLoaded();
      }
    });
  }

  DateTime? _selected;

  bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  List<Booking> _jobsOn(List<Booking> bookings, DateTime day) {
    final list = bookings.where((b) {
      final d = b.scheduledAt?.toLocal();
      return d != null && _sameDay(d, day);
    }).toList();
    list.sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));
    return list;
  }

  /// One day in the strip: tap to see that day's jobs below. Filled = selected, ring = today, dot = has jobs.
  Widget _dayCell(DateTime day, List<Booking> upcoming, DateTime today) {
    final selected = _sameDay(day, _selected ?? today);
    final isToday = _sameDay(day, today);
    final hasJob = _jobsOn(upcoming, day).isNotEmpty;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _selected = day),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? SL.teal : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: selected ? null : Border.all(color: isToday ? SL.teal : SL.border, width: isToday ? 1.4 : 1),
        ),
        child: Column(
          children: [
            Text(_weekdayNames[day.weekday - 1],
                style: SL.manrope(9.5,
                    weight: FontWeight.w700, color: selected ? Colors.white.withValues(alpha: .8) : SL.hint)),
            const SizedBox(height: 2),
            Text('${day.day}', style: SL.sora(14, color: selected ? Colors.white : SL.ink)),
            const SizedBox(height: 4),
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hasJob ? (selected ? Colors.white : SL.teal) : Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayDetail(BuildContext context, List<Booking> upcoming, DateTime day) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final jobs = _jobsOn(upcoming, day);
    final title = '${_weekdayNames[day.weekday - 1]} ${day.day} ${months[day.month - 1]}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: SL.sora(15.5))),
            if (jobs.isNotEmpty)
              Text('${jobs.length} job${jobs.length == 1 ? '' : 's'}',
                  style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.tealDeep)),
          ],
        ),
        const SizedBox(height: 10),
        if (jobs.isEmpty)
          SLCard(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: SL.teal.withValues(alpha: .1), borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.event_available_rounded, size: 22, color: SL.tealDeep),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('No jobs this day', style: SL.manrope(13.5, weight: FontWeight.w800)),
                      const SizedBox(height: 2),
                      Text('Clients can book you within your working hours.',
                          style: SL.manrope(12, color: SL.muted, height: 1.35)),
                    ],
                  ),
                ),
              ],
            ),
          )
        else
          for (final b in jobs) ...[
            SLCard(
              padding: const EdgeInsets.all(14),
              onTap: () => Navigator.pushNamed(context, Routes.workerJobDetail, arguments: b),
              child: Row(
                children: [
                  Container(
                    width: 74,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: SL.teal.withValues(alpha: .1), borderRadius: BorderRadius.circular(14)),
                    child: Text(b.timeLabel.split(' ').take(2).join(' '),
                        style: SL.sora(12.5, weight: FontWeight.w800, color: SL.tealDeep)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(b.service, maxLines: 1, overflow: TextOverflow.ellipsis, style: SL.manrope(13.5, weight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(b.clientName, maxLines: 1, overflow: TextOverflow.ellipsis, style: SL.manrope(12, color: SL.muted)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, size: 20, color: SL.hint),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }

  Future<void> _blockDates(BuildContext context) async {
    final calendar = context.read<CalendarController>();
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final blockable = [for (var i = 0; i < 14; i++) todayDate.add(Duration(days: i))];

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
                  for (final d in blockable)
                    SLPill(
                      _displayLabel(d),
                      selected: calendar.isBlocked(_iso(d)),
                      onTap: () async {
                        final ok = await calendar.toggle(_iso(d));
                        if (!ok && ctx.mounted) {
                          slSnack(ctx, calendar.errorMessage ?? 'Could not update that date',
                              icon: Icons.error_outline);
                        }
                      },
                    ),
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

  Future<void> _editWorkingHours(BuildContext context) async {
    final calendar = context.read<CalendarController>();
    final source = calendar.workingHours.isNotEmpty ? calendar.workingHours : _defaultWorkingHours();
    final draft = [
      for (final d in source)
        WorkingHoursDay(weekday: d.weekday, isOpen: d.isOpen, startTime: d.startTime, endTime: d.endTime),
    ]..sort((a, b) => a.weekday.compareTo(b.weekday));

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.viewInsetsOf(ctx).bottom + 22),
        child: StatefulBuilder(
          builder: (ctx, setSheet) {
            Future<void> pickTime(WorkingHoursDay day, {required bool isStart}) async {
              final initial = isStart
                  ? (day.startTime != null ? _timeOfDayFromHHmm(day.startTime!) : const TimeOfDay(hour: 9, minute: 0))
                  : (day.endTime != null ? _timeOfDayFromHHmm(day.endTime!) : const TimeOfDay(hour: 17, minute: 0));
              final picked = await showTimePicker(context: ctx, initialTime: initial);
              if (picked == null) return;
              setSheet(() {
                if (isStart) {
                  day.startTime = _hhmmFromTimeOfDay(picked);
                } else {
                  day.endTime = _hhmmFromTimeOfDay(picked);
                }
              });
            }

            return Column(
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
                Text('Working hours', style: SL.sora(17)),
                const SizedBox(height: 4),
                Text('Set when clients can book you, day by day.',
                    style: SL.manrope(12.5, color: SL.muted)),
                const SizedBox(height: 14),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.5),
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final day in draft) ...[
                          Row(
                            children: [
                              SizedBox(
                                width: 44,
                                child: Text(_weekdayNames[day.weekday - 1],
                                    style: SL.manrope(13, weight: FontWeight.w800)),
                              ),
                              Expanded(
                                child: day.isOpen
                                    ? Row(
                                        children: [
                                          GestureDetector(
                                            onTap: () => pickTime(day, isStart: true),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                              decoration: BoxDecoration(
                                                color: SL.bgSubtle,
                                                borderRadius: BorderRadius.circular(9),
                                              ),
                                              child: Text(_formatTime12h(day.startTime!),
                                                  style: SL.manrope(12, weight: FontWeight.w700)),
                                            ),
                                          ),
                                          const Padding(
                                            padding: EdgeInsets.symmetric(horizontal: 6),
                                            child: Text('–'),
                                          ),
                                          GestureDetector(
                                            onTap: () => pickTime(day, isStart: false),
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                              decoration: BoxDecoration(
                                                color: SL.bgSubtle,
                                                borderRadius: BorderRadius.circular(9),
                                              ),
                                              child: Text(_formatTime12h(day.endTime!),
                                                  style: SL.manrope(12, weight: FontWeight.w700)),
                                            ),
                                          ),
                                        ],
                                      )
                                    : Text('Closed', style: SL.manrope(12.5, color: SL.hint)),
                              ),
                              Switch(
                                value: day.isOpen,
                                activeThumbColor: SL.teal,
                                onChanged: (v) => setSheet(() {
                                  day.isOpen = v;
                                  if (v) {
                                    day.startTime ??= '09:00';
                                    day.endTime ??= '17:00';
                                  }
                                }),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SLPrimaryButton(
                  'Save',
                  onTap: () async {
                    final ok = await calendar.saveWorkingHours(draft);
                    if (!ctx.mounted) return;
                    if (ok) {
                      Navigator.pop(ctx);
                      if (context.mounted) slSnack(context, 'Working hours updated');
                    } else {
                      slSnack(ctx, calendar.errorMessage ?? 'Could not save working hours',
                          icon: Icons.error_outline);
                    }
                  },
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final upcoming = context.watch<BookingController>().upcoming;
    final calendar = context.watch<CalendarController>();
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final week = [for (var i = 0; i < 7; i++) todayDate.add(Duration(days: i))];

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
                      for (var i = 0; i < week.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(child: _dayCell(week[i], upcoming, todayDate)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 18),
                  _dayDetail(context, upcoming, _selected ?? todayDate),
                  const SizedBox(height: 22),
                  SLSectionHeader('Working hours',
                      size: 15.5, actionLabel: 'Edit', onAction: () => _editWorkingHours(context)),
                  const SizedBox(height: 10),
                  Builder(builder: (context) {
                    final hours = calendar.workingHours.isNotEmpty
                        ? (List.of(calendar.workingHours)..sort((a, b) => a.weekday.compareTo(b.weekday)))
                        : _defaultWorkingHours();
                    return Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: SL.cardShadow,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          for (var i = 0; i < hours.length; i++)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 15, vertical: 12),
                              decoration: BoxDecoration(
                                border: i == hours.length - 1
                                    ? null
                                    : const Border(
                                        bottom: BorderSide(color: SL.divider)),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(_weekdayNames[hours[i].weekday - 1],
                                        style:
                                            SL.manrope(13, weight: FontWeight.w800)),
                                  ),
                                  Text(
                                    hours[i].isOpen
                                        ? '${_formatTime12h(hours[i].startTime!)} – ${_formatTime12h(hours[i].endTime!)}'
                                        : 'Day off',
                                    style: !hours[i].isOpen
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
                    );
                  }),
                  const SizedBox(height: 14),
                  SLOutlineButton('＋ Block a Date', onTap: () => _blockDates(context)),
                  if (calendar.blocked.isNotEmpty)
                    Padding(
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
                                      child: Builder(builder: (context) {
                                        final parsed = DateTime.tryParse(calendar.blocked[i]);
                                        return Text(
                                            parsed != null ? _displayLabel(parsed) : calendar.blocked[i],
                                            style: SL.manrope(13, weight: FontWeight.w700));
                                      }),
                                    ),
                                    GestureDetector(
                                      onTap: () async {
                                        final ok = await calendar.remove(calendar.blocked[i]);
                                        if (!ok && context.mounted) {
                                          slSnack(context, calendar.errorMessage ?? 'Could not remove that date',
                                              icon: Icons.error_outline);
                                        }
                                      },
                                      child: const Icon(Icons.close_rounded, size: 17, color: SL.hint),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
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
                          value: calendar.vacationMode,
                          activeThumbColor: SL.teal,
                          onChanged: (v) async {
                            final ok = await calendar.setVacationMode(v);
                            if (!context.mounted) return;
                            if (ok) {
                              slSnack(context,
                                  v ? 'Vacation mode on — profile hidden' : 'Vacation mode off');
                            } else {
                              slSnack(context, calendar.errorMessage ?? 'Could not update vacation mode',
                                  icon: Icons.error_outline);
                            }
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
