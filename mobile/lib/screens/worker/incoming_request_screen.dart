import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/common.dart';

/// H — Worker · Incoming Booking Request. Driven by the shared BookingController:
/// the pro accepts, declines, or suggests a new time for a client's request.
class IncomingRequestScreen extends StatefulWidget {
  const IncomingRequestScreen({super.key});

  @override
  State<IncomingRequestScreen> createState() => _IncomingRequestScreenState();
}

class _IncomingRequestScreenState extends State<IncomingRequestScreen> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    final requests = context.watch<BookingController>().pendingRequests;
    if (_currentIndex >= requests.length && requests.isNotEmpty) {
      _currentIndex = requests.length - 1;
    }
    final b = requests.isNotEmpty ? requests[_currentIndex] : null;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Column(
          children: [
            _header(context, b, requests.length),
            Expanded(
              child: b == null
                  ? const SLEmptyState(
                      icon: Icons.inbox_outlined,
                      title: 'No new requests',
                      subtitle: 'New booking requests from clients will show up here.',
                    )
                  : _body(context, b),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, Booking? b, int count) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: SL.inkHeaderGradient,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(26)),
        child: CustomPaint(
          painter: const SLDottedTexturePainter(),
          child: Padding(
            padding: EdgeInsets.fromLTRB(22, MediaQuery.paddingOf(context).top + 16, 22, 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SLBackButton(),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(count > 1 ? 'New booking requests' : 'New booking request',
                              style: SL.sora(19, color: Colors.white, spacing: -.3)),
                          Text('Accept or decline below',
                              style: SL.manrope(12, color: Colors.white.withValues(alpha: .8))),
                        ],
                      ),
                    ),
                  ],
                ),
                if (b != null) ...[
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      // A direct booking has no price until the job is finished; never show a bare "$0".
                      if ((double.tryParse(b.total.toStringAsFixed(0)) ?? 0) > 0)
                        _HeaderCell('\$${b.total.toStringAsFixed(0)}', 'est. earnings')
                      else
                        const _HeaderCell('Open', 'price set when done'),
                      if (count > 1) ...[
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .14),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            children: [
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                icon: const Icon(Icons.chevron_left_rounded, size: 20, color: Colors.white),
                                onPressed: _currentIndex > 0 ? () => setState(() => _currentIndex--) : null,
                              ),
                              Text('${_currentIndex + 1} of $count',
                                  style: SL.manrope(11.5, weight: FontWeight.w800, color: Colors.white)),
                              IconButton(
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                icon: const Icon(Icons.chevron_right_rounded, size: 20, color: Colors.white),
                                onPressed: _currentIndex < count - 1 ? () => setState(() => _currentIndex++) : null,
                              ),
                            ],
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

  Widget _body(BuildContext context, Booking b) {
    final controller = context.read<BookingController>();
    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
      children: [
        SLCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SLAvatar(b.clientInitials, gradient: SL.avatarOrange, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.clientName, style: SL.manrope(14.5, weight: FontWeight.w800)),
                    Text.rich(
                      TextSpan(children: [
                        const WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Icon(Icons.star_rounded, size: 11, color: SL.gold),
                        ),
                        TextSpan(text: ' ${displayClientRating(b)}'),
                      ]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: SL.manrope(12, color: SL.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: SL.cardShadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
                decoration:
                    const BoxDecoration(border: Border(bottom: BorderSide(color: SL.divider))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(b.service, style: SL.manrope(14, weight: FontWeight.w800)),
                    if (b.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(b.description, style: SL.manrope(12.5, color: SL.body, height: 1.5)),
                    ],
                  ],
                ),
              ),
              SLKeyValueRow('When', '${b.dateLabel} · ${b.timeLabel}'),
              SLKeyValueRow('Where', b.address),
              if ((b.accessNotes ?? '').trim().isNotEmpty) SLKeyValueRow('Access notes', b.accessNotes!.trim()),
              SLKeyValueRow(
                  'Payout',
                  (double.tryParse(b.total.toStringAsFixed(0)) ?? 0) > 0
                      ? '\$${b.total.toStringAsFixed(0)} cash'
                      : 'Set when you finish',
                  valueColor: SL.teal, divider: false),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const SLBanner('Client pays you directly in cash.',
            bold: 'All yours — no commission.',
            icon: Icons.account_balance_wallet_outlined,
            green: true),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              flex: 14,
              child: () {
                final isAccepting = controller.isAccepting(b.id) || controller.isAccepting(b.ref);
                return GestureDetector(
                  onTap: isAccepting
                      ? null
                      : () async {
                          final ok = await controller.accept(b);
                          if (!context.mounted) return;
                          if (!ok) {
                            slSnack(context, controller.errorMessage ?? 'Could not accept this request',
                                icon: Icons.error_outline);
                            return;
                          }
                          slSnack(context, 'Request accepted — added to your jobs');
                          Navigator.maybePop(context);
                        },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isAccepting ? SL.teal.withValues(alpha: .6) : SL.teal,
                      borderRadius: BorderRadius.circular(13),
                      boxShadow: SL.ctaShadow,
                    ),
                    child: isAccepting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.2),
                          )
                        : Text('✓ Accept', style: SL.sora(14.5, color: Colors.white)),
                  ),
                );
              }(),
            ),

            const SizedBox(width: 10),
            Expanded(
              flex: 10,
              child: GestureDetector(
                onTap: () async {
                  // Same confirmation as the Jobs list: declining tells the client and cannot be undone.
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(SL.rCardLg)),
                      title: Text('Decline this request?', style: SL.sora(16)),
                      content: Text("${b.clientName.split(' ').first} will be told. This can't be undone.",
                          style: SL.manrope(13, color: SL.body, height: 1.5)),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: Text('Keep request', style: SL.manrope(13, weight: FontWeight.w700, color: SL.muted)),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: Text('Decline', style: SL.manrope(13, weight: FontWeight.w800, color: SL.red)),
                        ),
                      ],
                    ),
                  );
                  if (confirmed != true || !context.mounted) return;
                  final ok = await controller.decline(b);
                  if (!context.mounted) return;
                  if (!ok) {
                    slSnack(context, controller.errorMessage ?? 'Could not decline this request',
                        icon: Icons.error_outline);
                    return;
                  }
                  slSnack(context, 'Request declined', icon: Icons.cancel_outlined);
                  Navigator.maybePop(context);
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: SL.redBorder, width: 1.4),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Text('✕ Decline', style: SL.sora(14.5, color: SL.redDark)),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 11),
        GestureDetector(
          onTap: () => _suggestTime(context, b),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 13),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: SL.bgSubtle,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: SL.border),
            ),
            child: Text.rich(
              TextSpan(children: [
                const WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: Icon(Icons.schedule_rounded, size: 15, color: SL.tealDeep),
                ),
                const TextSpan(text: '  Suggest another time'),
              ]),
              style: SL.sora(13.5, color: SL.tealDeep),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Or '),
              WidgetSpan(
                child: GestureDetector(
                  onTap: () => Navigator.pushNamed(context, Routes.chat,
                      arguments: {'otherUserId': b.clientId, 'partnerName': b.clientName}),
                  child: Text('message client first',
                      style: SL.manrope(12.5, weight: FontWeight.w800, color: SL.teal)),
                ),
              ),
              const TextSpan(text: ' to clarify details'),
            ]),
            style: SL.manrope(12.5, color: SL.muted),
          ),
        ),
      ],
    );
  }

  Future<void> _suggestTime(BuildContext context, Booking b) async {
    final controller = context.read<BookingController>();
    // The next seven days starting tomorrow, without Sundays (the pro's default closed day).
    final today = DateTime.now();
    final dates = <DateTime>[];
    for (var i = 1; dates.length < 7; i++) {
      final d = DateTime(today.year, today.month, today.day + i);
      if (d.weekday != DateTime.sunday) dates.add(d);
    }
    const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    String dateLabel(DateTime d) => '${dayNames[d.weekday - 1]} ${d.day} ${monthNames[d.month - 1]}';
    const times = ['9:00 AM', '11:00 AM', '1:00 PM', '3:00 PM', '5:00 PM'];
    var date = dates.first;
    var time = times.first;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 14, 20, MediaQuery.viewInsetsOf(ctx).bottom + 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: SL.dividerDark, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 16),
              Text('Suggest another time', style: SL.sora(17)),
              const SizedBox(height: 4),
              Text('${b.clientName} will confirm the new time.',
                  style: SL.manrope(12.5, color: SL.muted)),
              const SizedBox(height: 16),
              const SLFieldLabel('Date'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final d in dates)
                    SLPill(dateLabel(d), selected: d == date, onTap: () => setSheet(() => date = d)),
                ],
              ),
              const SizedBox(height: 14),
              const SLFieldLabel('Time'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in times)
                    SLPill(t, selected: t == time, onTap: () => setSheet(() => time = t)),
                ],
              ),
              const SizedBox(height: 20),
              SLPrimaryButton('Send Proposed Time', onTap: () async {
                final ok = await controller.propose(b, _combine(date, time));
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (!context.mounted) return;
                if (ok) {
                  slSnack(context, 'New time sent to ${b.clientName}');
                  Navigator.maybePop(context);
                } else {
                  slSnack(context, controller.errorMessage ?? "Couldn't send the new time",
                      icon: Icons.error_outline);
                }
              }),
            ],
          ),
        ),
      ),
    );
  }

  /// A chosen day plus a time pill such as "3:00 PM" as a concrete local [DateTime].
  DateTime _combine(DateTime day, String timeLabel) => combineDayAndTime(day, timeLabel);
}

/// A day plus a time label such as "1:00 PM" as a local [DateTime]. An unreadable label falls back
/// to 9:00 AM, which is why a test pins the real labels.
DateTime combineDayAndTime(DateTime day, String timeLabel) {
  var hour = 9;
  var minute = 0;
  final tm = RegExp(r'(\d{1,2}):(\d{2})\s*([AaPp])[Mm]').firstMatch(timeLabel);
  if (tm != null) {
    hour = int.parse(tm.group(1)!) % 12;
    minute = int.parse(tm.group(2)!);
    if (tm.group(3)!.toLowerCase() == 'p') hour += 12;
  }
  return DateTime(day.year, day.month, day.day, hour, minute);
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(value, style: SL.sora(15, color: Colors.white)),
            const SizedBox(height: 1),
            Text(label, style: SL.manrope(10, color: Colors.white.withValues(alpha: .8))),
          ],
        ),
      ),
    );
  }
}
