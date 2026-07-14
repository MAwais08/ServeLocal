import 'package:flutter/material.dart';

class DummyCategory {
  const DummyCategory({
    required this.label,
    required this.icon,
    required this.bgColor,
  });

  final String label;
  final String icon;
  final Color bgColor;
}

class DummyReview {
  const DummyReview({
    required this.clientName,
    required this.rating,
    required this.date,
    required this.comment,
  });

  final String clientName;
  final double rating;
  final String date;
  final String comment;
}

class DummyWorker {
  const DummyWorker({
    required this.name,
    required this.initials,
    required this.trade,
    required this.rating,
    required this.reviewsCount,
    required this.distance,
    required this.responseTime,
    required this.price,
    required this.priceLabel,
    required this.bio,
    required this.gradient,
    this.reviews = const [],
    this.isFavourite = false,
  });

  final String name;
  final String initials;
  final String trade;
  final double rating;
  final int reviewsCount;
  final String distance;
  final String responseTime;
  final double price;
  final String priceLabel;
  final String bio;
  final Gradient gradient;
  final List<DummyReview> reviews;
  final bool isFavourite;

  DummyWorker copyWith({bool? isFavourite}) {
    return DummyWorker(
      name: name,
      initials: initials,
      trade: trade,
      rating: rating,
      reviewsCount: reviewsCount,
      distance: distance,
      responseTime: responseTime,
      price: price,
      priceLabel: priceLabel,
      bio: bio,
      gradient: gradient,
      reviews: reviews,
      isFavourite: isFavourite ?? this.isFavourite,
    );
  }
}

class DummyJobPost {
  DummyJobPost({
    required this.id,
    required this.title,
    required this.category,
    required this.description,
    required this.urgency,
    required this.budget,
    required this.offersCount,
    required this.date,
    this.offers = const [],
  });

  final String id;
  final String title;
  final String category;
  final String description;
  final String urgency;
  final double budget;
  final int offersCount;
  final String date;
  final List<DummyJobOffer> offers;
}

class DummyJobOffer {
  const DummyJobOffer({
    required this.id,
    required this.workerName,
    required this.trade,
    required this.price,
    required this.message,
    required this.rating,
    required this.reviewsCount,
    required this.initials,
    required this.gradient,
  });

  final String id;
  final String workerName;
  final String trade;
  final double price;
  final String message;
  final double rating;
  final int reviewsCount;
  final String initials;
  final Gradient gradient;
}

class DummyBooking {
  DummyBooking({
    required this.id,
    required this.workerName,
    required this.trade,
    required this.initials,
    required this.gradient,
    required this.date,
    required this.time,
    required this.status, // 'active', 'completed', 'cancelled'
    required this.amount,
    required this.address,
    required this.jobDetails,
    this.progressStep = 1, // 1: Confirmed, 2: Pro on the way, 3: In progress, 4: Completed
  });

  final String id;
  final String workerName;
  final String trade;
  final String initials;
  final Gradient gradient;
  final String date;
  final String time;
  String status;
  final double amount;
  final String address;
  final String jobDetails;
  int progressStep;
}

class DummyChatMessage {
  const DummyChatMessage({
    required this.sender, // 'client', 'worker'
    required this.text,
    required this.time,
    this.isCard = false,
    this.cardTitle,
    this.cardDetails,
    this.cardAction,
  });

  final String sender;
  final String text;
  final String time;
  final bool isCard;
  final String? cardTitle;
  final String? cardDetails;
  final String? cardAction;
}

class DummyConversation {
  DummyConversation({
    required this.id,
    required this.name,
    required this.initials,
    required this.trade,
    required this.gradient,
    required this.lastMessage,
    required this.time,
    required this.unreadCount,
    this.messages = const [],
  });

  final String id;
  final String name;
  final String initials;
  final String trade;
  final Gradient gradient;
  final String lastMessage;
  final String time;
  int unreadCount;
  List<DummyChatMessage> messages;
}

class DummyNotification {
  const DummyNotification({
    required this.title,
    required this.body,
    required this.time,
    this.isRead = false,
  });

  final String title;
  final String body;
  final String time;
  final bool isRead;
}

class DummyData {
  DummyData._();

