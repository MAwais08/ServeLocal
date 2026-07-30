import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/state/app_state.dart';

void main() {
  test('BookingController.cancel sets status to declined and notifies', () {
    final controller = BookingController();
    final booking = controller.bookings.first;
    var notified = false;
    controller.addListener(() => notified = true);

    controller.cancel(booking);

    expect(booking.status, BookingStatus.declined);
    expect(notified, isTrue);
  });

  test('BookingController.workerComplete records worker fields and moves to awaitingClientReview', () {
    final controller = BookingController();
    final booking = controller.bookings.first;

    controller.workerComplete(booking, cashReceived: 150, rating: 4, note: 'Great client');

    expect(booking.status, BookingStatus.awaitingClientReview);
    expect(booking.cashReceived, 150);
    expect(booking.workerRatingOfClient, 4);
    expect(booking.workerReviewNote, 'Great client');
    expect(booking.workerReviewed, isTrue);
  });

  test('BookingController.completeAndReview moves an awaitingClientReview booking to past', () {
    final controller = BookingController();
    final booking = controller.bookings.first;
    controller.workerComplete(booking, cashReceived: 100, rating: 5, note: '');

    controller.completeAndReview(booking);

    expect(booking.status, BookingStatus.past);
    expect(booking.reviewed, isTrue);
  });

  test('BookingController.past includes cancelled bookings alongside completed ones', () {
    final controller = BookingController();
    final booking = controller.bookings.first;

    controller.cancel(booking);

    expect(controller.past, contains(booking));
  });
}
