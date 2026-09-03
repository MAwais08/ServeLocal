import 'package:flutter/material.dart';

import '../theme.dart';

class NotificationItem {
  const NotificationItem({
    required this.icon,
    required this.tint,
    required this.iconColor,
    required this.title,
    required this.body,
    required this.when,
    this.unread = false,
    this.action,
  });

  final IconData icon;
  final Color tint;
  final Color iconColor;
  final String title;
  final String body;
  final String when;
  final bool unread;
  final String? action;
}

class EarningTx {
  const EarningTx(this.icon, this.title, this.meta, this.amount);
  final IconData icon;
  final String title;
  final String meta;
  final String amount;
}

class Review {
  const Review(this.name, this.initials, this.gradient, this.rating, this.when, this.text,
      {this.tags = const [], required this.workerName, this.targetWasWorker = true, this.clientName});
  final String name;
  final String initials;
  final Gradient gradient;
  final int rating;
  final String when;
  final String text;
  final List<String> tags;
  final String workerName;
  final bool targetWasWorker;
  final String? clientName;
}

abstract final class MockData {
  static const notifications = [
    NotificationItem(
      icon: Icons.check_circle_outline,
      tint: Color(0x1A22C55E),
      iconColor: SL.green,
      title: 'Booking confirmed with Marcus Johnson',
      body: 'May 26 · 9:00 AM · Kitchen sink repair',
      when: '2 min',
      unread: true,
    ),
    NotificationItem(
      icon: Icons.chat_bubble_outline,
      tint: Color(0x170097A7),
      iconColor: SL.teal,
      title: 'New message from Marcus',
      body: '"Perfect — here\'s a booking confirmation…"',
      when: '10 min',
      unread: true,
    ),
    NotificationItem(
      icon: Icons.star_border_rounded,
      tint: Color(0x26F5B942),
      iconColor: Color(0xFFB78319),
      title: 'How was your job with Marcus?',
      body: 'Leave a review to help other clients',
      when: '1 hr',
      unread: true,
      action: 'Leave review →',
    ),
    NotificationItem(
      icon: Icons.verified_user_outlined,
      tint: Color(0x170097A7),
      iconColor: SL.teal,
      title: 'Your ID has been verified',
      body: 'Your account now shows a Verified badge',
      when: 'Yesterday',
    ),
    NotificationItem(
      icon: Icons.payments_outlined,
      tint: Color(0x1A22C55E),
      iconColor: SL.green,
      title: r'Amara quoted you $65 for cleaning',
      body: 'Tap to view the custom quote',
      when: '2 days',
    ),
    NotificationItem(
      icon: Icons.celebration_outlined,
      tint: Color(0x1F7C5CD6),
      iconColor: Color(0xFF7C5CD6),
      title: 'Welcome to ServLocal, Jenna!',
      body: "You're all set. Start finding local pros.",
      when: '3 days',
    ),
  ];

  static const earningTxs = [
    EarningTx(Icons.plumbing_outlined, 'Sink leak repair · Jenna T.', 'Fri May 26 · Cash', r'+$170'),
    EarningTx(Icons.bolt_outlined, 'Panel inspection · Robert K.', 'Thu May 25 · Cash', r'+$120'),
    EarningTx(Icons.plumbing_outlined, 'Water heater flush · Maria G.', 'Thu May 25 · Cash', r'+$95'),
    EarningTx(Icons.shower_outlined, 'Shower drain · Lisa M.', 'Wed May 24 · Cash', r'+$65'),
    EarningTx(Icons.water_drop_outlined, 'Pipe insulation · Tom B.', 'Mon May 22 · Cash', r'+$35'),
  ];

  static const weekBars = [.26, .44, .18, .70, 1.0, .12, .06];
  static const weekDays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  // Client ratings are a worker→client (`WorkerReview`) concern with no wired
  // mobile source yet — they need GET /api/clients/:clientId/reviews. Until
  // that exists, report an honest zero rather than fabricating one.
  static double getClientRating(String clientName) => 0.0;

  static int getClientReviewCount(String clientName) => 0;

  static String getClientRatingFormatted(String clientName) {
    final rating = getClientRating(clientName);
    return rating.toStringAsFixed(1);
  }

  // Per-period earnings breakdowns (This Week / This Month / All Time).
  static const monthBars = [.55, .82, .48, 1.0];
  static const monthDays = ['W1', 'W2', 'W3', 'W4'];
  static const allBars = [.40, .58, .72, .63, .88, 1.0];
  static const allDays = ['Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul'];

  static const earningTxsMonth = [
    EarningTx(Icons.plumbing_outlined, 'Sink leak repair · Jenna T.', 'Fri May 26 · Cash', r'+$170'),
    EarningTx(Icons.bolt_outlined, 'Panel inspection · Robert K.', 'Thu May 25 · Cash', r'+$120'),
    EarningTx(Icons.shower_outlined, 'Shower drain · Lisa M.', 'Sat May 24 · Cash', r'+$65'),
    EarningTx(Icons.plumbing_outlined, 'Faucet install · Marco R.', 'Wed May 21 · Cash', r'+$110'),
    EarningTx(Icons.water_drop_outlined, 'Pipe insulation · Tom B.', 'Mon May 19 · Cash', r'+$135'),
    EarningTx(Icons.plumbing_outlined, 'Toilet reseat · Dana P.', 'Fri May 16 · Cash', r'+$90'),
  ];

  static const earningTxsAll = [
    EarningTx(Icons.plumbing_outlined, 'Bathroom remodel · Kim H.', 'Jul 14 · Cash', r'+$620'),
    EarningTx(Icons.plumbing_outlined, 'Water heater install · Sam O.', 'Jun 28 · Cash', r'+$480'),
    EarningTx(Icons.bolt_outlined, 'Full rewire assist · Ana V.', 'May 30 · Cash', r'+$540'),
    EarningTx(Icons.plumbing_outlined, 'Sink leak repair · Jenna T.', 'May 26 · Cash', r'+$170'),
    EarningTx(Icons.shower_outlined, 'Shower valve swap · Lee C.', 'Apr 18 · Cash', r'+$210'),
    EarningTx(Icons.water_drop_outlined, 'Slab leak trace · Tom B.', 'Mar 09 · Cash', r'+$390'),
  ];

}