  static const categories = [
    DummyCategory(label: 'Plumbing', icon: '🔧', bgColor: Color(0xFFE8F0FF)),
    DummyCategory(label: 'Electrical', icon: '⚡', bgColor: Color(0xFFFFF6DA)),
    DummyCategory(label: 'Cleaning', icon: '🧴', bgColor: Color(0xFFE5F7EC)),
    DummyCategory(label: 'Lawn Care', icon: '🌲', bgColor: Color(0xFFE5F7EC)),
    DummyCategory(label: 'Carpentry', icon: '🔨', bgColor: Color(0xFFFFEEE2)),
    DummyCategory(label: 'Tutoring', icon: '📖', bgColor: Color(0xFFF0E9FF)),
    DummyCategory(label: 'AC Repair', icon: '❄️', bgColor: Color(0xFFE3F4FB)),
    DummyCategory(label: 'Painting', icon: '🎨', bgColor: Color(0xFFFCE9F1)),
    DummyCategory(label: 'Moving', icon: '📦', bgColor: Color(0xFFFFF1E0)),
    DummyCategory(label: 'Pest Control', icon: '🐜', bgColor: Color(0xFFECEFF3)),
    DummyCategory(label: 'Pet Grooming', icon: '🐾', bgColor: Color(0xFFFBEAE6)),
    DummyCategory(label: 'Car Mechanic', icon: '🚗', bgColor: Color(0xFFE8F0FF)),
  ];

