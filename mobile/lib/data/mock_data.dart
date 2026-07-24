import 'package:flutter/material.dart';

import '../theme.dart';

class ServiceCategory {
  const ServiceCategory(this.label, this.icon, {this.pros = 0});
  final String label;
  final IconData icon;
  final int pros;
}

class Pro {
  const Pro({
    required this.name,
    required this.initials,
    required this.gradient,
    required this.trade,
    required this.rating,
    required this.reviews,
    required this.distance,
    required this.response,
    required this.price,
    this.priceLabel = 'visit fee',
    required this.bio,
  });

  factory Pro.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>? ?? {};
    final name = user['name'] as String? ?? json['name'] as String? ?? 'Service Pro';
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.isEmpty
        ? 'P'
        : (parts.length == 1
            ? parts.first.substring(0, 1).toUpperCase()
            : (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase());

    final trade = json['trade'] as String? ?? 'General Pro';
    final ratingVal = json['rating'];
    final ratingStr = ratingVal != null ? ratingVal.toString() : '5.0';
    final reviewCount = json['reviewCount'] as int? ?? 0;
    final hourlyRate = json['hourlyRate'] ?? 75;

    return Pro(
      name: name,
      initials: initials,
      gradient: SL.avatarTeal,
      trade: trade,
      rating: ratingStr,
      reviews: '$reviewCount reviews',
      distance: json['serviceArea'] as String? ?? '2.5 mi',
      response: '< 15 min',
      price: '\$$hourlyRate',
      priceLabel: 'visit fee',
      bio: json['bio'] as String? ?? 'Licensed & verified local pro.',
    );
  }

  final String name;
  final String initials;
  final Gradient gradient;
  final String trade;
  final String rating;
  final String reviews;
  final String distance;
  final String response;
  final String price;
  final String priceLabel;
  final String bio;
}

class ChatThread {
  const ChatThread({
    required this.name,
    required this.initials,
    required this.gradient,
    required this.trade,
    required this.preview,
    required this.when,
    this.unread = 0,
    this.online = false,
    this.isBooking = false,
  });

  final String name;
  final String initials;
  final Gradient gradient;
  final String trade;
  final String preview;
  final String when;
  final int unread;
  final bool online;
  final bool isBooking;
}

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

class JobOffer {
  const JobOffer({
    required this.name,
    required this.initials,
    required this.gradient,
    required this.meta,
    required this.price,
    required this.time,
    required this.message,
    this.highlighted = false,
  });

  final String name;
  final String initials;
  final Gradient gradient;
  final String meta;
  final String price;
  final String time;
  final String message;
  final bool highlighted;
}

class BoardJob {
  const BoardJob({
    required this.category,
    required this.posted,
    required this.title,
    required this.desc,
    required this.where,
    required this.client,
    required this.urgency,
    required this.urgencyColor,
    required this.budget,
    required this.offers,
    this.icon = Icons.handyman_outlined,
    this.hoursAgo = 0,
    this.miles = 0,
  });

  final String category;
  final String posted;
  final String title;
  final String desc;
  final String where;
  final String client;
  final String urgency;
  final Color urgencyColor;
  final String budget;
  final String offers;
  final IconData icon;
  final int hoursAgo;
  final double miles;
}

class WorkerJob {
  const WorkerJob({
    required this.when,
    required this.title,
    required this.client,
    required this.where,
    required this.amount,
    this.pending = false,
  });

  final String when;
  final String title;
  final String client;
  final String where;
  final String amount;
  final bool pending;
}

class EarningTx {
  const EarningTx(this.icon, this.title, this.meta, this.amount);
  final IconData icon;
  final String title;
  final String meta;
  final String amount;
}

class PastBooking {
  const PastBooking({
    required this.name,
    required this.initials,
    required this.gradient,
    required this.job,
    required this.amount,
  });

  final String name;
  final String initials;
  final Gradient gradient;
  final String job;
  final String amount;
}

class Review {
  const Review(this.name, this.initials, this.gradient, this.rating, this.when, this.text,
      [this.tags = const []]);
  final String name;
  final String initials;
  final Gradient gradient;
  final int rating;
  final String when;
  final String text;
  final List<String> tags;
}

abstract final class MockData {
  static const homeCategories = [
    ServiceCategory('Plumbing', Icons.plumbing_outlined),
    ServiceCategory('Electrical', Icons.bolt_outlined),
    ServiceCategory('Cleaning', Icons.cleaning_services_outlined),
    ServiceCategory('Lawn Care', Icons.grass_outlined),
    ServiceCategory('Carpentry', Icons.handyman_outlined),
    ServiceCategory('Tutoring', Icons.menu_book_outlined),
    ServiceCategory('AC Repair', Icons.ac_unit_outlined),
    ServiceCategory('Painting', Icons.format_paint_outlined),
  ];

