import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme.dart';

class ServiceCategory {
  const ServiceCategory(this.label, this.icon, {this.pros = 0});
  final String label;
  final IconData icon;
  final int pros;
}

class Pro {
  const Pro({
    this.id = '',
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
    this.phone,
  });

  factory Pro.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>? ?? {};
    final name = user['fullName'] as String? ?? user['name'] as String? ?? json['fullName'] as String? ?? json['name'] as String? ?? 'Service Pro';
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.isEmpty
        ? 'P'
        : (parts.length == 1
            ? parts.first.substring(0, 1).toUpperCase()
            : (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase());

    final trade = json['trade'] as String? ?? 'General Pro';
    final ratingVal = json['avgRating'];
    final ratingStr = ratingVal != null ? ratingVal.toString() : '5.0';
    final reviewCount = json['reviewCount'] as int? ?? 0;
    final hourlyRate = json['hourlyRate'] ?? json['visitFee'] ?? 75;

    return Pro(
      id: json['id'] as String? ?? '',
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
      phone: json['phone'] as String? ?? user['phone'] as String?,
    );
  }

  final String id;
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
  final String? phone;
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
    this.id = '',
    this.workerId = '',
    this.status = 'PENDING',
  });

  factory JobOffer.fromJson(Map<String, dynamic> json) {
    final worker = json['worker'] as Map<String, dynamic>?;
    final workerName = worker?['fullName'] as String? ?? 'Service Pro';
    final trade = worker?['trade'] as String? ?? 'Licensed Professional';
    final rawPrice = json['price'];
    final priceStr = rawPrice != null ? '\$$rawPrice' : '\$0';
    final estMins = json['estimatedMinutes'] as int? ?? 30;
    final timeStr = '$estMins min';

    final parts = workerName.trim().split(RegExp(r'\s+'));
    final initials = parts.length > 1
        ? '${parts.first[0]}${parts.last[0]}'.toUpperCase()
        : (parts.isNotEmpty ? parts.first[0].toUpperCase() : 'SP');

    final statusStr = json['status'] as String? ?? 'PENDING';

    return JobOffer(
      id: json['id'] as String? ?? '',
      workerId: json['workerId'] as String? ?? '',
      name: workerName,
      initials: initials,
      gradient: SL.avatarTeal,
      meta: '$trade · 5.0 ★',
      price: priceStr,
      time: timeStr,
      message: json['message'] as String? ?? '',
      status: statusStr,
      highlighted: statusStr == 'ACCEPTED',
    );
  }

  final String id;
  final String workerId;
  final String name;
  final String initials;
  final Gradient gradient;
  final String meta;
  final String price;
  final String time;
  final String message;
  final String status;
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
      rating: '0.0',
      reviews: '0',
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
      rating: '0.0',
      reviews: '0',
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
      rating: '0.0',
      reviews: '0',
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
      rating: '0.0',
      reviews: '0',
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
      rating: '0.0',
      reviews: '0',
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
      rating: '0.0',
      reviews: '0',
      distance: '2.8 mi',
      response: '< 2 hrs',
      price: r'$70',
      bio: 'Fast, friendly and fair. Specialising in leak detection, drain clearing and pipe repairs.',
    ),
    Pro(
      name: 'Carlos Mendez',
      initials: 'CM',
      gradient: SL.avatarTeal,
      trade: 'AC & HVAC Specialist',
      rating: '0.0',
      reviews: '0',
      distance: '1.5 mi',
      response: '< 30 min',
      price: r'$80',
      bio: 'Emergency AC repair, heating maintenance, air duct cleaning and thermostat upgrades.',
    ),
    Pro(
      name: 'Rachel Vance',
      initials: 'RV',
      gradient: SL.avatarPink,
      trade: 'Interior & Exterior Painter',
      rating: '0.0',
      reviews: '0',
      distance: '2.4 mi',
      response: '< 1 hr',
      price: r'$60',
      bio: 'Residential painting, cabinet refinishing, wall touch-ups and wallpaper removal.',
    ),
    Pro(
      name: 'David Miller',
      initials: 'DM',
      gradient: SL.avatarGreen,
      trade: 'Lawn Care & Landscaping',
      rating: '0.0',
      reviews: '0',
      distance: '1.9 mi',
      response: 'same day',
      price: r'$55',
      bio: 'Mowing, hedging, tree trimming, garden maintenance and sprinkler system pipe repairs.',
    ),
    Pro(
      name: 'Tariq Rahim',
      initials: 'TR',
      gradient: SL.avatarPurple,
      trade: 'Appliance Repair Tech',
      rating: '0.0',
      reviews: '0',
      distance: '3.1 mi',
      response: '< 2 hrs',
      price: r'$75',
      bio: 'Certified repair for refrigerators, washers, dryers, dishwashers and water heaters.',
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

  static final List<Review> reviews = [];

  static Pro? _findPro(String workerName, String? loggedInWorkerName) {
    final targets = <String>{
      workerName.trim().toLowerCase(),
      if (loggedInWorkerName != null && loggedInWorkerName.isNotEmpty) loggedInWorkerName.trim().toLowerCase(),
    }.where((t) => t.isNotEmpty).toSet();

    if (targets.isEmpty) return null;
    return pros.cast<Pro?>().firstWhere(
      (p) => p != null && targets.contains(p.name.trim().toLowerCase()),
      orElse: () => null,
    );
  }

  static double getWorkerRating(String workerName, {String? loggedInWorkerName}) {
    final targets = <String>{
      workerName.trim().toLowerCase(),
      if (loggedInWorkerName != null && loggedInWorkerName.isNotEmpty) loggedInWorkerName.trim().toLowerCase(),
    }.where((t) => t.isNotEmpty).toSet();

    final matching = reviews
        .where((r) => r.targetWasWorker && (targets.contains(r.workerName.toLowerCase()) || targets.isEmpty))
        .toList();

    if (matching.isNotEmpty) {
      return matching.fold<int>(0, (s, r) => s + r.rating) / matching.length;
    }

    final pro = _findPro(workerName, loggedInWorkerName);
    if (pro != null) {
      return double.tryParse(pro.rating.replaceAll(RegExp(r'[^\d.]'), '')) ?? 0.0;
    }

    return 0.0;
  }

  static int getWorkerReviewCount(String workerName, {String? loggedInWorkerName}) {
    final targets = <String>{
      workerName.trim().toLowerCase(),
      if (loggedInWorkerName != null && loggedInWorkerName.isNotEmpty) loggedInWorkerName.trim().toLowerCase(),
    }.where((t) => t.isNotEmpty).toSet();

    final matching = reviews
        .where((r) => r.targetWasWorker && (targets.contains(r.workerName.toLowerCase()) || targets.isEmpty))
        .toList();

    if (matching.isNotEmpty) {
      return matching.length;
    }

    final pro = _findPro(workerName, loggedInWorkerName);
    if (pro != null) {
      final parsed = int.tryParse(pro.reviews.replaceAll(RegExp(r'[^\d]'), ''));
      if (parsed != null && parsed > 0) return parsed;
    }

    return 0;
  }

  static String getWorkerRatingFormatted(String workerName, {String? loggedInWorkerName}) {
    final rating = getWorkerRating(workerName, loggedInWorkerName: loggedInWorkerName);
    return rating.toStringAsFixed(1);
  }

  static double getClientRating(String clientName) {
    if (clientName.trim().isEmpty) return 0.0;
    final cName = clientName.trim().toLowerCase();
    final matching = reviews
        .where((r) => !r.targetWasWorker && r.clientName != null && r.clientName!.trim().toLowerCase() == cName)
        .toList();

    if (matching.isNotEmpty) {
      return matching.fold<int>(0, (s, r) => s + r.rating) / matching.length;
    }
    return 0.0;
  }

  static int getClientReviewCount(String clientName) {
    if (clientName.trim().isEmpty) return 0;
    final cName = clientName.trim().toLowerCase();
    final matching = reviews
        .where((r) => !r.targetWasWorker && r.clientName != null && r.clientName!.trim().toLowerCase() == cName)
        .toList();

    return matching.length;
  }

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

  static final List<ServiceGig> mockGigs = [
    ServiceGig(
      id: 'gig-1',
      title: 'Emergency Pipe Leak & Burst Repair',
      category: 'Plumbing',
      price: r'$95',
      priceType: 'Flat Rate',
      turnaround: '< 2 hrs',
      description: 'Rapid response leak diagnostic and instant repair for bursting pipes, kitchen sinks, and leaking valves. High pressure testing included.',
      whatsIncluded: [
        'Complete leak diagnostic & pressure check',
        'Up to 1.5 hours on-site labor included',
        'Standard PVC / Copper replacement fittings',
        '90-Day ServLocal Workmanship Guarantee',
        'Clean up & sanitation of workspace after job'
      ],
      workerName: 'Marcus Johnson',
      workerAvatar: 'MJ',
      workerRating: 4.9,
      reviewCount: 127,
      workerId: 'pro-1',
      workerBio: 'Master Plumber with 10+ years Bay Area experience. Specialized in rapid emergency repairs, water heaters, and pipe re-piping.',
      viewsCount: 284,
      bookingsCount: 42,
    ),
    ServiceGig(
      id: 'gig-2',
      title: 'Tankless Water Heater Installation & Upgrade',
      category: 'Plumbing',
      price: r'$280',
      priceType: 'Flat Rate',
      turnaround: 'Same Day',
      description: 'Professional tankless or standard water heater mounting, gas line connection, and safety pressure valve installation.',
      whatsIncluded: [
        'Removal & eco-disposal of old heater',
        'Gas line & thermal expansion valve fitting',
        'Complete hot water flow rate calibration',
        '1-Year labor & parts warranty'
      ],
      workerName: 'Marcus Johnson',
      workerAvatar: 'MJ',
      workerRating: 4.9,
      reviewCount: 127,
      workerId: 'pro-1',
      workerBio: 'Master Plumber with 10+ years Bay Area experience.',
      viewsCount: 198,
      bookingsCount: 19,
    ),
    ServiceGig(
      id: 'gig-3',
      title: 'Electrical Outlet & Circuit Breaker Repair',
      category: 'Electrical',
      price: r'$85',
      priceType: 'Hourly',
      turnaround: '< 2 hrs',
      description: 'Safe troubleshooting of tripping breakers, faulty outlets, GFCI installations, and smart switch wiring upgrades.',
      whatsIncluded: [
        'Voltage testing & circuit load analysis',
        'Up to 2 replacement GFCI outlets included',
        'Code safety inspection & grounding test'
      ],
      workerName: 'Sarah Chen',
      workerAvatar: 'SC',
      workerRating: 5.0,
      reviewCount: 88,
      workerId: 'pro-4',
      workerBio: 'Certified Journeyman Electrician. Specialized in home automation, breaker panels, and safety inspections.',
      viewsCount: 165,
      bookingsCount: 23,
    ),
    ServiceGig(
      id: 'gig-4',
      title: 'Refrigerator & Appliance Repair',
      category: 'Appliance Repair',
      price: r'$75',
      priceType: 'Visit Fee',
      turnaround: '< 2 hrs',
      description: 'Expert diagnostic for non-cooling fridges, noisy compressors, washing machine drainage, and dishwasher leaks.',
      whatsIncluded: [
        'Full multi-point electrical & compressor diagnostic',
        'Diagnostic fee applied directly towards repair',
        'Genuine OEM factory replacement parts'
      ],
      workerName: 'Tariq Rahim',
      workerAvatar: 'TR',
      workerRating: 5.0,
      reviewCount: 143,
      workerId: 'pro-10',
      workerBio: 'Certified Appliance Repair Specialist with 12+ years experience servicing all major domestic & imported brands.',
      viewsCount: 312,
      bookingsCount: 56,
    ),
    ServiceGig(
      id: 'gig-5',
      title: 'Full House Deep Cleaning & Move-Out Sanitation',
      category: 'Cleaning',
      price: r'$120',
      priceType: 'Flat Rate',
      turnaround: 'Same Day',
      description: 'Comprehensive deep cleaning service covering kitchen appliances, bathrooms, windows, baseboards, and hardwood floors.',
      whatsIncluded: [
        'Eco-friendly non-toxic cleaning supplies provided',
        'Kitchen deep scrub & oven degreasing',
        'Bathroom tile descaling & mirror shine',
        'Vacuuming & high-traffic floor disinfection'
      ],
      workerName: 'Amara Williams',
      workerAvatar: 'AW',
      workerRating: 4.8,
      reviewCount: 94,
      workerId: 'pro-3',
      workerBio: 'Professional Home & Office Detailer. Eco-friendly products, meticulous eye for detail, and guaranteed satisfaction.',
      viewsCount: 220,
      bookingsCount: 38,
    ),
    ServiceGig(
      id: 'gig-6',
      title: 'HVAC Air Conditioner & Furnace Tune-Up',
      category: 'HVAC',
      price: r'$110',
      priceType: 'Flat Rate',
      turnaround: '< 2 hrs',
      description: 'Pre-season AC performance inspection, refrigerant check, filter replacement, and duct airflow optimization.',
      whatsIncluded: [
        'High-efficiency MERV air filter replacement',
        'Refrigerant pressure level verification',
        'Thermostat calibration & duct airflow test'
      ],
      workerName: 'Carlos Ruiz',
      workerAvatar: 'CR',
      workerRating: 4.9,
      reviewCount: 112,
      workerId: 'pro-11',
      workerBio: 'EPA Certified HVAC Technician. Heating & cooling optimization, emergency AC fixes, and ductwork maintenance.',
      viewsCount: 185,
      bookingsCount: 29,
    ),
  ];
}
