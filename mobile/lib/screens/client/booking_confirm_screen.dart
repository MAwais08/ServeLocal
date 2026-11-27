import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/booking_flow.dart';
import '../../widgets/common.dart';

/// 04c — Booking · Review & Confirm (cash). Reads the accumulated draft and
/// submits it through the BookingController on confirm.
class BookingConfirmScreen extends StatefulWidget {
  const BookingConfirmScreen({super.key});

  @override
  State<BookingConfirmScreen> createState() => _BookingConfirmScreenState();
}

class _BookingConfirmScreenState extends State<BookingConfirmScreen> {
  bool _busy = false;
  bool _success = false;

  static final _slotConflictPattern = RegExp(
    r'conflict|slot|unavailable|taken',
    caseSensitive: false,
  );

  Future<void> _confirm() async {
    if (_busy || _success) return;
    setState(() => _busy = true);
    final session = context.read<SessionState>();
    final controller = context.read<BookingController>();
    final clientName = (session.user?.name.trim().isNotEmpty == true)
        ? session.user!.name
        : 'Client';
    try {
      final newBooking = await controller.submitBooking(
        controller.draft,
        clientName: clientName,
      );
      if (!mounted) return;
      if (controller.draft.quoteId != null && controller.draft.quoteId!.isNotEmpty) {
        context.read<ChatController>().markQuoteBooked(controller.draft.quoteId!);
      }
      controller.select(newBooking);
      setState(() {
        _busy = false;
        _success = true;
      });
      await Future.delayed(const Duration(milliseconds: 700));
      if (!mounted) return;
      Navigator.pushNamed(context, Routes.bookingConfirmed);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      final message = e.toString();
      // Only a server "already booked" answer means a booking exists; any other
      // failure must leave the quote retryable instead of showing it as sent.
      if (controller.draft.quoteId != null &&
          controller.draft.quoteId!.isNotEmpty &&
          message.contains('already')) {
        context.read<ChatController>().markQuoteBooked(controller.draft.quoteId!);
      }

      if (_slotConflictPattern.hasMatch(message)) {
        final draft = controller.draft;
        final proFirstName = draft.pro?.name.split(' ').first ?? 'The pro';
        final requestedLabel = '${draft.dateLabel} · ${draft.timeLabel}';
        final picked = await showSlotConflictSheet(
          context,
          conflictLabel:
              'Someone beat you to $requestedLabel. $proFirstName has other openings today.',
          alternateTimes: _alternateTimesFor(draft.timeLabel),
        );
        if (picked != null) {
          if (!mounted) return;
          controller.update((d) {
            d.timeLabel = picked;
          });
          await _confirm();
          return;
        }
      }

      if (!mounted) return;
      final friendlyMessage = formatUserFriendlyError(e);
      slSnack(
        context,
        friendlyMessage,
        icon: Icons.error_outline,
      );
    }
  }

  List<String> _alternateTimesFor(String timeLabel) {
    const offsetsMinutes = [90, 180, 270];
    final alternates = <String>[];
    for (final offset in offsetsMinutes) {
      final shifted = _shiftTime(timeLabel, offset);
      if (shifted != null) alternates.add(shifted);
    }
    return alternates.isEmpty
        ? const ['Later Today', 'Tomorrow Morning', 'Tomorrow Afternoon']
        : alternates;
  }