  static const repairCategories = [
    ServiceCategory('Plumbing', Icons.plumbing_outlined, pros: 142),
    ServiceCategory('Electrical', Icons.bolt_outlined, pros: 98),
    ServiceCategory('Carpentry', Icons.handyman_outlined, pros: 64),
    ServiceCategory('AC Repair', Icons.ac_unit_outlined, pros: 53),
    ServiceCategory('Painting', Icons.format_paint_outlined, pros: 44),
  ];

  static const careCategories = [
    ServiceCategory('Cleaning', Icons.cleaning_services_outlined, pros: 201),
    ServiceCategory('Lawn Care', Icons.grass_outlined, pros: 87),
    ServiceCategory('Pest Control', Icons.pest_control_outlined, pros: 29),
    ServiceCategory('Moving', Icons.local_shipping_outlined, pros: 38),
  ];

  static const personalCategories = [
    ServiceCategory('Pet Grooming', Icons.pets_outlined, pros: 33),
    ServiceCategory('Car Mechanic', Icons.directions_car_outlined, pros: 47),
    ServiceCategory('Tutoring', Icons.menu_book_outlined, pros: 156),
  ];

  static const pros = [
    Pro(
      name: 'Marcus Johnson',
      initials: 'MJ',
      gradient: SL.avatarTeal,
      trade: 'Master Plumber',
      rating: '4.9',
      reviews: '127',
      distance: '1.2 mi',
      response: '< 30 min',
      price: r'$75',
      bio: '10+ years fixing pipes across the Bay Area. Emergency repairs, remodels and water-heater installs.',
    ),
    Pro(
      name: 'Elena Rodriguez',
      initials: 'ER',
      gradient: SL.avatarPink,
      trade: 'Licensed Electrician',
      rating: '4.8',
      reviews: '98',
      distance: '0.8 mi',
      response: '< 1 hr',
      price: r'$85',
      bio: 'Panel upgrades, EV chargers and lighting. Licensed, insured, and obsessed with tidy wiring.',
    ),
    Pro(
      name: 'Amara Williams',
      initials: 'AW',
      gradient: SL.avatarPurple,
      trade: 'House Cleaner',
      rating: '4.9',
      reviews: '201',
      distance: '2.1 mi',
      response: 'same day',
      price: r'$65',
      bio: 'Deep cleans, move-outs and recurring visits. Eco supplies on request.',
    ),
    Pro(
      name: 'Sarah Chen',
      initials: 'SC',
      gradient: SL.avatarBlue,
      trade: 'Math & Science Tutor',
      rating: '5.0',
      reviews: '88',
      distance: '3.0 mi',
      response: '< 2 hrs',
      price: r'$50',
      priceLabel: '/ hr',
      bio: 'Former high-school teacher. Algebra to AP Physics — patient, structured, results-driven.',
    ),
    Pro(
      name: 'James Kim',
      initials: 'JK',
      gradient: SL.avatarGreen,
      trade: 'Master Carpenter',
      rating: '4.9',
      reviews: '64',
      distance: '2.8 mi',
      response: 'same day',
      price: r'$90',
      bio: 'Custom shelving, decks and trim work. Clean cuts, clean sites, photos of every job.',
    ),
    Pro(
      name: 'Daniel Park',
      initials: 'DP',
      gradient: SL.avatarOrange,
      trade: 'Plumber',
      rating: '4.7',
      reviews: '54',
      distance: '2.8 mi',
      response: '< 2 hrs',
      price: r'$70',
      bio: 'Fast, friendly and fair. Specialising in leak detection and fixture swaps.',
    ),
  ];

  static Pro get marcus => pros[0];

  static const chatThreads = [
    ChatThread(
      name: 'Marcus Johnson',
      initials: 'MJ',
      gradient: SL.avatarTeal,
      trade: 'Master Plumber',
      preview: "Perfect — here's a booking confirmation:",
      when: '10:12 AM',
      unread: 2,
      online: true,
      isBooking: true,
    ),
    ChatThread(
      name: 'Elena Rodriguez',
      initials: 'ER',
      gradient: SL.avatarPink,
      trade: 'Licensed Electrician',
      preview: 'Sounds good! See you Friday',
      when: 'Yesterday',
      online: true,
      isBooking: true,
    ),
    ChatThread(
      name: 'Amara Williams',
      initials: 'AW',
      gradient: SL.avatarPurple,
      trade: 'House Cleaner',
      preview: 'I can do 10am or 2pm, which works?',
      when: '2 days ago',
      unread: 1,
    ),
    ChatThread(
      name: 'James Kim',
      initials: 'JK',
      gradient: SL.avatarGreen,
      trade: 'Master Carpenter',
      preview: 'Thanks for the 5-star review!',
      when: 'Mon',
    ),
    ChatThread(
      name: 'Sarah Chen',
      initials: 'SC',
      gradient: SL.avatarBlue,
      trade: 'Math & Science Tutor',
      preview: 'See you at 4pm on Thursday!',
      when: 'Sun',
    ),
  ];

