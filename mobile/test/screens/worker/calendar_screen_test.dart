import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:servlocal/models/models.dart';
import 'package:servlocal/screens/worker/calendar_screen.dart';
import 'package:servlocal/services/calendar_service.dart';
import 'package:servlocal/state/app_state.dart';

/// In-memory fake — no network. Mirrors the real backend's list/add/remove
/// shape closely enough for the screen's optimistic-update-then-confirm
/// flow to settle on success, same pattern as _FakeCatalogService elsewhere.
class _FakeCalendarService extends CalendarService {
  final List<String> dates = [];
  bool vacationMode = false;
  List<WorkingHoursDay> hours = [
    for (var w = 1; w <= 7; w++)
      WorkingHoursDay(weekday: w, isOpen: w != 7, startTime: w == 7 ? null : '09:00', endTime: w == 7 ? null : '17:00'),
  ];

  @override
  Future<List<String>> getBlockedDates() async => List.of(dates);

  @override
  Future<void> addBlockedDate(String isoDate) async {
    if (!dates.contains(isoDate)) dates.add(isoDate);
  }

  @override
  Future<void> removeBlockedDate(String isoDate) async {
    dates.remove(isoDate);
  }

  @override
  Future<bool> getVacationMode() async => vacationMode;

  @override
  Future<bool> setVacationMode(bool enabled) async {
    vacationMode = enabled;
    return enabled;
  }

  @override
  Future<List<WorkingHoursDay>> getWorkingHours() async => hours;

  @override
  Future<List<WorkingHoursDay>> setWorkingHours(List<WorkingHoursDay> newHours) async {
    hours = newHours;
    return hours;
  }
}

String _isoFor(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const _weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
String _labelFor(DateTime d) => '${_weekdayNames[d.weekday - 1]}, ${_monthNames[d.month - 1]} ${d.day}';

Widget _harness(CalendarController calendar) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<CalendarController>.value(value: calendar),
      ChangeNotifierProvider<BookingController>(create: (_) => BookingController()),
    ],
    child: const MaterialApp(home: CalendarScreen()),
  );
}

void main() {
  testWidgets('Blocking a date shows it in the blocked list and can be removed',
      (WidgetTester tester) async {
    final service = _FakeCalendarService();
    final calendar = CalendarController(service: service);
    await tester.pumpWidget(_harness(calendar));
    await tester.pumpAndSettle();

    final tomorrow = DateTime.now().add(const Duration(days: 1));
    final tomorrowDate = DateTime(tomorrow.year, tomorrow.month, tomorrow.day);
    final label = _labelFor(tomorrowDate);

    // The day-detail section sits above the button, so scroll it into view like a user would.
    await tester.dragUntilVisible(find.text('＋ Block a Date'), find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('＋ Block a Date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text(label), findsOneWidget);
    expect(service.dates, [_isoFor(tomorrowDate)]);

    await tester.ensureVisible(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(find.text(label), findsNothing);
    expect(service.dates, isEmpty);
  });

  testWidgets('Vacation mode toggle persists through the fake service', (WidgetTester tester) async {
    final service = _FakeCalendarService();
    final calendar = CalendarController(service: service);
    await tester.pumpWidget(_harness(calendar));
    await tester.pumpAndSettle();

    expect(find.text('Vacation mode on — profile hidden'), findsNothing);

    await tester.dragUntilVisible(
      find.byType(Switch),
      find.byType(ListView),
      const Offset(0, -200),
    );
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(service.vacationMode, isTrue);
    expect(find.text('Vacation mode on — profile hidden'), findsOneWidget);
  });

  testWidgets('Editing working hours toggles a closed day open and saves', (WidgetTester tester) async {
    final service = _FakeCalendarService();
    final calendar = CalendarController(service: service);
    await tester.pumpWidget(_harness(calendar));
    await tester.pumpAndSettle();

    expect(find.text('Day off'), findsOneWidget);

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    // Weekday rows render Mon..Sun in order; Sunday (index 6) starts closed.
    final sundaySwitch = find.byType(Switch).at(6);
    await tester.ensureVisible(sundaySwitch);
    await tester.tap(sundaySwitch);
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final sunday = service.hours.firstWhere((h) => h.weekday == 7);
    expect(sunday.isOpen, isTrue);
    expect(sunday.startTime, '09:00');
    expect(find.text('Day off'), findsNothing);
  });
}
