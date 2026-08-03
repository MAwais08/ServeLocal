import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme.dart';

/// Horizontal 4-stage booking-lifecycle tracker: Requested / Confirmed /
/// In Progress / Done. Only meaningful for bookings on the normal happy
/// path — see [bookingStepperStage], which returns null for a declined or
/// cancelled booking; callers must skip rendering this widget in that case.
class SLStatusStepper extends StatelessWidget {
  const SLStatusStepper({super.key, required this.currentStage});

  /// 0 = Requested, 1 = Confirmed, 2 = In Progress, 3 = Done.
  final int currentStage;

  static const _labels = ['Requested', 'Confirmed', 'In Progress', 'Done'];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 0; i < 4; i++) ...[
              _dot(context, i),
              if (i < 3) _line(i < currentStage),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (var i = 0; i < 4; i++)
              Expanded(
                child: Text(
                  _labels[i],
                  textAlign: i == 0 ? TextAlign.left : (i == 3 ? TextAlign.right : TextAlign.center),
                  style: SL.manrope(9.5, color: SL.hint),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _dot(BuildContext context, int i) {
    final done = i < currentStage;
    final active = i == currentStage;
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: (done || active) ? SL.teal : SL.border,
      ),
    );
  }

  Widget _line(bool done) => Expanded(
        child: Container(height: 2, color: done ? SL.teal : SL.border),
      );
}

/// Maps a [Booking] to a stepper stage (0-3), or null if this booking
/// shouldn't show a stepper at all. Declined covers both a worker's declined
/// request and a cancelled booking (BookingController.pastBookings merges
/// BookingStatus.past and BookingStatus.declined into one "Past" list — see
/// mobile/lib/state/app_state.dart:244-246 — so declined is the signal for
/// "don't show progress, this didn't complete normally").
int? bookingStepperStage(Booking b) {
  switch (b.status) {
    case BookingStatus.declined:
      return null;
    case BookingStatus.pending:
      return 0;
    case BookingStatus.proposed:
      return 1;
    case BookingStatus.confirmed:
      if (b.scheduledAt != null && b.scheduledAt!.isBefore(DateTime.now())) {
        return 2;
      }
      return 1;
    case BookingStatus.awaitingClientReview:
    case BookingStatus.past:
      return 3;
  }
}