  static final workers = [
    DummyWorker(
      name: 'Marcus Johnson',
      initials: 'MJ',
      gradient: const LinearGradient(colors: [Color(0xFF0097A7), Color(0xFF00C2B8)]),
      trade: 'Master Plumber',
      rating: 4.9,
      reviewsCount: 127,
      distance: '1.2 mi',
      responseTime: '< 30 min',
      price: 75.0,
      priceLabel: 'visit fee',
      bio: '10+ years fixing pipes across the Bay Area. Expert in emergency repairs, full bathroom remodels, and water-heater installs. Licensed & fully insured.',
      reviews: const [
        DummyReview(clientName: 'Jenna T.', rating: 5.0, date: '2 days ago', comment: 'Marcus was fast, polite and fixed my burst kitchen pipe within 30 minutes! High quality work.'),
        DummyReview(clientName: 'David K.', rating: 4.8, date: '1 week ago', comment: 'Replaced our water heater. Professional service, reasonable cash price, highly recommended!'),
      ],
    ),
    DummyWorker(
      name: 'Amara Williams',
      initials: 'AW',
      gradient: const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFFA855F7)]),
      trade: 'Professional House Cleaner',
      rating: 4.9,
      reviewsCount: 201,
      distance: '2.1 mi',
      responseTime: '< 2 hrs',
      price: 65.0,
      priceLabel: 'visit fee',
      bio: 'Eco-friendly cleaning with obsessive attention to detail. Deep cleans, move-in/out, recurring weekly service available. 5-star rated since 2020.',
      reviews: const [
        DummyReview(clientName: 'Sophia R.', rating: 5.0, date: '3 days ago', comment: 'House is absolutely sparkling clean! Amara uses organic products which I love.'),
      ],
    ),
    DummyWorker(
      name: 'Sarah Chen',
      initials: 'SC',
      gradient: const LinearGradient(colors: [Color(0xFFF59E0B), Color(0xFFFBBF24)]),
      trade: 'Math & Science Tutor',
      rating: 5.0,
      reviewsCount: 88,
      distance: '0.6 mi',
      responseTime: 'Same day',
      price: 50.0,
      priceLabel: '/ hr',
      bio: 'Patient K-12 and college tutor specializing in algebra, calculus, chemistry and physics. In-home or online. Helped 300+ students raise their grades.',
      reviews: const [
        DummyReview(clientName: 'Thomas L.', rating: 5.0, date: 'Last week', comment: 'Sarah explained calculus in a way my son finally understood. His grade went from C to A!'),
      ],
    ),
  ];

  static final clientBookings = [
    DummyBooking(
      id: 'B-8491',
      workerName: 'Marcus Johnson',
      trade: 'Master Plumber',
      initials: 'MJ',
      gradient: const LinearGradient(colors: [Color(0xFF0097A7), Color(0xFF00C2B8)]),
      date: 'Today, Jul 12',
      time: '2:30 PM',
      status: 'active',
      amount: 75.0,
      address: '244 California St, San Francisco, CA',
      jobDetails: 'Leaking kitchen faucet needs gasket replacement. Water is pooling under the sink cabinet.',
      progressStep: 2, // Pro on the way
    ),
    DummyBooking(
      id: 'B-7389',
      workerName: 'Amara Williams',
      trade: 'Professional House Cleaner',
      initials: 'AW',
      gradient: const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFFA855F7)]),
      date: 'Jul 8, 2026',
      time: '9:00 AM',
      status: 'completed',
      amount: 130.0,
      address: '244 California St, San Francisco, CA',
      jobDetails: 'Full 2-bedroom apartment deep cleaning. Vacuuming, dusting, kitchen countertops, bathroom scrub.',
      progressStep: 4,
    ),
  ];

  static final clientJobPosts = [
    DummyJobPost(
      id: 'JP-9281',
      title: 'Fix Flickering Lights in Living Room',
      category: 'Electrical',
      description: 'Three recessed lights in my living room are constantly flickering. I replaced the bulbs but the issue persists, likely a bad dimmer switch or wiring problem.',
      urgency: 'Medium',
      budget: 120.0,
      offersCount: 2,
      date: 'Today, 10:15 AM',
      offers: [
        const DummyJobOffer(
          id: 'JO-1',
          workerName: 'Arthur Dent',
          trade: 'Licensed Electrician',
          price: 110.0,
          message: 'Hi! I can come check this dimmer switch today. Sounds like a faulty switch switch or loose connection in the junction box. Fixed fee, cash direct.',
          rating: 4.8,
          reviewsCount: 42,
          initials: 'AD',
          gradient: LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFF87171)]),
        ),
        const DummyJobOffer(
          id: 'JO-2',
          workerName: 'Ken Masters',
          trade: 'Electrical General Pro',
          price: 90.0,
          message: 'Experienced handyman. I do dimmer replacements all the time. Can fix this quickly. Let me know if you want me to come over.',
          rating: 4.7,
          reviewsCount: 31,
          initials: 'KM',
          gradient: LinearGradient(colors: [Color(0xFF3B82F6), Color(0xFF60A5FA)]),
        ),
      ],
    ),
  ];

  static final clientConversations = [
    DummyConversation(
      id: 'C-1',
      name: 'Marcus Johnson',
      initials: 'MJ',
      trade: 'Master Plumber',
      gradient: const LinearGradient(colors: [Color(0xFF0097A7), Color(0xFF00C2B8)]),
      lastMessage: 'I am on my way to your address now.',
      time: '2:15 PM',
      unreadCount: 1,
      messages: [
        const DummyChatMessage(sender: 'client', text: 'Hi Marcus, I booked you for the kitchen sink leak.', time: '1:45 PM'),
        const DummyChatMessage(sender: 'worker', text: 'Thanks for the booking! I see it is at 2:30 PM. I will bring the typical gasket sizes.', time: '1:50 PM'),
        const DummyChatMessage(sender: 'client', text: 'Great, see you then.', time: '1:52 PM'),
        const DummyChatMessage(sender: 'worker', text: 'I am on my way to your address now.', time: '2:15 PM'),
      ],
    ),
    DummyConversation(
      id: 'C-2',
      name: 'Amara Williams',
      initials: 'AW',
      trade: 'Professional House Cleaner',
      gradient: const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFFA855F7)]),
      lastMessage: 'Job is completed! Please rate and review.',
      time: 'Jul 8',
      unreadCount: 0,
      messages: [
        const DummyChatMessage(sender: 'client', text: 'Hello, what products do you use for deep cleaning?', time: 'Jul 7, 3:30 PM'),
        const DummyChatMessage(sender: 'worker', text: 'Hello! I use plant-based, non-toxic eco cleaners. Safe for children and pets.', time: 'Jul 7, 3:35 PM'),
        const DummyChatMessage(sender: 'client', text: 'Perfect. Looking forward to the clean tomorrow.', time: 'Jul 7, 3:40 PM'),
        const DummyChatMessage(
          sender: 'worker',
          text: 'Proposed appointment confirmed for Jul 8, 9:00 AM.',
          time: 'Jul 7, 3:45 PM',
          isCard: true,
          cardTitle: 'Booking Confirmed ✓',
          cardDetails: 'Jul 8, 9:00 AM · \$130 (Paid in cash)',
        ),
        const DummyChatMessage(sender: 'worker', text: 'Job is completed! Please rate and review.', time: 'Jul 8, 12:15 PM'),
      ],
    ),
  ];

  static const clientNotifications = [
    DummyNotification(title: 'Booking Confirmed ✓', body: 'Marcus Johnson has accepted your plumbing service request for 2:30 PM today.', time: '10 min ago'),
    DummyNotification(title: 'New Offer Received', body: 'Arthur Dent sent you a \$110 offer for "Fix Flickering Lights".', time: '1 hour ago'),
    DummyNotification(title: 'Job Completed', body: 'Amara Williams marked your cleaning job as completed. Tap to leave a review.', time: '4 days ago'),
  ];

  // ================= WORKER MODE DUMMY DATA =================
  static final workerDashboardStats = {
    'earningsThisMonth': 1180.00,
    'jobsCompleted': 18,
    'activeRequests': 1,
    'unreadChatCount': 2,
    'online': true,
  };

  static final workerIncomingRequest = {
    'clientName': 'Jenna Torres',
    'avatar': 'JT',
    'location': 'Downtown SF · 0.8 mi away',
    'service': 'Clogged Drain Repair',
    'proposedPrice': 85.0,
    'message': 'My master bathroom tub is draining extremely slowly, almost clogged. Need someone with a drain snake today.',
  };

  static final workerJobBoard = [
    DummyJobPost(
      id: 'JP-1',
      title: 'Emergency: Burst Pipe in Laundry Room',
      category: 'Plumbing',
      description: 'Cold water line behind my washing machine has a pinhole leak and is spraying water. Main valve is turned off but need this repaired immediately!',
      urgency: 'High',
      budget: 150.0,
      offersCount: 1,
      date: '5 min ago',
    ),
    DummyJobPost(
      id: 'JP-2',
      title: 'Install New Toilet and Vanity',
      category: 'Plumbing',
      description: 'I bought a new Kohler toilet and a 30-inch vanity from Home Depot. Need a professional to remove the old ones, install the new toilet, mount the vanity and connect the faucet.',
      urgency: 'Low',
      budget: 350.0,
      offersCount: 3,
      date: '2 hours ago',
    ),
  ];

  static final workerBookings = [
    DummyBooking(
      id: 'B-1002',
      workerName: 'John Doe (Client)',
      trade: 'Client',
      initials: 'JD',
      gradient: const LinearGradient(colors: [Color(0xFF1E293B), Color(0xFF334155)]),
      date: 'Today, Jul 12',
      time: '4:00 PM',
      status: 'active',
      amount: 95.0,
      address: '150 Post St, San Francisco, CA',
      jobDetails: 'Bathroom faucet replacement. I have the new Delta faucet, just need the old one uninstalled and new one fitted.',
      progressStep: 1, // Confirmed
    ),
    DummyBooking(
      id: 'B-1001',
      workerName: 'Alice Vance',
      trade: 'Client',
      initials: 'AV',
      gradient: const LinearGradient(colors: [Color(0xFF059669), Color(0xFF10B981)]),
      date: 'Jul 10, 2026',
      time: '11:30 AM',
      status: 'completed',
      amount: 180.0,
      address: '888 Brannan St, San Francisco, CA',
      jobDetails: 'Kitchen sink pipe repiping. Fixed the leaky P-trap and replaced corroded copper joint lines.',
      progressStep: 4,
    ),
  ];

  static final workerEarningsHistory = [
    {'date': 'Jul 12, 2026', 'job': 'Kitchen Leak Fix', 'amount': 75.0, 'client': 'Jenna Torres'},
    {'date': 'Jul 10, 2026', 'job': 'P-Trap Repiping', 'amount': 180.0, 'client': 'Alice Vance'},
    {'date': 'Jul 07, 2026', 'job': 'Shower Cartridge Replace', 'amount': 120.0, 'client': 'Mark S.'},
    {'date': 'Jul 05, 2026', 'job': 'Emergency Valve Repair', 'amount': 250.0, 'client': 'Stacy P.'},
    {'date': 'Jun 28, 2026', 'job': 'Dishwasher Install', 'amount': 150.0, 'client': 'Robert L.'},
  ];
}
