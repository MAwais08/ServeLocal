import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/services/booking_service.dart';
import 'package:servlocal/state/app_state.dart';
import 'package:servlocal/theme.dart';

class _StaleFetchService extends BookingService {
  _StaleFetchService(this._stale);
  final Booking _stale;
  @override
  Future<Map<String, dynamic>> submitReview(String bookingId, {required int rating, List<String> tags = const [], String? comment}) async => {};
  @override
  Future<List<Booking>> fetchBookings() async => [_stale];
}

class _FailingCompleteService extends BookingService {
  @override
  Future<Booking> completeBooking(String bookingId, double finalAmount) async =>
      throw Exception('Cannot complete a booking with status PENDING');
}

class FakeBookingService extends BookingService {
  List<Booking> pageTwo = const [];
  String? lastPagePath;
  @override
  Future<({List<Booking> bookings, bool hasMore})> fetchPage(String path, int page) async {
    lastPagePath = path;
    return (bookings: pageTwo, hasMore: false);
  }

  List<Booking> pastPageTwo = const [];
  bool pastPageTwoHasMore = false;
  @override
  Future<({List<Booking> bookings, bool hasMore})> fetchPastPage(int page) async =>
      (bookings: pastPageTwo, hasMore: pastPageTwoHasMore);

  @override
  Future<Booking> completeBooking(String bookingId, double finalAmount) async {
    return Booking(
      id: bookingId,
      ref: 'BK-#$bookingId',
      pro: Pro(
        id: 'p1',
        name: 'Pro',
        initials: 'P',
        gradient: SL.avatarTeal,
        trade: 'Plumber',
        rating: '5.0',
        reviews: '10',
        distance: '1 mi',
        response: '1 hr',
        price: r'$75',
        bio: 'Bio',
      ),
      service: 'Service',
      dateLabel: 'Today',
      timeLabel: '10:00 AM',
      address: '123 Main St',
      total: finalAmount.toString(),
      status: BookingStatus.awaitingClientReview,
    );
  }

  @override
  Future<Map<String, dynamic>> submitWorkerReview(
    String bookingId, {
    required int rating,
    List<String> tags = const [],
    String? comment,
  }) async {
    return {'id': 'wr-1', 'bookingId': bookingId, 'rating': rating};
  }
List<Booking> mockBookingsToReturn = [];
  Booking? mockCreatedBooking;
  Booking? mockCancelledBooking;
  String? lastWorkerId;
  String? lastScheduledAt;
  String? lastAddress;
  String? lastDescription;
  String? lastCancelId;
  bool cancelFails = false;
  @override
  Future<Booking> startBooking(String bookingId) async {
    return Booking(
      id: bookingId,
      ref: 'BK-#$bookingId',
      pro: Pro(
        id: 'p1',
        name: 'Pro',
        initials: 'P',
        gradient: SL.avatarTeal,
        trade: 'Plumber',
        rating: '5.0',
        reviews: '10',
        distance: '1 mi',
        response: '1 hr',
        price: r'$75',
        bio: 'Bio',
      ),
      service: 'Service',
      dateLabel: 'Today',
      timeLabel: '10:00 AM',
      address: '123 Main St',
      total: 100,
      status: BookingStatus.inProgress,
    );
  }

  @override
  Future<WorkerAvailability> getWorkerAvailability(String workerId, String dateYmd) async {
    return const WorkerAvailability(slots: ['09:00', '10:00', '14:00']);
  }
  bool shouldThrowOnFetch = false;

  @override
  Future<List<Booking>> fetchBookings() async {
    if (shouldThrowOnFetch) {
      throw Exception('Failed to fetch bookings');
    }
    return mockBookingsToReturn;
  }

