import 'dart:typed_data';

import '../data/mock_data.dart';
import '../theme.dart';

enum UserRole { client, pro }

class AppUser {
  const AppUser({
    this.id = '',
    required this.name,
    required this.email,
    this.phone = '',
    this.role = UserRole.client,
    this.location = '',
    this.avatarUrl,
    this.verificationStatus,
    this.clientProfile,
    this.workerProfile,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final roleStr = (json['role'] as String? ?? '').toUpperCase();
    final workerProf = json['workerProfile'] is Map<String, dynamic> ? json['workerProfile'] as Map<String, dynamic> : null;
    final verStatus = json['verificationStatus'] as String? ?? (workerProf != null ? workerProf['verificationStatus'] as String? : null);
    return AppUser(
      id: json['id'] as String? ?? '',
      name: json['fullName'] as String? ?? json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      role: (roleStr == 'WORKER' || roleStr == 'PRO') ? UserRole.pro : UserRole.client,
      location: json['location'] as String? ?? '',
      avatarUrl: json['avatarUrl'] as String?,
      verificationStatus: verStatus,
      clientProfile: json['clientProfile'] is Map<String, dynamic> ? json['clientProfile'] as Map<String, dynamic> : null,
      workerProfile: workerProf,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
        'role': role == UserRole.pro ? 'WORKER' : 'CLIENT',
        'location': location,
        if (avatarUrl != null) 'avatarUrl': avatarUrl,
        if (verificationStatus != null) 'verificationStatus': verificationStatus,
        if (clientProfile != null) 'clientProfile': clientProfile,
        if (workerProfile != null) 'workerProfile': workerProfile,
      };

  final String id;
  final String name;
  final String email;
  final String phone;
  final UserRole role;
  final String location;
  final String? avatarUrl;
  final String? verificationStatus;
  final Map<String, dynamic>? clientProfile;
  final Map<String, dynamic>? workerProfile;

  String get firstName => name.trim().isEmpty ? 'there' : name.trim().split(RegExp(r'\s+')).first;
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }
}

/// Mutable signup draft carried across Create Account → Verify → Preferences.
class SignupDraft {
  String name = '';
  String email = '';
  String phone = '';
  String password = '';
  final Set<String> categories = {};
  String location = '';
  Uint8List? avatarBytes;

  AppUser toUser(UserRole role) => AppUser(name: name, email: email, phone: phone, role: role);
}

enum BookingStatus { pending, confirmed, inProgress, proposed, declined, awaitingClientReview, past, expired }

/// Dynamic helper for displaying a client's real average rating (calculated from worker reviews).
String displayClientRating(Booking b) {
  final rating = MockData.getClientRating(b.clientName);
  final count = MockData.getClientReviewCount(b.clientName);
  if (count > 0 && rating > 0) {
    return '${rating.toStringAsFixed(1)} rating';
  }
  if (b.workerRatingOfClient != null && b.workerRatingOfClient! > 0) {
    return '${b.workerRatingOfClient!.toDouble().toStringAsFixed(1)} rating';
  }
  return '0.0 rating';
}


/// Mutable draft accumulated across the 3-step booking flow.
class BookingDraft {
  BookingDraft({this.pro});

  Pro? pro;
  DateTime? selectedDateTime;
  String dateLabel = '';
  String timeLabel = '';
  String address = '';
  String? quoteId;

  String issueType = '';
  String description = '';
  String accessNotes = '';
  double visitFee = 75;
  double repairEst = 0;
  final List<Uint8List> photos = [];

  double get total => visitFee + repairEst;
  String get serviceLabel => issueType.isEmpty ? 'Service visit' : issueType;
}

extension StringTotalExt on String {
  String toStringAsFixed(int fractionDigits) {
    final clean = replaceAll(RegExp(r'[^\d.]'), '');
    final val = double.tryParse(clean);
    if (val != null) return val.toStringAsFixed(fractionDigits);
    return this;
  }
}

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return 'SP';
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
}