  // Worker-side inbox: the clients messaging THIS pro (mirrors chatThreads,
  // which is the client-side inbox of pros). The first entry ("Jenna Torres")
  // is the one thread that's actually wired to a live conversation via
  // ChatController; the rest are flavour so the list doesn't look empty.
  static const clientThreads = [
    ChatThread(
      name: 'Jenna Torres',
      initials: 'JT',
      gradient: SL.avatarOrange,
      trade: 'Kitchen sink repair',
      preview: 'That sounds fair! Can you come tomorrow morning?',
      when: '10:10 AM',
      unread: 1,
      online: true,
      isBooking: true,
    ),
    ChatThread(
      name: 'Robert Kim',
      initials: 'RK',
      gradient: SL.avatarBlue,
      trade: 'Ceiling fan install',
      preview: 'Sounds good, see you Wednesday!',
      when: 'Yesterday',
      online: true,
    ),
    ChatThread(
      name: 'Maria Garcia',
      initials: 'MG',
      gradient: SL.avatarPink,
      trade: 'Water heater flush',
      preview: 'Thank you so much, really appreciate it',
      when: 'Mon',
    ),
    ChatThread(
      name: 'Lisa Moore',
      initials: 'LM',
      gradient: SL.avatarPurple,
      trade: 'Shower drain clog',
      preview: 'Can you do 2pm instead of 10am?',
      when: 'Last week',
      unread: 1,
    ),
  ];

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

  static const offers = [
    JobOffer(
      name: 'Marcus Johnson',
      initials: 'MJ',
      gradient: SL.avatarTeal,
      meta: '4.9 (127) · 1.2 mi · responds < 30 min',
      price: r'$95',
      time: '45 min',
      message: 'I can come today at 4 PM. P-trap leaks usually take under an hour — price includes parts.',
      highlighted: true,
    ),
    JobOffer(
      name: 'Daniel Park',
      initials: 'DP',
      gradient: SL.avatarOrange,
      meta: '4.7 (54) · 2.8 mi · responds < 2 hrs',
      price: r'$85',
      time: '1 hr',
      message: "Available tomorrow 9 AM. I'll bring a replacement P-trap just in case.",
    ),
    JobOffer(
      name: 'Carlos Mendez',
      initials: 'CM',
      gradient: SL.avatarBlue,
      meta: '4.8 (76) · 3.4 mi · responds same day',
      price: r'$110',
      time: '30 min',
      message: 'Includes new P-trap and a 90-day guarantee on the fix.',
    ),
  ];

  static const boardJobs = [
    BoardJob(
      category: 'Plumbing',
      posted: 'Posted 1h ago',
      title: 'Kitchen sink leak repair',
      desc: 'Leaky pipe under kitchen sink, dripping into cabinet. Needs ASAP fix before it warps the wood.',
      where: '1.2 mi · Market St area',
      client: 'Jenna T. · 5.0 client',
      urgency: 'ASAP',
      urgencyColor: SL.redDark,
      budget: 'Open to quotes',
      offers: '3 offers so far',
      icon: Icons.plumbing_outlined,
      hoursAgo: 1,
      miles: 1.2,
    ),
    BoardJob(
      category: 'Electrical',
      posted: 'Posted 3h ago',
      title: 'Outlet sparking in kitchen',
      desc: 'Wall outlet sparked when I plugged in the kettle. Turned the breaker off — need it checked safely.',
      where: '2.4 mi · Mission District',
      client: 'Priya S. · 4.9 client',
      urgency: 'ASAP',
      urgencyColor: SL.redDark,
      budget: r'$120 – $180',
      offers: '2 offers',
      icon: Icons.bolt_outlined,
      hoursAgo: 3,
      miles: 2.4,
    ),
    BoardJob(
      category: 'Plumbing',
      posted: 'Posted 5h ago',
      title: 'Water heater replacement',
      desc: '40-gal tank is 12 years old and barely heats. Want a like-for-like swap.',
      where: '3.5 mi · Oakland',
      client: 'Tom B. · 4.8 client',
      urgency: 'This week',
      urgencyColor: SL.amber,
      budget: r'$250 – $350',
      offers: '1 offer',
      icon: Icons.plumbing_outlined,
      hoursAgo: 5,
      miles: 3.5,
    ),
    BoardJob(
      category: 'Cleaning',
      posted: 'Yesterday',
      title: 'Move-out deep clean',
      desc: '2-bed apartment, empty and ready. Need a full move-out clean for the deposit inspection.',
      where: '6.2 mi · Daly City',
      client: 'Marco R. · 4.7 client',
      urgency: 'Flexible',
      urgencyColor: SL.green,
      budget: 'Open to quotes',
      offers: '4 offers',
      icon: Icons.cleaning_services_outlined,
      hoursAgo: 26,
      miles: 6.2,
    ),
    BoardJob(
      category: 'Plumbing',
      posted: 'Yesterday',
      title: 'Bathroom faucet install',
      desc: 'Bought a new faucet, just need it swapped in. Old one is corroded.',
      where: '2.1 mi · Berkeley',
      client: 'Lisa M. · 5.0 client',
      urgency: 'Flexible',
      urgencyColor: SL.green,
      budget: 'Open to quotes',
      offers: '5 offers',
      icon: Icons.plumbing_outlined,
      hoursAgo: 28,
      miles: 2.1,
    ),
  ];