  @override
  Future<Booking> createBooking({
    required String workerId,
    required String scheduledAt,
    required String address,
    required String description,
    double? finalAmount,
    String? gigId,
    String? issueType,
    String? accessNotes,
    String? timeZone,
    String? photoUrl,
    String? quoteId,
  }) async {
    lastWorkerId = workerId;
    lastScheduledAt = scheduledAt;
    lastAddress = address;
    lastDescription = description;
    return mockCreatedBooking ??
        Booking(
          id: 'b-100',
          ref: 'BK-#B100',
          pro: Pro(
            id: workerId,
            name: 'Test Pro',
            initials: 'TP',
            gradient: SL.avatarTeal,
            trade: 'Plumber',
            rating: '5.0',
            reviews: '1',
            distance: '1 mi',
            response: '1h',
            price: '\$50',
            bio: 'Test',
          ),
          service: description,
          dateLabel: 'Tomorrow',
          timeLabel: '10:00 AM',
          address: address,
          total: '\$100',
          status: BookingStatus.pending,
        );
  }

  @override
  Future<Booking> cancelBooking(String bookingId) async {
    lastCancelId = bookingId;
    if (cancelFails) throw Exception('refused');
    return mockCancelledBooking ??
        Booking(
          id: bookingId,
          ref: 'BK-#$bookingId',
          pro: Pro(
            id: 'w1',
            name: 'Test Pro',
            initials: 'TP',
            gradient: SL.avatarTeal,
            trade: 'Plumber',
            rating: '5.0',
            reviews: '1',
            distance: '1 mi',
            response: '1h',
            price: '\$50',
            bio: 'Test',
          ),
          service: 'Service',
          dateLabel: 'Today',
          timeLabel: '10:00 AM',
          address: 'Address',
          total: '\$100',
          status: BookingStatus.declined,
        );
  }
}

/// Rejects every reschedule proposal — the shape of a server that refused the
/// request after the UI already flipped the booking optimistically.
class _FailingRescheduleBookingService extends BookingService {
  @override
  Future<Booking> proposeReschedule(String bookingId, String proposedAtIso) async {
    throw Exception('Network unreachable');
  }
}

class _RefusingAcceptDeclineService extends BookingService {
  @override
  Future<Booking> acceptBooking(String bookingId) async => throw Exception('Booking is no longer pending');
  @override
  Future<Booking> declineBooking(String bookingId) async => throw Exception('Booking is no longer pending');
}

/// Answers accept with a booking that carries no zone (the shape of a response that omits it).
class _ZonelessAcceptService extends BookingService {
  _ZonelessAcceptService(this.reply);
  final Booking reply;
  @override
  Future<Booking> acceptBooking(String bookingId) async => reply;
}

class _CapturingRescheduleService extends BookingService {
  String? sentIso;
  @override
  Future<Booking> proposeReschedule(String bookingId, String proposedAtIso) async {
    sentIso = proposedAtIso;
    throw Exception('stop here');
  }
}