class Booking {
  Booking({
    this.id = '',
    required this.ref,
    required this.pro,
    required this.service,
    required this.dateLabel,
    required this.timeLabel,
    required this.address,
    required dynamic total,
    this.status = BookingStatus.confirmed,
    this.description = '',
    this.clientId = '',
    this.clientName = 'Client',
    this.clientInitials = 'C',
    this.cashReceived,
    this.scheduledAt,
  }) : total = total is String
            ? (total.startsWith(r'$') ? total : '\$$total')
            : '\$${(total as num).toStringAsFixed(0)}';

  factory Booking.fromJson(Map<String, dynamic> json) {
    final workerObj = json['worker'] as Map<String, dynamic>?;
    final rawStatus = json['status']?.toString().toUpperCase() ?? 'PENDING';
    final status = switch (rawStatus) {
      'CONFIRMED' => BookingStatus.confirmed,
      'ACCEPTED' => BookingStatus.confirmed,
      'IN_PROGRESS' => BookingStatus.inProgress,
      'COMPLETED' => BookingStatus.past,
      'DECLINED' => BookingStatus.declined,
      'CANCELLED' => BookingStatus.declined,
      'EXPIRED' => BookingStatus.expired,
      _ => BookingStatus.pending,
    };

    DateTime? parsedScheduledAt;
    if (json['scheduledAt'] is String) {
      try {
        parsedScheduledAt = DateTime.parse(json['scheduledAt'] as String).toLocal();
      } catch (_) {}
    }
    final scheduledDate = parsedScheduledAt ?? DateTime.now();

    final dateStr = '${scheduledDate.month}/${scheduledDate.day}/${scheduledDate.year}';
    final hour = scheduledDate.hour > 12 ? scheduledDate.hour - 12 : (scheduledDate.hour == 0 ? 12 : scheduledDate.hour);
    final period = scheduledDate.hour >= 12 ? 'PM' : 'AM';
    final minuteStr = scheduledDate.minute.toString().padLeft(2, '0');
    final timeStr = '$hour:$minuteStr $period';

    // Parse finalAmount robustly: Prisma Decimal may arrive as "100", "100.00",
    // int 100, or double 100.0. Fall back to workerVisitFee only when the
    // booking genuinely has no amount recorded (null in DB).
    final rawAmount = json['finalAmount'] ?? json['price'] ?? workerObj?['visitFee'] ?? '0';
    final parsedAmt = double.tryParse(rawAmount.toString().replaceAll(RegExp(r'[^\d.]'), ''));
    final amount = parsedAmt != null ? parsedAmt.toStringAsFixed(0) : rawAmount.toString();

    final rawId = json['id'] as String? ?? '';
    final idSegment = rawId.length >= 6 ? rawId.substring(0, 6) : rawId.padRight(6, '0');

    final clientObj = json['client'] as Map<String, dynamic>?;
    final cId = clientObj?['id'] as String? ?? '';
    final cName = clientObj?['fullName'] as String? ?? json['clientName'] as String? ?? 'Client';
    final cInitials = _initials(cName);

    String pDate = '';
    String pTime = '';
    BookingStatus finalStatus = status;

    if (json['proposedAt'] is String && status == BookingStatus.pending) {
      try {
        final pdt = DateTime.parse(json['proposedAt'] as String).toLocal();
        pDate = '${pdt.month}/${pdt.day}/${pdt.year}';
        final pHour = pdt.hour > 12 ? pdt.hour - 12 : (pdt.hour == 0 ? 12 : pdt.hour);
        final pPeriod = pdt.hour >= 12 ? 'PM' : 'AM';
        final pMin = pdt.minute.toString().padLeft(2, '0');
        pTime = '$pHour:$pMin $pPeriod';
        finalStatus = BookingStatus.proposed;
      } catch (_) {}
    }

    final b = Booking(
      id: json['id'] as String? ?? '',
      ref: 'BK-#${idSegment.toUpperCase()}',
      pro: Pro(
        id: json['workerId'] as String? ?? '',
        name: workerObj?['fullName'] as String? ?? 'Service Professional',
        initials: _initials(workerObj?['fullName'] as String? ?? 'SP'),
        gradient: SL.avatarTeal,
        trade: workerObj?['trade'] as String? ?? 'General Pro',
        rating: '0.0',
        reviews: '0 reviews',
        distance: '2.5 mi',
        response: '< 2 hrs',
        price: '\$${workerObj?['visitFee'] ?? '50'}',
        bio: 'Licensed Master Professional',
        phone: workerObj?['phone'] as String?,
      ),
      service: json['description'] as String? ?? 'Local Service',
      dateLabel: dateStr,
      timeLabel: timeStr,
      address: json['address'] as String? ?? '',
      total: '\$$amount',
      status: finalStatus,
      description: json['description'] as String? ?? '',
      clientId: cId,
      clientName: cName,
      clientInitials: cInitials,
      cashReceived: json['finalAmount'] != null ? double.tryParse(json['finalAmount'].toString()) : null,
      scheduledAt: parsedScheduledAt,
    );
    b.proposedDate = pDate;
    b.proposedTime = pTime;

    // Parse client→worker reviews (Review table).
    final reviewsList = json['reviews'] as List<dynamic>?;
    if (reviewsList != null) {
      for (final r in reviewsList) {
        if (r is Map<String, dynamic>) {
          final targetWasWorker = r['targetWasWorker'] as bool? ?? true;
          final rating = r['rating'] as int? ?? 5;
          final comment = r['comment'] as String? ?? '';
          final tagsList = (r['tags'] as List<dynamic>?)?.cast<String>() ?? <String>[];
          final authorObj = r['author'] as Map<String, dynamic>?;
          final authorName = authorObj?['fullName'] as String? ?? (targetWasWorker ? cName : b.pro.name);

          b.parsedReviews.add(
            Review(
              authorName,
              _initials(authorName),
              targetWasWorker ? SL.avatarOrange : SL.avatarTeal,
              rating,
              'Recently',
              comment,
              tags: tagsList,
              workerName: b.pro.name,
              targetWasWorker: targetWasWorker,
              clientName: cName,
            ),
          );

          if (targetWasWorker) {
            b.reviewed = true;
          }
        }
      }
    }

    // Parse worker→client reviews (WorkerReview table — new separate model).
    final workerReviewsList = json['workerReviews'] as List<dynamic>?;
    if (workerReviewsList != null && workerReviewsList.isNotEmpty) {
      final wr = workerReviewsList.first;
      if (wr is Map<String, dynamic>) {
        final rating = wr['rating'] as int? ?? 0;
        final comment = wr['comment'] as String? ?? '';
        b.workerReviewed = true;
        b.workerRatingOfClient = rating;
        b.workerReviewNote = comment;
      }
    }

    return b;
  }