  static const upcomingJobs = [
    WorkerJob(
      when: 'Today · 9:00 AM',
      title: 'Kitchen sink repair',
      client: 'Jenna Torres',
      where: '142 Market St',
      amount: r'$170',
    ),
    WorkerJob(
      when: 'Wed May 27 · 11:00 AM',
      title: 'Ceiling fan install',
      client: 'Robert Kim',
      where: '88 Pine Ave',
      amount: r'$140',
    ),
    WorkerJob(
      when: 'Thu May 28 · 3:00 PM',
      title: 'Water heater flush',
      client: 'Maria Garcia',
      where: '220 Oak St',
      amount: r'$95',
    ),
  ];

  static const completedJobs = [
    ('Sink leak repair', 'Jenna T. · May 26', r'+$170'),
    ('Panel inspection', 'Robert K. · May 25', r'+$120'),
    ('Water heater flush', 'Maria G. · May 25', r'+$95'),
  ];

  static const earningTxs = [
    EarningTx(Icons.plumbing_outlined, 'Sink leak repair · Jenna T.', 'Fri May 26 · Cash', r'+$170'),
    EarningTx(Icons.bolt_outlined, 'Panel inspection · Robert K.', 'Thu May 25 · Cash', r'+$120'),
    EarningTx(Icons.plumbing_outlined, 'Water heater flush · Maria G.', 'Thu May 25 · Cash', r'+$95'),
    EarningTx(Icons.shower_outlined, 'Shower drain · Lisa M.', 'Wed May 24 · Cash', r'+$65'),
    EarningTx(Icons.water_drop_outlined, 'Pipe insulation · Tom B.', 'Mon May 22 · Cash', r'+$35'),
  ];

  static const pastBookings = [
    PastBooking(
      name: 'Elena Rodriguez',
      initials: 'ER',
      gradient: SL.avatarPink,
      job: 'Electrical panel inspection · May 20',
      amount: r'$120',
    ),
    PastBooking(
      name: 'James Kim',
      initials: 'JK',
      gradient: SL.avatarGreen,
      job: 'Custom shelving · May 15',
      amount: r'$340',
    ),
    PastBooking(
      name: 'Sarah Chen',
      initials: 'SC',
      gradient: SL.avatarBlue,
      job: 'Math tutoring session · May 10',
      amount: r'$50',
    ),
  ];

  static const weekBars = [.26, .44, .18, .70, 1.0, .12, .06];
  static const weekDays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  static const reviews = [
    Review('Jenna Torres', 'JT', SL.avatarOrange, 5, '2 days ago',
        'Showed up early, fixed our kitchen leak in 30 minutes, and cleaned up after. Paid in cash — no fees, no surprises.',
        ['On time', 'Tidy']),
    Review('Robert Kim', 'RK', SL.avatarBlue, 5, '1 week ago',
        'Replaced our water heater the same day. Fair quote, no upsell — exactly what he said it would cost.',
        ['Fair price', 'Fast']),
    Review('Maria Garcia', 'MG', SL.avatarPink, 4, '2 weeks ago',
        'Good work on the bathroom sink. Ran a little late but messaged me well ahead of time.',
        ['Communicative']),
    Review('Tom Bradley', 'TB', SL.avatarGreen, 5, '3 weeks ago',
        'Emergency pipe burst near midnight — arrived within the hour and sorted it. A total lifesaver.',
        ['Emergency', 'Reliable']),
    Review('Lisa Moore', 'LM', SL.avatarPurple, 5, 'last month',
        'Professional and friendly. Explained every step clearly before starting the job.',
        ['Professional']),
    Review('Dana Price', 'DP', SL.avatarTeal, 4, 'last month',
        'Solid job installing the new faucet. Clean finish — would happily book again.',
        ['Quality work']),
  ];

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