void main() {
  test('accepting keeps the booking zone so its date does not slip to the phone zone', () async {
    Booking make({int? off}) => Booking(
          id: '7d5c1b0e-3333-4222-8333-444455556666',
          ref: 'BK-90',
          pro: Pro(
            id: 'w1', name: 'Marcus Johnson', initials: 'MJ', gradient: SL.avatarTeal,
            trade: 'Plumber', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B',
          ),
          service: 'Leak',
          dateLabel: '11/13/2026',
          timeLabel: '1:00 PM CT',
          address: 'A',
          total: '80',
          status: BookingStatus.pending,
          scheduledAt: DateTime.utc(2026, 11, 13, 19),
          zoneOffsetMinutes: off,
        );
    final ctrl = BookingController(
      bookingService: _ZonelessAcceptService(make()),
      initialBookings: [make(off: -360)],
    );
    await ctrl.acceptBooking('7d5c1b0e-3333-4222-8333-444455556666');
    expect(ctrl.bookings.first.zoneOffsetMinutes, -360);
  });

  test('a reschedule proposal is sent on the worker clock, not the phone clock', () async {
    final booking = Booking(
      id: '7d5c1b0e-2222-4222-8333-444455556666',
      ref: 'BK-89',
      pro: Pro(
        id: 'w1', name: 'Marcus Johnson', initials: 'MJ', gradient: SL.avatarTeal,
        trade: 'Plumber', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B',
      ),
      service: 'Leak',
      dateLabel: '11/25/2026',
      timeLabel: '11:00 AM CT',
      address: 'A',
      total: '100',
      status: BookingStatus.pending,
      zoneOffsetMinutes: -360, // US Central, CST
    );
    final service = _CapturingRescheduleService();
    final controller = BookingController(bookingService: service, initialBookings: [booking]);

    // 1:00 PM on the worker's wall clock is 19:00 UTC, whatever zone the phone is in.
    await controller.propose(booking, DateTime(2026, 11, 4, 13, 0));

    expect(service.sentIso, '2026-11-04T19:00:00.000Z');
  });

  for (final action in ['accept', 'decline']) {
    test('a worker $action the server refuses reverts to pending and reports the error', () async {
      final booking = Booking(
        id: '7d5c1b0e-1111-4222-8333-444455556666',
        ref: 'BK-88',
        pro: Pro(
          id: 'w1', name: 'Marcus Johnson', initials: 'MJ', gradient: SL.avatarTeal,
          trade: 'Plumber', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B',
        ),
        service: 'Leak',
        dateLabel: 'Sat, Aug 15',
        timeLabel: '1:00 PM',
        address: 'A',
        total: '100',
        status: BookingStatus.pending,
      );
      final controller = BookingController(
        bookingService: _RefusingAcceptDeclineService(),
        initialBookings: [booking],
      );

      final ok = action == 'accept' ? await controller.accept(booking) : await controller.decline(booking);

      expect(ok, isFalse);
      expect(booking.status, BookingStatus.pending);
      expect(controller.errorMessage, 'Booking is no longer pending');
    });
  }

  test('a rejected reschedule proposal rolls the booking back and records the error', () async {
    final booking = Booking(
      id: 'b-77',
      ref: 'BK-77',
      pro: Pro(
        id: 'w1', name: 'Marcus Johnson', initials: 'MJ', gradient: SL.avatarTeal,
        trade: 'Plumber', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B',
      ),
      service: 'Leak',
      dateLabel: 'Sat, Aug 15',
      timeLabel: '1:00 PM',
      address: 'A',
      total: '100',
      status: BookingStatus.pending,
    );
    final controller = BookingController(
      bookingService: _FailingRescheduleBookingService(),
      initialBookings: [booking],
    );

    final ok = await controller.propose(booking, DateTime(2026, 9, 15, 14, 30));

    expect(ok, isFalse);
    expect(booking.status, BookingStatus.pending); // rolled back from proposed
    expect(booking.proposedDate, isEmpty);
    expect(booking.proposedTime, isEmpty);
    expect(controller.errorMessage, 'Network unreachable');
  });

  test('BookingController initializes cleanly', () {
    final controller = BookingController(initialBookings: []);
    expect(controller.upcomingBookings, isEmpty);
    expect(controller.pastBookings, isEmpty);
    expect(controller.hasLoadedBookings, false);
    expect(controller.isLoading, false);
  });

  test('BookingController startFor sets draft pro', () {
    final controller = BookingController(initialBookings: []);
    final pro = Pro(
      id: 'w1',
      name: 'Jane Worker',
      initials: 'JW',
      gradient: SL.avatarTeal,
      trade: 'Painter',
      rating: '4.8',
      reviews: '5',
      distance: '3 mi',
      response: '30m',
      price: '\$60',
      bio: 'Bio',
    );
    controller.startFor(pro);

    expect(controller.draft.pro, pro);
  });

  test('BookingController update mutates draft and notifies', () {
    final controller = BookingController(initialBookings: []);
    var notified = false;
    controller.addListener(() => notified = true);

    controller.update((d) {
      d.description = 'Leak fix';
    });

    expect(controller.draft.description, 'Leak fix');
    expect(notified, isTrue);
  });

  test('BookingController loadBookings fetches bookings and categorizes upcoming/past', () async {
    final fakeService = FakeBookingService();
    final pendingBooking = Booking(
      id: '1',
      ref: 'B1',
      pro: Pro(id: 'w1', name: 'P1', initials: 'P1', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B'),
      service: 'S1',
      dateLabel: 'D1',
      timeLabel: 'T1',
      address: 'A1',
      total: '100',
      status: BookingStatus.pending,
    );
    final completedBooking = Booking(
      id: '2',
      ref: 'B2',
      pro: Pro(id: 'w2', name: 'P2', initials: 'P2', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B'),
      service: 'S2',
      dateLabel: 'D2',
      timeLabel: 'T2',
      address: 'A2',
      total: '100',
      status: BookingStatus.past,
    );
    fakeService.mockBookingsToReturn = [pendingBooking, completedBooking];

    final controller = BookingController(bookingService: fakeService, initialBookings: []);
    await controller.loadBookings();

    expect(controller.hasLoadedBookings, isTrue);
    expect(controller.upcomingBookings.length, 1);
    expect(controller.upcomingBookings.first.id, '1');
    expect(controller.pastBookings.length, 1);
    expect(controller.pastBookings.first.id, '2');
  });

  test('BookingController loadBookings handles error', () async {
    final fakeService = FakeBookingService()..shouldThrowOnFetch = true;
    final controller = BookingController(bookingService: fakeService, initialBookings: []);

    await controller.loadBookings();

    expect(controller.hasLoadedBookings, false);
    expect(controller.errorMessage, 'Failed to fetch bookings');
  });

  test('BookingController submitBooking creates booking and prepends to upcomingBookings', () async {
    final fakeService = FakeBookingService();
    final controller = BookingController(bookingService: fakeService, initialBookings: []);

    final pro = Pro(id: 'pro-1', name: 'Pro One', initials: 'PO', gradient: SL.avatarTeal, trade: 'Electrician', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B');
    final draft = BookingDraft(pro: pro)
      ..dateLabel = 'Tomorrow'
      ..timeLabel = '2:00 PM'
      ..address = '456 Market St'
      ..description = 'Fix light switch';

    final created = await controller.submitBooking(draft);

    expect(created.id, 'b-100');
    expect(fakeService.lastWorkerId, 'pro-1');
    expect(fakeService.lastAddress, '456 Market St');
    expect(fakeService.lastDescription, 'Fix light switch');
    expect(fakeService.lastScheduledAt, contains('Z')); // ISO 8601 UTC
    expect(controller.upcomingBookings.first.id, 'b-100');
  });

  test('loadMorePast appends older past bookings without duplicates and stops at the last page', () async {
    Booking past(String id) => Booking(
          id: id,
          ref: 'BK-$id',
          pro: Pro(id: 'w1', name: 'P', initials: 'P', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B'),
          service: 'S',
          dateLabel: 'D',
          timeLabel: 'T',
          address: 'A',
          total: '100',
          status: BookingStatus.past,
        );
    final service = FakeBookingService()..pastPageTwo = [past('b-old1'), past('b-old2')];
    final controller = BookingController(bookingService: service, initialBookings: [past('srv-1')]);

    await controller.loadMorePast();
    await controller.loadMorePast(); // second call is a no-op once the last page came back

    expect(controller.pastBookings.map((b) => b.id).toSet(), {'srv-1', 'b-old1', 'b-old2'});
    expect(controller.hasMorePast, isFalse);
  });

  test('loadMoreUpcoming fetches the next page of the upcoming list and appends it', () async {
    final extra = Booking(
      id: 'srv-up2',
      ref: 'BK-up2',
      pro: Pro(id: 'w1', name: 'P', initials: 'P', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B'),
      service: 'S',
      dateLabel: 'D',
      timeLabel: 'T',
      address: 'A',
      total: '100',
      status: BookingStatus.confirmed,
    );
    final service = FakeBookingService()..pageTwo = [extra];
    final controller = BookingController(bookingService: service, initialBookings: []);

    await controller.loadMoreUpcoming();

    expect(service.lastPagePath, '/bookings/mine');
    expect(controller.upcomingBookings.map((b) => b.id), ['srv-up2']);
    expect(controller.hasMoreUpcoming, isFalse);
  });

  test('a request the pro answered with a new time is no longer counted as a new request', () {
    Booking withStatus(String id, BookingStatus status) => Booking(
          id: id,
          ref: 'BK-$id',
          pro: Pro(id: 'w1', name: 'P', initials: 'P', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B'),
          service: 'S',
          dateLabel: 'D',
          timeLabel: 'T',
          address: 'A',
          total: '100',
          status: status,
        );
    final controller = BookingController(
      initialBookings: [withStatus('a', BookingStatus.pending), withStatus('b', BookingStatus.proposed)],
    );

    expect(controller.requestCount, 1);
    expect(controller.pendingRequests.single.id, 'a');
  });

  test('BookingController cancelBooking calls service and updates status', () async {
    final fakeService = FakeBookingService();
    final controller = BookingController(bookingService: fakeService, initialBookings: []);

    final booking = Booking(
      id: 'b-55',
      ref: 'BK-55',
      pro: Pro(id: 'w1', name: 'P1', initials: 'P1', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B'),
      service: 'S1',
      dateLabel: 'D1',
      timeLabel: 'T1',
      address: 'A1',
      total: '100',
      status: BookingStatus.pending,
    );
    fakeService.mockBookingsToReturn = [booking];
    await controller.loadBookings();

    fakeService.mockCancelledBooking = Booking(
      id: 'b-55',
      ref: 'BK-55',
      pro: booking.pro,
      service: 'S1',
      dateLabel: 'D1',
      timeLabel: 'T1',
      address: 'A1',
      total: '100',
      status: BookingStatus.declined,
    );

    await controller.cancelBooking('b-55');

    expect(fakeService.lastCancelId, 'b-55');
    expect(controller.pastBookings.any((b) => b.id == 'b-55'), isTrue);
  });

  test('BookingController merge keeps clientId when the refreshed booking omits it', () async {
    final fakeService = FakeBookingService();
    final booking = Booking(
      id: 'b-55',
      ref: 'BK-55',
      pro: Pro(id: 'w1', name: 'P1', initials: 'P1', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B'),
      service: 'S1',
      dateLabel: 'D1',
      timeLabel: 'T1',
      address: 'A1',
      total: '100',
      status: BookingStatus.pending,
      clientId: 'client-77',
      clientName: 'Jenna Torres',
      clientInitials: 'JT',
    );
    fakeService.mockBookingsToReturn = [booking];
    final controller = BookingController(bookingService: fakeService, initialBookings: []);
    await controller.loadBookings();
    expect(controller.upcomingBookings.first.clientId, 'client-77');

    // The status-change response doesn't echo the client object back.
    fakeService.mockCancelledBooking = Booking(
      id: 'b-55',
      ref: 'BK-55',
      pro: booking.pro,
      service: 'S1',
      dateLabel: 'D1',
      timeLabel: 'T1',
      address: 'A1',
      total: '100',
      status: BookingStatus.declined,
    );

    await controller.cancelBooking('b-55');

    // Without the pass-through this is '' and the card's Message button breaks.
    expect(controller.pastBookings.first.clientId, 'client-77');
  });

  test('BookingController.cancel restores the status and returns false when the server refuses', () async {
    final fakeService = FakeBookingService()..cancelFails = true;
    final controller = BookingController(bookingService: fakeService, initialBookings: []);
    final booking = Booking(
      id: 'srv-1',
      ref: 'BK-srv1',
      pro: Pro(id: 'w1', name: 'P1', initials: 'P1', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B'),
      service: 'S1',
      dateLabel: 'D1',
      timeLabel: 'T1',
      address: 'A1',
      total: '100',
      status: BookingStatus.confirmed,
    );

    final ok = await controller.cancel(booking);

    expect(ok, isFalse);
    expect(booking.status, BookingStatus.confirmed);
  });

  test('BookingController submitBooking keeps the created booking clientId', () async {
    final fakeService = FakeBookingService();
    fakeService.mockCreatedBooking = Booking(
      id: 'b-100',
      ref: 'BK-#B100',
      pro: Pro(id: 'pro-1', name: 'Pro One', initials: 'PO', gradient: SL.avatarTeal, trade: 'Electrician', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B'),
      service: 'Fix light switch',
      dateLabel: 'Tomorrow',
      timeLabel: '10:00 AM',
      address: '456 Market St',
      total: '100',
      status: BookingStatus.pending,
      clientId: 'client-77',
    );
    final controller = BookingController(bookingService: fakeService, initialBookings: []);

    final pro = Pro(id: 'pro-1', name: 'Pro One', initials: 'PO', gradient: SL.avatarTeal, trade: 'Electrician', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B');
    final created = await controller.submitBooking(
      BookingDraft(pro: pro)..description = 'Fix light switch'..address = '123 Test St',
      clientName: 'Jenna Torres',
    );

    expect(created.clientId, 'client-77');
    expect(controller.upcomingBookings.first.clientId, 'client-77');
  });

  test('BookingController submitBooking prefers draft.selectedDateTime over the label fallback', () async {
    final fakeService = FakeBookingService();
    final controller = BookingController(bookingService: fakeService, initialBookings: []);
    final pro = Pro(id: 'pro-1', name: 'Pro One', initials: 'PO', gradient: SL.avatarTeal, trade: 'Electrician', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B');
    final proposed = DateTime(2026, 8, 15, 14, 30);

    // dateLabel/timeLabel deliberately disagree with selectedDateTime — this is
    // the shape an accepted quote produces (a formatted label plus the raw
    // DateTime), and the real DateTime must win.
    await controller.submitBooking(BookingDraft(pro: pro)
      ..dateLabel = '8/15/2026 at 2:30 PM'
      ..timeLabel = ''
      ..address = '123 Test St'
      ..selectedDateTime = proposed);

    expect(fakeService.lastScheduledAt, proposed.toUtc().toIso8601String());
  });

  test('BookingController.cancel sets status to declined and notifies', () {
    final controller = BookingController(initialBookings: []);
    final pro = Pro(id: 'w1', name: 'Pro', initials: 'P', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B');
    final booking = Booking(
      id: 'b-1',
      ref: 'BK-1',
      pro: pro,
      service: 'S',
      dateLabel: 'D',
      timeLabel: 'T',
      address: 'A',
      total: '100',
      status: BookingStatus.pending,
    );
    controller.update((_) {});
    controller.cancel(booking);

    expect(booking.status, BookingStatus.declined);
  });

  test('BookingController.workerComplete records worker fields and moves to awaitingClientReview', () async {
    final controller = BookingController(bookingService: FakeBookingService(), initialBookings: []);
    final pro = Pro(id: 'w1', name: 'Pro', initials: 'P', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B');
    final booking = Booking(
      id: 'b-1',
      ref: 'BK-1',
      pro: pro,
      service: 'S',
      dateLabel: 'D',
      timeLabel: 'T',
      address: 'A',
      total: '100',
      status: BookingStatus.confirmed,
    );

    await controller.workerComplete(booking, cashReceived: 150, rating: 4, note: 'Great client');

    expect(booking.status, BookingStatus.awaitingClientReview);
    expect(booking.cashReceived, 150);
    expect(booking.workerRatingOfClient, 4);
    expect(booking.workerReviewNote, 'Great client');
    expect(booking.workerReviewed, isTrue);
  });

  test('BookingController keeps a submitted review when a refetch returns the pre-review booking', () async {
    final pro = Pro(id: 'w1', name: 'Pro', initials: 'P', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B');
    Booking make() => Booking(id: 'b-1', ref: 'BK-1', pro: pro, service: 'S', dateLabel: 'D', timeLabel: 'T', address: 'A', total: '100', status: BookingStatus.past);
    final controller = BookingController(bookingService: _StaleFetchService(make()), initialBookings: [make()]);

    await controller.submitClientReview(controller.past.first, rating: 4);
    await controller.loadBookings();

    expect(controller.past.first.reviewed, isTrue);
  });

  test('BookingController.workerComplete throws and leaves the booking unchanged when the server rejects it', () async {
    final controller = BookingController(bookingService: _FailingCompleteService(), initialBookings: []);
    final pro = Pro(id: 'w1', name: 'Pro', initials: 'P', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B');
    final booking = Booking(id: 'b-1', ref: 'BK-1', pro: pro, service: 'S', dateLabel: 'D', timeLabel: 'T', address: 'A', total: '100', status: BookingStatus.confirmed);

    await expectLater(controller.workerComplete(booking, cashReceived: 100, rating: 5, note: ''), throwsException);

    expect(booking.status, BookingStatus.confirmed);
    expect(booking.workerReviewed, isFalse);
  });

  test('BookingController.completeAndReview moves an awaitingClientReview booking to past', () {
    final controller = BookingController(initialBookings: []);
    final pro = Pro(id: 'w1', name: 'Pro', initials: 'P', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B');
    final booking = Booking(
      id: 'b-1',
      ref: 'BK-1',
      pro: pro,
      service: 'S',
      dateLabel: 'D',
      timeLabel: 'T',
      address: 'A',
      total: '100',
      status: BookingStatus.confirmed,
    );
    controller.workerComplete(booking, cashReceived: 100, rating: 5, note: '');

    controller.completeAndReview(booking);

    expect(booking.status, BookingStatus.past);
    expect(booking.reviewed, isTrue);
  });

  test('BookingController.submitClientReview marks reviewed true and updates status', () {
    final pro = Pro(id: 'w1', name: 'Marcus Johnson', initials: 'MJ', gradient: SL.avatarTeal, trade: 'Plumber', rating: '4.9', reviews: '10', distance: '1', response: '1', price: '50', bio: 'B');
    final booking = Booking(
      id: 'b-rev-1',
      ref: 'BK-REV-1',
      pro: pro,
      service: 'Plumbing',
      dateLabel: 'May 26',
      timeLabel: '10:00 AM',
      address: '123 Main St',
      total: '75',
      status: BookingStatus.awaitingClientReview,
    );
    final fakeService = FakeBookingService();
    final controller = BookingController(bookingService: fakeService, initialBookings: [booking]);

    controller.submitClientReview(booking, rating: 5, tags: ['On time'], comment: 'Great job!');

    expect(booking.reviewed, isTrue);
    expect(booking.status, BookingStatus.past);
    expect(controller.pastBookings.first.reviewed, isTrue);
  });

  test('BookingController.clear resets bookings and loaded state', () async {
    final fakeService = FakeBookingService();
    final booking = Booking(
      id: 'b-1',
      ref: 'BK-1',
      pro: Pro(id: 'w1', name: 'Pro', initials: 'P', gradient: SL.avatarTeal, trade: 'T', rating: '5', reviews: '1', distance: '1', response: '1', price: '50', bio: 'B'),
      service: 'S',
      dateLabel: 'D',
      timeLabel: 'T',
      address: 'A',
      total: '100',
      status: BookingStatus.pending,
    );
    fakeService.mockBookingsToReturn = [booking];
    final controller = BookingController(bookingService: fakeService, initialBookings: []);
    await controller.loadBookings();

    expect(controller.hasLoadedBookings, isTrue);
    expect(controller.upcomingBookings, isNotEmpty);

    controller.clear();

    expect(controller.hasLoadedBookings, isFalse);
    expect(controller.upcomingBookings, isEmpty);
    expect(controller.pastBookings, isEmpty);
  });
}