  final String id;
  final String ref;
  final Pro pro;
  final String service;
  final String address;
  final String total;
  final String description;
  final String clientId;
  final String clientName;
  final String clientInitials;

  // Mutable so the request → accept/propose → confirm flow can update in place.
  String dateLabel;
  String timeLabel;
  BookingStatus status;
  String proposedDate = '';
  String proposedTime = '';
  bool reviewed = false; // client has left a review for the pro
  bool workerReviewed = false; // worker has left a review for the client
  int? workerRatingOfClient;
  String? workerReviewNote;
  double? cashReceived; // what the worker actually logged as collected
  final DateTime? scheduledAt; // when the appointment is scheduled for; null if unknown
  final List<Review> parsedReviews = [];

  bool get hasProposal => proposedDate.isNotEmpty || proposedTime.isNotEmpty;
}

/// Mutable draft for Post-a-Job → Offers.
class JobDraft {
  String category = 'Plumbing';
  String title = '';
  String description = '';
  String location = '142 Market St, San Francisco';
  String urgency = 'ASAP';
  String budget = 'Open to quotes';
  final List<Uint8List> photos = [];
}

enum JobStatus { active, inProgress, completed, cancelled }

class JobPost {
  const JobPost({
    required this.id,
    required this.category,
    required this.title,
    required this.description,
    required this.location,
    required this.urgency,
    this.status = JobStatus.active,
    this.budget = r'$100 - $150',
    this.budgetMin,
    this.budgetMax,
    this.budgetMode,
    this.postedTime = 'Just now',
    this.views = 0,
    this.offers = 0,
    this.assignedProName,
    this.categoryId,
    this.hasOffered = false,
    this.offersList = const [],
  });

