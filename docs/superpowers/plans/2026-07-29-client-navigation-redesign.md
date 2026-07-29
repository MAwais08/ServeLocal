# Client Navigation & Page Architecture Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Reorganize client mobile screens into a modern, 5-tab floating bottom navigation architecture where direct worker hires and reverse-marketplace job posts are accessible without navigating to the Account screen.

**Architecture:** Client tabs are defined in `lib/widgets/nav_bars.dart` as `ClientTab` enum items (Home, Explore, Jobs, Chats, Account). Explore integrates a top segment switcher for browsing pros vs managing direct bookings. Tab 3 (`ClientTab.jobs`) serves as the dedicated reverse-marketplace hub for client-posted jobs and worker requests.

**Tech Stack:** Flutter / Dart, Provider state management, Material Design icons, custom `SLCard` design system widgets.

## Global Constraints

- Light theme only (`themeMode: ThemeMode.light`, `app_colors.dart`).
- Standard Flutter analyze baseline: 0 issues.
- Standard test baseline: 26 passing tests (`flutter test`).
- Currency: USD ($). US phone validation format: E.164 (`+1XXXXXXXXXX`).

---

### Task 1: Update Client Navigation Bar Items & Icons

**Files:**
- Modify: `mobile/lib/widgets/nav_bars.dart:7-30`
- Test: `mobile/test/widget_test.dart`

**Interfaces:**
- Consumes: `Routes.home`, `Routes.explore`, `Routes.clientJobs`, `Routes.messages`, `Routes.account`
- Produces: `ClientNavBar` widget with 5 active tab states

- [ ] **Step 1: Write failing test for updated navbar items**

```dart
// In mobile/test/widget_test.dart
testWidgets('ClientNavBar displays 5 updated client tabs', (WidgetTester tester) async {
  await tester.pumpWidget(
    const MaterialApp(
      home: Scaffold(
        bottomNavigationBar: ClientNavBar(active: ClientTab.jobs),
      ),
    ),
  );
  expect(find.byIcon(Icons.post_add_rounded), findsOneWidget);
});
```

- [ ] **Step 2: Run test to verify failure**

Run: `cd mobile && flutter test test/widget_test.dart`
Expected: FAIL due to missing `ClientTab.jobs` or missing `Icons.post_add_rounded`.

- [ ] **Step 3: Update `ClientNavBar` enum and icons**

```dart
// In mobile/lib/widgets/nav_bars.dart
enum ClientTab { home, explore, jobs, chats, account }

class ClientNavBar extends StatelessWidget {
  const ClientNavBar({super.key, required this.active});
  final ClientTab active;

  @override
  Widget build(BuildContext context) {
    return _FloatingNav(
      items: [
        _NavItem(Icons.home_outlined, 'Home', ClientTab.home == active, Routes.home),
        _NavItem(Icons.search_rounded, 'Explore', ClientTab.explore == active, Routes.explore),
        _NavItem(Icons.post_add_rounded, 'My Jobs', ClientTab.jobs == active, Routes.clientJobs),
        _NavItem(Icons.chat_bubble_outline_rounded, 'Chats', ClientTab.chats == active, Routes.messages),
        _NavItem(Icons.person_outline_rounded, 'Account', ClientTab.account == active, Routes.account),
      ],
    );
  }
}
```

- [ ] **Step 4: Run test to verify pass**

Run: `cd mobile && flutter test test/widget_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/widgets/nav_bars.dart mobile/test/widget_test.dart
git commit -m "feat(mobile): update ClientNavBar tabs for My Jobs tab"
```

---

### Task 2: Integrate Direct Bookings Segment Switcher in Explore Screen

**Files:**
- Modify: `mobile/lib/screens/client/explore_screen.dart`
- Test: `mobile/test/widget_test.dart`

**Interfaces:**
- Consumes: `BookingController` for upcoming & past direct appointments
- Produces: `ExploreScreen` supporting `Explore` tab & `Direct Bookings` tab view

- [ ] **Step 1: Write test for Explore tab segment toggle**

```dart
// In mobile/test/widget_test.dart
testWidgets('Explore screen toggles between Explore Pros and Direct Bookings', (WidgetTester tester) async {
  await pumpApp(tester);
  await signInAsClient(tester);
  await tester.tap(find.byIcon(Icons.search_rounded));
  await tester.pumpAndSettle();
  expect(find.text('Direct Bookings'), findsOneWidget);
});
```

- [ ] **Step 2: Run test to verify failure**

Run: `cd mobile && flutter test test/widget_test.dart`
Expected: FAIL

- [ ] **Step 3: Update `ExploreScreen` with top segment pills**

Add `_mainTab` state (`0: Explore Pros, 1: Direct Bookings`) to `ExploreScreen`. When `_mainTab == 1`, render the upcoming and past direct bookings list.

- [ ] **Step 4: Run test to verify pass**

Run: `cd mobile && flutter test test/widget_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/screens/client/explore_screen.dart mobile/test/widget_test.dart
git commit -m "feat(mobile): add Direct Bookings segment toggle to ExploreScreen"
```

---

### Task 3: Refactor Client Jobs Screen into Dedicated "My Job Posts" Hub

**Files:**
- Modify: `mobile/lib/screens/client/client_jobs_screen.dart`
- Test: `mobile/test/widget_test.dart`

**Interfaces:**
- Consumes: `JobController.posts`
- Produces: Reverse marketplace dashboard for job posts & worker requests

- [ ] **Step 1: Write test for ClientJobsScreen navigation and structure**

```dart
testWidgets('ClientJobsScreen renders My Job Posts header and post job banner', (WidgetTester tester) async {
  await pumpApp(tester);
  await signInAsClient(tester);
  await tester.tap(find.byIcon(Icons.post_add_rounded));
  await tester.pumpAndSettle();
  expect(find.text('My Job Posts'), findsOneWidget);
});
```

- [ ] **Step 2: Run test to verify failure**

Run: `cd mobile && flutter test test/widget_test.dart`
Expected: FAIL

- [ ] **Step 3: Refactor `ClientJobsScreen` to use `ClientNavBar(active: ClientTab.jobs)`**

Ensure `ClientJobsScreen` displays `ClientNavBar(active: ClientTab.jobs)` at the bottom and has a sleek header with `+ Post a new job` CTA banner, job status filter chips (`All`, `Active`, `In Progress`, `Completed`), and worker request summary cards.

- [ ] **Step 4: Run test to verify pass**

Run: `cd mobile && flutter test test/widget_test.dart`
Expected: PASS

- [ ] **Step 5: Commit**

```bash
git add mobile/lib/screens/client/client_jobs_screen.dart mobile/test/widget_test.dart
git commit -m "feat(mobile): update ClientJobsScreen as primary navbar My Jobs tab"
```

---

### Task 4: Complete Verification Suite & Full Static Analysis

**Files:**
- Modify: `mobile/test/widget_test.dart`

- [ ] **Step 1: Run full static analysis**

Run: `cd mobile && flutter analyze`
Expected: 0 issues found

- [ ] **Step 2: Run full test suite**

Run: `cd mobile && flutter test`
Expected: All tests pass

- [ ] **Step 3: Commit final updates**

```bash
git add mobile/
git commit -m "test(mobile): verify full client navigation suite"
```