  String? _shiftTime(String timeLabel, int minutesToAdd) {
    final match = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)$',
      caseSensitive: false,
    ).firstMatch(timeLabel.trim());
    if (match == null) return null;
    var hour = int.parse(match.group(1)!) % 12;
    final minute = int.parse(match.group(2)!);
    if (match.group(3)!.toUpperCase() == 'PM') hour += 12;
    final shifted = DateTime(2000, 1, 1, hour, minute)
        .add(Duration(minutes: minutesToAdd));
    final h12 = shifted.hour % 12 == 0 ? 12 : shifted.hour % 12;
    final period = shifted.hour >= 12 ? 'PM' : 'AM';
    return '$h12:${shifted.minute.toString().padLeft(2, '0')} $period';
  }

  String _money(double v) => '\$${v.toStringAsFixed(0)}';

  static String _dateTimeValue(String date, String time) {
    final parts = [date, time].where((p) => p.trim().isNotEmpty);
    return parts.isEmpty ? 'Not chosen yet' : parts.join(' · ');
  }

  Widget _buildOverviewRow({
    required IconData icon,
    required String label,
    required String value,
    bool isHighlight = false,
    VoidCallback? onEdit,
    Widget? trailingWidget,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: const Color(0xFFF2F8F8),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Icon(icon, size: 16, color: SL.tealDeep),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: SL.manrope(11, weight: FontWeight.w600, color: SL.hint)),
              const SizedBox(height: 3),
              if (trailingWidget != null) ...[
                trailingWidget,
              ] else ...[
                Text(
                  value,
                  style: isHighlight
                      ? SL.sora(13, weight: FontWeight.w700, color: SL.tealDeep)
                      : SL.sora(13, weight: FontWeight.w600, color: SL.ink),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: onEdit ?? () => Navigator.pop(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5F4),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(color: const Color(0xFFB2DDD9), width: 1),
            ),
            child: Text(
              'Edit',
              style: SL.manrope(11, weight: FontWeight.w800, color: SL.tealDeep),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPriceRow(String title, String amount, {String? caption}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: SL.manrope(13, weight: FontWeight.w600, color: SL.ink)),
            if (caption != null) ...[
              const SizedBox(height: 2),
              Text(caption, style: SL.manrope(11, color: SL.muted)),
            ],
          ],
        ),
        Text(amount, style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final draft = context.watch<BookingController>().draft;
    final pro = draft.pro;
    if (pro == null) {
      return const Scaffold(
        backgroundColor: SL.paperBg,
        body: SafeArea(
          child: SLEmptyState(
            icon: Icons.help_outline_rounded,
            title: 'No pro selected',
            subtitle: 'Pick a pro before confirming a booking.',
          ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: SL.paperBg,
        body: Column(
          children: [
            const SLFlowHeader(
              title: 'Review & confirm',
              subtitle: 'Step 3 of 3 · Summary',
              totalSteps: 3,
              currentStep: 3,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  // ── Pro Card ──
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: SL.rCard,
                    shadow: SL.cardShadow,
                    child: Row(
                      children: [
                        SLAvatar(pro.initials, gradient: pro.gradient, size: 54),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                pro.name,
                                style: SL.sora(16, weight: FontWeight.w800, color: SL.ink),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFE8F5F4),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      pro.trade.isNotEmpty ? pro.trade : 'Professional',
                                      style: SL.manrope(10.5, weight: FontWeight.w800, color: SL.tealDeep),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(Icons.star_rounded, size: 14, color: SL.amber),
                                  const SizedBox(width: 2),
                                  Text(
                                    pro.reviews.startsWith('0 ') ? 'New' : pro.rating,
                                    style: SL.manrope(12, weight: FontWeight.w800, color: SL.ink),
                                  ),
                                  if (!pro.reviews.startsWith('0 '))
                                    Text(
                                      ' (${pro.reviews.split(' ').first})',
                                      style: SL.manrope(11, color: SL.muted),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ── Booking Overview Card ──
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: SL.rCard,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.receipt_long_rounded, size: 18, color: SL.teal),
                            const SizedBox(width: 8),
                            Text('Booking Overview',
                                style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _buildOverviewRow(
                          icon: Icons.construction_rounded,
                          label: 'Issue',
                          value: draft.issueType.isNotEmpty ? draft.issueType : draft.serviceLabel,
                          onEdit: () => Navigator.pop(context, 2),
                        ),
                        const Divider(height: 20, thickness: 1, color: SL.border),
                        _buildOverviewRow(
                          icon: Icons.event_available_rounded,
                          label: 'Date & Time',
                          value: _dateTimeValue(
                              draft.dateLabel,
                              draft.timeLabel.trim().isEmpty
                                  ? draft.timeLabel
                                  : formatBookingTimeInZone(draft.timeLabel, draft.timeZone)),
                          isHighlight: true,
                          onEdit: () => Navigator.pop(context, 0),
                        ),
                        const Divider(height: 20, thickness: 1, color: SL.border),
                        _buildOverviewRow(
                          icon: Icons.location_on_rounded,
                          label: 'Address',
                          value: draft.address,
                          onEdit: () => Navigator.pop(context, 1),
                        ),
                        if (draft.description.trim().isNotEmpty) ...[
                          const Divider(height: 20, thickness: 1, color: SL.border),
                          _buildOverviewRow(
                            icon: Icons.description_outlined,
                            label: 'Issue Details',
                            value: draft.description,
                            onEdit: () => Navigator.pop(context, 4),
                          ),
                        ],
                        if (draft.accessNotes.trim().isNotEmpty) ...[
                          const Divider(height: 20, thickness: 1, color: SL.border),
                          _buildOverviewRow(
                            icon: Icons.vpn_key_rounded,
                            label: 'Access Notes',
                            value: draft.accessNotes,
                            onEdit: () => Navigator.pop(context, 3),
                          ),
                        ],
                        if (draft.photos.isNotEmpty) ...[
                          const Divider(height: 20, thickness: 1, color: SL.border),
                          _buildOverviewRow(
                            icon: Icons.photo_library_outlined,
                            label: 'Attached Photos (${draft.photos.length})',
                            value: '',
                            onEdit: () => Navigator.pop(context, 4),
                            trailingWidget: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Row(
                                children: [
                                  for (var i = 0; i < draft.photos.length && i < 3; i++)
                                    Container(
                                      width: 44,
                                      height: 44,
                                      margin: const EdgeInsets.only(right: 6),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: SL.border),
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: Image.memory(
                                        draft.photos[i],
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ── Pricing Card ──
                  SLCard(
                    padding: const EdgeInsets.all(16),
                    radius: SL.rCard,
                    shadow: SL.cardShadow,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.account_balance_wallet_rounded, size: 18, color: SL.teal),
                            const SizedBox(width: 8),
                            Text('Pricing & Payment', style: SL.sora(14, weight: FontWeight.w800, color: SL.ink)),
                          ],
                        ),
                        const SizedBox(height: 14),
                        _buildPriceRow(
                          'Service Price',
                          _money(draft.visitFee),
                          caption: (draft.quoteId != null && draft.quoteId!.isNotEmpty) ? 'Price agreed with the pro' : 'Flat service rate',
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Platform fee', style: SL.manrope(13, weight: FontWeight.w600, color: SL.ink)),
                                const SizedBox(height: 2),
                                Text('Direct cash marketplace', style: SL.manrope(11, color: SL.muted)),
                              ],
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F5E9),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFC8E6C9)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.check_circle_outline_rounded, size: 13, color: SL.green),
                                  const SizedBox(width: 4),
                                  Text(
                                    '\$0.00  (0% Fee)',
                                    style: SL.sora(11.5, weight: FontWeight.w800, color: SL.green),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF2F9F9),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFD4ECE9), width: 1.2),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Total Cash Payable',
                                        style: SL.sora(13, weight: FontWeight.w800, color: SL.tealDeep)),
                                    const SizedBox(height: 2),
                                    Text('Pay in cash to worker upon completion',
                                        style: SL.manrope(11, color: SL.body)),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Text(_money(draft.total),
                                  style: SL.sora(20, weight: FontWeight.w800, color: SL.tealDeep)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SLStickyContinueBar(
          summary:
              '${draft.dateLabel.isEmpty ? 'Your booking' : draft.dateLabel} · ${draft.timeLabel} · ${draft.issueType.isNotEmpty ? draft.issueType : draft.serviceLabel}',
          ctaLabel: _busy
              ? 'Sending request…'
              : (_success ? 'Booked!' : 'Send booking request'),
          onTap: (!_busy && !_success) ? _confirm : null,
        ),
      ),
    );
  }
}