  factory JobPost.fromJson(Map<String, dynamic> json) {
    final cat = json['category'];
    final categoryName = cat is Map ? (cat['name'] ?? '') : (cat?.toString() ?? '');
    final categoryId = json['categoryId'] as String? ?? (cat is Map ? cat['id'] as String? : null);
    final rawStatus = json['status']?.toString().toUpperCase() ?? 'ACTIVE';
    final status = (rawStatus == 'IN_PROGRESS' || rawStatus == 'FILLED')
        ? JobStatus.inProgress
        : (rawStatus == 'COMPLETED'
            ? JobStatus.completed
            : (rawStatus == 'CANCELLED' ? JobStatus.cancelled : JobStatus.active));

    double? parseNum(dynamic val) {
      if (val == null) return null;
      if (val is num) return val.toDouble();
      if (val is String) return double.tryParse(val);
      return null;
    }

    final double? rawBudgetMin = parseNum(json['budgetMin']);
    final double? rawBudgetMax = parseNum(json['budgetMax']);
    final String? rawBudgetMode = json['budgetMode'] as String?;

    String formattedBudget = r'$100 - $150';
    if (json.containsKey('budget')) {
      formattedBudget = json['budget'] as String? ?? r'$100 - $150';
    } else if (rawBudgetMode == 'OPEN_TO_QUOTES') {
      formattedBudget = 'Open to quotes';
    } else if (rawBudgetMode == 'SET_RANGE' && rawBudgetMin != null && rawBudgetMax != null) {
      formattedBudget = '\$${rawBudgetMin.toInt()} - \$${rawBudgetMax.toInt()}';
    } else if (rawBudgetMin != null && rawBudgetMax != null) {
      formattedBudget = '\$${rawBudgetMin.toInt()} - \$${rawBudgetMax.toInt()}';
    }

    double? finalMin = rawBudgetMin;
    double? finalMax = rawBudgetMax;
    if (finalMin == null || finalMax == null) {
      final match = RegExp(r'\$(\d+(?:\.\d+)?)\s*-\s*\$(\d+(?:\.\d+)?)').firstMatch(formattedBudget);
      if (match != null) {
        finalMin ??= double.tryParse(match.group(1)!);
        finalMax ??= double.tryParse(match.group(2)!);
      }
    }

    final rawUrgency = json['urgency']?.toString() ?? 'ASAP';
    final urgencyStr = switch (rawUrgency) {
      'THIS_WEEK' => 'This week',
      'FLEXIBLE' => 'Flexible',
      _ => 'ASAP',
    };

    final rawLocation = json['location'] as String? ??
        json['areaLabel'] as String? ??
        json['address'] as String? ??
        'San Francisco, CA';

    final List<JobOffer> parsedOffers = [];
    if (json['offers'] is List) {
      for (final item in (json['offers'] as List)) {
        if (item is Map<String, dynamic>) {
          parsedOffers.add(JobOffer.fromJson(item));
        }
      }
    }

    final offersCount = json['offers'] is List
        ? (json['offers'] as List).length
        : (json['offers'] as int? ?? parsedOffers.length);

    String timeAgo = 'Just now';
    if (json['createdAt'] != null) {
      try {
        final dt = DateTime.parse(json['createdAt'] as String).toLocal();
        final diff = DateTime.now().difference(dt);
        if (diff.inMinutes < 60) {
          timeAgo = '${diff.inMinutes <= 1 ? 1 : diff.inMinutes} mins ago';
        } else if (diff.inHours < 24) {
          timeAgo = '${diff.inHours} hours ago';
        } else {
          timeAgo = '${diff.inDays} days ago';
        }
      } catch (_) {}
    }

    return JobPost(
      id: json['id'] as String? ?? '',
      category: categoryName.isNotEmpty ? categoryName : 'General',
      categoryId: categoryId,
      title: json['title'] as String? ?? '',
      description: json['description'] as String? ?? '',
      location: rawLocation,
      urgency: urgencyStr,
      status: status,
      budget: formattedBudget,
      budgetMin: finalMin,
      budgetMax: finalMax,
      budgetMode: rawBudgetMode,
      postedTime: json['postedTime'] as String? ?? timeAgo,
      views: json['views'] as int? ?? 12,
      offers: offersCount,
      assignedProName: json['assignedProName'] as String?,
      hasOffered: json['hasOffered'] as bool? ?? false,
      offersList: parsedOffers,
    );
  }

