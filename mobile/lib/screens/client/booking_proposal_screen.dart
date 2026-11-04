import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../routes.dart';
import '../../state/app_state.dart';
import '../../theme.dart';
import '../../widgets/booking_flow.dart';
import '../../widgets/common.dart';

enum _ProposalStage { decision, accepted, declined }

/// Book Now Flow — Branch 6: "Pro Proposes a Different Time".
///
/// Elevates the small inline reschedule box that used to live inside
/// [BookingDetailScreen] into its own dedicated resolution screen with three
/// sub-states: the decision screen (accept / counter-propose / decline) and
/// the two outcome screens those choices lead to.
class BookingProposalScreen extends StatefulWidget {
  const BookingProposalScreen({super.key});

  @override
  State<BookingProposalScreen> createState() => _BookingProposalScreenState();
}

class _BookingProposalScreenState extends State<BookingProposalScreen> {
  _ProposalStage _stage = _ProposalStage.decision;

  @override
  Widget build(BuildContext context) {
    final booking = context.watch<BookingController>().active;
    final pro = booking?.pro;
    if (pro == null) {
      return const Scaffold(
        body: SafeArea(
          child: SLEmptyState(
            icon: Icons.help_outline_rounded,
            title: 'Booking not found',
            subtitle: 'We couldn’t load this booking — head back and try again.',
          ),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _stage == _ProposalStage.decision
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: SL.paperBg,
        body: switch (_stage) {
          _ProposalStage.decision => _DecisionView(
              booking: booking,
              pro: pro,
              onAccepted: () => setState(() => _stage = _ProposalStage.accepted),
              onDeclined: () => setState(() => _stage = _ProposalStage.declined),
            ),
          _ProposalStage.accepted => _AcceptedView(booking: booking, pro: pro),
          _ProposalStage.declined => const _DeclinedView(),
        },
      ),
    );
  }
}

class _DecisionView extends StatelessWidget {
  const _DecisionView({
    required this.booking,
    required this.pro,
    required this.onAccepted,
    required this.onDeclined,
  });

  final Booking? booking;
  final Pro pro;
  final VoidCallback onAccepted;
  final VoidCallback onDeclined;

  @override
  Widget build(BuildContext context) {
    final proFirstName = pro.name.split(' ').first;
    final requestedLabel = booking == null
        ? 'Sat, Aug 15 · 1:00 PM'
        : '${booking!.dateLabel} · ${booking!.timeLabel}';
    final proposedLabel = booking == null
        ? 'Sat, Aug 15 · 3:30 PM'
        : '${booking!.proposedDate} · ${booking!.proposedTime}';
    final proposedTimeOnly =
        (booking?.proposedTime.isNotEmpty ?? false) ? booking!.proposedTime : 'new time';

    return Column(
      children: [
        SLFlowHeader(title: 'Booking update', subtitle: 'Response needed'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 26),
            children: [
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(color: Color(0xFFFDF0DC), shape: BoxShape.circle),
                  child: const Icon(Icons.schedule_rounded, size: 30, color: SL.amber),
                ),
              ),
              const SizedBox(height: 13),
              Center(
                child: Text(
                  '$proFirstName proposed a new time',
                  textAlign: TextAlign.center,
                  style: SL.sora(18, weight: FontWeight.w800, color: SL.ink, spacing: -.3),
                ),
              ),
              const SizedBox(height: 24),
              Center(
                child: Text(
                  "$proFirstName isn't free at your requested time",
                  textAlign: TextAlign.center,
                  style: SL.manrope(12, color: SL.hint),
                ),
              ),
              const SizedBox(height: 18),
              SLProposedTimeCompareCard(
                requestedLabel: requestedLabel,
                proposedLabel: proposedLabel,
                proName: proFirstName,
              ),
              const SizedBox(height: 16),
              SLPrimaryButton(
                'Accept $proposedTimeOnly',
                onTap: booking == null
                    ? null
                    : () async {
                        final ctrl = context.read<BookingController>();
                        final ok = await ctrl.acceptProposal(booking!);
                        if (!context.mounted) return;
                        if (ok) {
                          onAccepted();
                        } else {
                          slSnack(context, ctrl.errorMessage ?? "Couldn't accept the new time",
                              icon: Icons.error_outline);
                        }
                      },
              ),
              const SizedBox(height: 13),
              Center(
                child: GestureDetector(
                  onTap: booking == null
                      ? null
                      : () async {
                          final ctrl = context.read<BookingController>();
                          final ok = await ctrl.declineProposal(booking!);
                          if (!context.mounted) return;
                          if (ok) {
                            onDeclined();
                          } else {
                            slSnack(context, ctrl.errorMessage ?? "Couldn't decline the new time",
                                icon: Icons.error_outline);
                          }
                        },
                  child: Text(
                    'Decline new time',
                    style: SL.manrope(12, weight: FontWeight.w700, color: SL.coralDark),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

}

class _AcceptedView extends StatelessWidget {
  const _AcceptedView({required this.booking, required this.pro});
  final Booking? booking;
  final Pro pro;

  @override
  Widget build(BuildContext context) {
    final proFirstName = pro.name.split(' ').first;
    final whenLabel = booking == null ? 'Sat, Aug 15 · 3:30 PM' : '${booking!.dateLabel} · ${booking!.timeLabel}';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 40, 24, 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                gradient: SL.successGradient,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: SL.green.withValues(alpha: .35), blurRadius: 26, offset: const Offset(0, 12))],
              ),
              child: const Icon(Icons.check_circle_rounded, size: 28, color: Colors.white),
            ),
            const SizedBox(height: 12),
            Text('Booking confirmed!', style: SL.sora(17, weight: FontWeight.w800, color: SL.ink)),
            const SizedBox(height: 9),
            Text('$proFirstName will see you then', style: SL.manrope(11.5, weight: FontWeight.w700, color: SL.green)),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), boxShadow: SL.cardShadow),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Date & time', style: SL.manrope(11, color: SL.hint)),
                  Text(whenLabel, style: SL.sora(12, weight: FontWeight.w800, color: SL.green)),
                ],
              ),
            ),
            const SizedBox(height: 13),
            SLPrimaryButton(
              'View Booking',
              color: SL.green,
              onTap: () => Navigator.pushNamed(context, Routes.bookingDetail),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeclinedView extends StatelessWidget {
  const _DeclinedView();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 40, 24, 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: const BoxDecoration(color: Color(0xFFEFE8DA), shape: BoxShape.circle),
              child: const Icon(Icons.event_busy_rounded, size: 28, color: SL.hint),
            ),
            const SizedBox(height: 12),
            Text(
              'You declined the new time',
              textAlign: TextAlign.center,
              style: SL.sora(14.5, weight: FontWeight.w800, color: SL.ink),
            ),
            const SizedBox(height: 9),
            Text(
              'Your booking stays pending at the original time. You can cancel it from My Bookings or look at other pros.',
              textAlign: TextAlign.center,
              style: SL.manrope(11.5, color: SL.hint, height: 1.4),
            ),
            const SizedBox(height: 14),
            SLPrimaryButton('Browse Similar Pros', onTap: () => Navigator.pushNamed(context, Routes.explore)),
            const SizedBox(height: 8),
            SLOutlineButton('Back to Explore', onTap: () => Navigator.pushNamed(context, Routes.explore)),
          ],
        ),
      ),
    );
  }
}