  final String id;
  final String category;
  final String? categoryId;
  final String title;
  final String description;
  final String location;
  final String urgency;
  final JobStatus status;
  final String budget;
  final double? budgetMin;
  final double? budgetMax;
  final String? budgetMode;
  final String postedTime;
  final int views;
  final int offers;
  final String? assignedProName;
  final bool hasOffered;
  final List<JobOffer> offersList;
}

/// A worker's service line item (name + starting price), editable at runtime.
class PricedService {
  PricedService(this.name, this.price);
  String name;
  String price;
}

/// Rich Service Gig model representing a worker's offered service package (Fiverr/TaskRabbit style).
class ServiceGig {
  ServiceGig({
    required this.id,
    required this.title,
    required this.category,
    required this.price,
    this.priceType = 'Flat Rate',
    this.turnaround = '< 2 hrs',
    required this.description,
    this.whatsIncluded = const [],
    this.isActive = true,
    required this.workerName,
    required this.workerAvatar,
    this.workerRating = 0.0,
    this.reviewCount = 0,
    this.workerId = '',
    this.workerBio = 'Licensed Master Professional with 10+ years experience in emergency local repairs.',
    this.viewsCount = 142,
    this.bookingsCount = 28,
    this.photos = const [],
    this.photoUrls = const [],
  });

  final String id;
  String title;
  String category;
  String price;
  String priceType; // 'Flat Rate', 'Hourly', 'Visit Fee'
  String turnaround; // '< 2 hrs', '2-4 hrs', 'Same Day'
  String description;
  List<String> whatsIncluded;
  bool isActive;
  final String workerName;
  final String workerAvatar;
  final double workerRating;
  final int reviewCount;
  final String workerId;
  final String workerBio;
  int viewsCount;
  int bookingsCount;
  List<Uint8List> photos;
  List<String> photoUrls;

  factory ServiceGig.fromJson(Map<String, dynamic> json) {
    final catObj = json['category'] as Map<String, dynamic>?;
    final workerObj = json['worker'] as Map<String, dynamic>?;
    final rawPriceType = json['priceType'] as String? ?? 'FIXED';

    return ServiceGig(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      category: catObj?['name'] as String? ?? 'General',
      price: '\$${json['price'] ?? '0'}',
      priceType: switch (rawPriceType) {
        'HOURLY' => 'Hourly',
        'STARTING_AT' => 'Visit Fee',
        _ => 'Flat Rate',
      },
      turnaround: json['turnaround'] as String? ??
          (json['estimatedDurationMinutes'] != null
              ? '< ${json['estimatedDurationMinutes']} mins'
              : '< 2 hrs'),
      description: json['description'] as String? ?? '',
      whatsIncluded: ((json['whatsIncluded'] as List?)?.cast<String>() ?? const [])
              .where((s) => s.trim().isNotEmpty)
              .isNotEmpty
          ? (json['whatsIncluded'] as List).cast<String>().where((s) => s.trim().isNotEmpty).toList()
          : const [
              'Complete diagnostic & inspection',
              'Standard labor & fittings included',
              '90-Day Workmanship Guarantee',
            ],
      isActive: json['active'] as bool? ?? true,
      workerName: workerObj?['fullName'] as String? ?? 'Service Worker',
      workerAvatar: _initials(workerObj?['fullName'] as String? ?? 'SW'),
      workerRating: 0.0,
      reviewCount: 0,
      workerId: json['workerId'] as String? ?? '',
      workerBio: workerObj?['trade'] as String? ?? 'Verified Service Pro',
      viewsCount: json['viewsCount'] as int? ?? 0,
      bookingsCount: json['bookingsCount'] as int? ?? 0,
      photos: const [],
      photoUrls: (json['photoUrls'] as List<dynamic>?)?.cast<String>() ?? [],
    );
  }

  static String _initials(String name) {
    final parts = name.trim().split(' ');
    if (parts.length >= 2) return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    return name.isNotEmpty ? name[0].toUpperCase() : 'W';
  }
}

enum ChatItemKind { text, quote, image }

/// A single item in a chat conversation, mapped from the real backend
/// `Message`/`Quote` API by [ChatService]/[QuoteController's mapping logic] —
/// see chat_service.dart. [fromClient] means "sent by whoever is playing the
/// client role in this conversation" (not "sent by me"); each screen decides
/// whether an item reads as "mine" by comparing it against the viewer's own
/// role, so the same thread renders correctly from both sides.
class ChatItem {
  ChatItem({
    required this.kind,
    required this.fromClient,
    required this.time,
    this.text = '',
    this.title = '',
    this.price = '',
    this.date = '',
    this.proposedAt,
    this.refId = '',
    this.quoteStatus,
    this.accepted = false,
    this.imageUrl,
  });

  ChatItem.text({required this.fromClient, required this.time, required this.text})
      : kind = ChatItemKind.text,
        title = '',
        price = '',
        date = '',
        proposedAt = null,
        refId = '',
        quoteStatus = null,
        accepted = false,
        imageUrl = null;

  ChatItem.image({required this.fromClient, required this.time, required this.imageUrl})
      : kind = ChatItemKind.image,
        text = '',
        title = '',
        price = '',
        date = '',
        proposedAt = null,
        refId = '',
        quoteStatus = null,
        accepted = false;

  final ChatItemKind kind;
  final bool fromClient;
  final String time;
  final String text; // text message body
  final String title; // quote: optional freeform description (backend Quote.message)
  final String price; // quote: e.g. $95
  final String date; // quote: formatted proposed date/time, empty if none was set
  /// quote: the raw local [DateTime] behind [date], null if the quote proposed
  /// no date/time. Kept alongside the display string so accepting a quote can
  /// hand a real DateTime to [BookingDraft.selectedDateTime] rather than
  /// making [BookingController.submitBooking] keyword-parse [date] back out.
  final DateTime? proposedAt;
  final String refId; // quote: the backend Quote id, used to accept/decline via the API
  final String? quoteStatus; // PENDING | ACCEPTED | DECLINED | SUPERSEDED, null for non-quote items
  bool accepted; // true once quoteStatus == ACCEPTED
  final String? imageUrl; // shared photo, fetched from the backend (Cloudinary URL)

  bool get closed => quoteStatus == 'DECLINED' || quoteStatus == 'SUPERSEDED';
}

enum AddressKind { home, work, other }

/// A client's saved service address (Home, Work, …). Mutable so the address
/// book can be edited in place.
class SavedAddress {
  SavedAddress({
    required this.kind,
    required this.label,
    required this.line,
    this.isDefault = false,
  });
  AddressKind kind;
  String label;
  String line;
  bool isDefault;
}
