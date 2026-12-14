import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../data/mock_data.dart';
import '../theme.dart';

String formatBookingTimeInZone(String baseTime, String? timeZone) {
  if (timeZone == null || timeZone.isEmpty) return baseTime;
  final tzLower = timeZone.toLowerCase();
  String? abbr;
  if (tzLower.contains('new_york') || tzLower.contains('eastern')) {
    abbr = 'ET';
  } else if (tzLower.contains('chicago') || tzLower.contains('central')) {
    abbr = 'CT';
  } else if (tzLower.contains('denver') || tzLower.contains('mountain')) {
    abbr = 'MT';
  } else if (tzLower.contains('los_angeles') || tzLower.contains('pacific')) {
    abbr = 'PT';
  } else if (tzLower.contains('anchorage') || tzLower.contains('alaska')) {
    abbr = 'AKT';
  } else if (tzLower.contains('honolulu') || tzLower.contains('hawaii')) {
    abbr = 'HT';
  }
  return abbr != null ? '$baseTime $abbr' : baseTime;
}

enum UserRole { client, pro }

/// A service category (browse tiles). `icon` is resolved from the API's icon
/// string by `categoryIcon(...)` before this is built.
class ServiceCategory {
  const ServiceCategory(this.label, this.icon, {this.pros = 0, this.id});
  final String label;
  final IconData icon;
  final int pros;
  final String? id;
}

/// A worker as shown to clients (search results, favourites, profile header).
/// Built from `GET /api/workers/search` / `/workers/profile/:id`.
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
    this.verificationStatus,
    this.jobsDone = 0,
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
    // No fabricated rating: a worker with zero reviews reports 0.0, and every
    // screen must render a neutral "New" state at 0 rather than a made-up star
    // count. A plausible "4.8 ★" here is a lie told to a client choosing who
    // enters their home.
    final ratingStr = ratingVal is num ? ratingVal.toStringAsFixed(1) : (ratingVal?.toString() ?? '0.0');
    final reviewCount = (json['reviewCount'] as num?)?.toInt() ?? 0;
    final hourlyRate = json['hourlyRate'] ?? json['visitFee'] ?? 75;

    return Pro(
      id: json['id'] as String? ?? '',
      name: name,
      initials: initials,
      gradient: SL.avatarTeal,
      trade: trade,
      rating: ratingStr,
      reviews: reviewCount == 1 ? '1 review' : '$reviewCount reviews',
      distance: json['serviceArea'] as String? ?? '',
      response: '< 15 min',
      price: '\$$hourlyRate',
      priceLabel: 'visit fee',
      bio: json['bio'] as String? ?? '',
      phone: json['phone'] as String? ?? user['phone'] as String?,
      verificationStatus: json['verificationStatus'] as String?,
      jobsDone: (json['jobsDone'] as num?)?.toInt() ?? 0,
    );
  }

  final int jobsDone;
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

  /// Shown on cards; a zero rate reads as no fee rather than a misleading "$0".
  String get priceText =>
      price == r'$0' || price.isEmpty ? 'No visit fee' : '$price $priceLabel';
  final String bio;
  final String? phone;

  /// Raw Prisma verification status (`UNSUBMITTED`/`PENDING`/`APPROVED`/
  /// `REJECTED`). Null when the source didn't report it. The badge shows only
  /// for `APPROVED`.
  final String? verificationStatus;
}

/// A worker's offer on a client's job post (`POST /job-posts/:id/offers`).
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
    final trade = worker?['trade'] as String? ?? 'Service Pro';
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
      // The job-offer payload carries no worker rating — show the trade alone
      // rather than a hardcoded "5.0 ★" the backend never sent.
      meta: trade,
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
    this.trade = '',
    this.bio = '',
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
      trade: json['trade'] as String? ?? workerProf?['trade'] as String? ?? '',
      bio: json['bio'] as String? ?? workerProf?['bio'] as String? ?? '',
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
        if (trade.isNotEmpty) 'trade': trade,
        if (bio.isNotEmpty) 'bio': bio,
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
  final String trade;
  final String bio;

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
  if (b.clientRating != null && b.clientRating! > 0) {
    return '${b.clientRating!.toStringAsFixed(1)} rating';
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
  String? gigId;
  String? timeZone;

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
    this.createdAt,
    this.updatedAt,
    this.clientRating,
    this.clientReviewCount,
    this.quoteId,
    this.gigId,
    this.issueType,
    this.accessNotes,
    this.timeZone,
    this.zoneOffsetMinutes,
    this.cancelledBy,
    this.photoUrl,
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

    DateTime? parsedCreatedAt;
    if (json['createdAt'] is String) {
      try {
        parsedCreatedAt = DateTime.parse(json['createdAt'] as String).toLocal();
      } catch (_) {}
    }

    DateTime? parsedUpdatedAt;
    if (json['updatedAt'] is String) {
      try {
        parsedUpdatedAt = DateTime.parse(json['updatedAt'] as String).toLocal();
      } catch (_) {}
    }

    final scheduledDate = parsedScheduledAt ?? DateTime.now();

    // Show the booking on the worker's clock (the server sends that zone's UTC offset),
    // not the phone's: a 2 PM Central job reads 2 PM everywhere. No offset = phone time.
    final zoneOffset = (json['zoneOffsetMinutes'] as num?)?.toInt();
    final shown = (zoneOffset != null && parsedScheduledAt != null)
        ? parsedScheduledAt.toUtc().add(Duration(minutes: zoneOffset))
        : scheduledDate;
    final zoneName = zoneOffset == null
        ? null
        : (json['timeZone'] as String? ?? (json['worker'] as Map?)?['timeZone'] as String? ?? 'America/Chicago');

    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final dateStr =
        '${weekdays[shown.weekday - 1]}, ${months[shown.month - 1]} ${shown.day}, ${shown.year}';
    final hour = shown.hour > 12 ? shown.hour - 12 : (shown.hour == 0 ? 12 : shown.hour);
    final period = shown.hour >= 12 ? 'PM' : 'AM';
    final minuteStr = shown.minute.toString().padLeft(2, '0');
    final rawTimeStr = '$hour:$minuteStr $period';
    final timeStr = formatBookingTimeInZone(rawTimeStr, zoneName);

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
        // Same clock as the booking time above: the worker's zone, not the phone's.
        final parsedProposal = DateTime.parse(json['proposedAt'] as String);
        final pdt = zoneOffset != null
            ? parsedProposal.toUtc().add(Duration(minutes: zoneOffset))
            : parsedProposal.toLocal();
        pDate = '${pdt.month}/${pdt.day}/${pdt.year}';
        final pHour = pdt.hour > 12 ? pdt.hour - 12 : (pdt.hour == 0 ? 12 : pdt.hour);
        final pPeriod = pdt.hour >= 12 ? 'PM' : 'AM';
        final pMin = pdt.minute.toString().padLeft(2, '0');
        pTime = formatBookingTimeInZone('$pHour:$pMin $pPeriod', zoneName);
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
        distance: '',
        response: '',
        price: '\$${workerObj?['visitFee'] ?? '50'}',
        bio: '',
        phone: workerObj?['phone'] as String?,
      ),
      // issueType is the booking's title; description is the longer body shown below it.
      service: (json['issueType'] as String?)?.trim().isNotEmpty == true
          ? json['issueType'] as String
          : (json['description'] as String? ?? 'Local Service'),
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
      createdAt: parsedCreatedAt,
      updatedAt: parsedUpdatedAt,
      clientRating: () {
        final raw = json['clientRating'] ?? clientObj?['avgRating'] ?? clientObj?['rating'];
        if (raw != null) {
          final p = double.tryParse(raw.toString());
          if (p != null) return p;
        }
        final cReviewsReceived = clientObj?['reviewsReceived'] as List<dynamic>?;
        if (cReviewsReceived != null && cReviewsReceived.isNotEmpty) {
          double sum = 0;
          int count = 0;
          for (final cr in cReviewsReceived) {
            if (cr is Map<String, dynamic> && cr['rating'] is num) {
              sum += (cr['rating'] as num).toDouble();
              count++;
            }
          }
          if (count > 0) return double.parse((sum / count).toStringAsFixed(1));
        }
        return null;
      }(),
      clientReviewCount: json['clientReviewCount'] as int? ??
          clientObj?['reviewCount'] as int? ??
          ((clientObj?['reviewsReceived'] as List<dynamic>?)?.length),
      quoteId: json['quoteId'] as String?,
      gigId: json['gigId'] as String?,
      issueType: json['issueType'] as String?,
      accessNotes: json['accessNotes'] as String?,
      timeZone: json['timeZone'] as String?,
      zoneOffsetMinutes: zoneOffset,
      cancelledBy: json['cancelledBy'] as String?,
      photoUrl: json['photoUrl'] as String?,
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
  final DateTime? createdAt;
  DateTime? updatedAt;
  double? clientRating;
  int? clientReviewCount;
  final String? quoteId;
  final String? gigId;
  final String? issueType;
  final String? accessNotes;
  final String? timeZone;
  /// UTC offset of the worker's zone when the server sent it; the booking's
  /// times are read and proposed on that clock, not the phone's.
  final int? zoneOffsetMinutes;
  final String? cancelledBy;
  final String? photoUrl;
  final List<Review> parsedReviews = [];

  bool get hasProposal => proposedDate.isNotEmpty || proposedTime.isNotEmpty;
}

/// Mutable draft for Post-a-Job → Offers.
class JobDraft {
  String category = 'Plumbing';
  String title = '';
  String description = '';
  String location = '';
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
        '';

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
          final m = diff.inMinutes <= 1 ? 1 : diff.inMinutes;
          timeAgo = '$m ${m == 1 ? 'min' : 'mins'} ago';
        } else if (diff.inHours < 24) {
          timeAgo = '${diff.inHours} ${diff.inHours == 1 ? 'hour' : 'hours'} ago';
        } else {
          timeAgo = '${diff.inDays} ${diff.inDays == 1 ? 'day' : 'days'} ago';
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
      views: json['views'] as int? ?? 0,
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
    this.workerBio = '',
    this.viewsCount = 0,
    this.bookingsCount = 0,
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
          : const <String>[],
      isActive: json['active'] as bool? ?? true,
      workerName: workerObj?['fullName'] as String? ?? 'Service Worker',
      workerAvatar: _initials(workerObj?['fullName'] as String? ?? 'SW'),
      // Read whatever the API reports; the gig list endpoint doesn't include
      // a worker rating today, so this stays 0 until it does — screens must
      // render a neutral state at 0, never a fabricated number.
      workerRating: (json['workerRating'] as num?)?.toDouble() ??
          (workerObj?['avgRating'] as num?)?.toDouble() ??
          0.0,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ??
          (workerObj?['reviewCount'] as num?)?.toInt() ??
          0,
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

enum ChatItemKind { text, quote, image, offer }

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
    bool? hasBooking,
    this.bookingStatus,
    this.imageUrl,
    this.jobTitle,
    this.jobDescription,
  }) : _hasBooking = hasBooking ?? false;

  ChatItem.text({required this.fromClient, required this.time, required this.text})
      : kind = ChatItemKind.text,
        title = '',
        price = '',
        date = '',
        proposedAt = null,
        refId = '',
        quoteStatus = null,
        accepted = false,
        _hasBooking = false,
        bookingStatus = null,
        imageUrl = null,
        jobTitle = null,
        jobDescription = null;

  ChatItem.image({required this.fromClient, required this.time, required this.imageUrl})
      : kind = ChatItemKind.image,
        text = '',
        title = '',
        price = '',
        date = '',
        proposedAt = null,
        refId = '',
        quoteStatus = null,
        accepted = false,
        _hasBooking = false,
        bookingStatus = null,
        jobTitle = null,
        jobDescription = null;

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
  /// When the server created the message; drives the day separators in a chat.
  DateTime? sentAt;
  bool? _hasBooking;
  bool get hasBooking => _hasBooking ?? false;
  set hasBooking(bool? value) => _hasBooking = value ?? false;
  final String? bookingStatus; // PENDING | ACCEPTED | etc.
  final String? imageUrl; // shared photo, fetched from the backend (Cloudinary URL)
  /// quote from a posted job: that job's own title/description, used to prefill the booking
  /// (the quote message is the pro's pitch, not what the client asked for).
  final String? jobTitle;
  final String? jobDescription;

  bool get closed => quoteStatus == 'DECLINED' || quoteStatus == 'SUPERSEDED';
}

/// One weekday's working-hours row. [weekday] is 1 (Monday) .. 7 (Sunday),
/// matching Dart's `DateTime.weekday`. [startTime]/[endTime] are "HH:mm" 24h
/// strings, null when [isOpen] is false.
class WorkingHoursDay {
  WorkingHoursDay({
    required this.weekday,
    required this.isOpen,
    this.startTime,
    this.endTime,
  });

  factory WorkingHoursDay.fromJson(Map<String, dynamic> json) => WorkingHoursDay(
        weekday: json['weekday'] as int,
        isOpen: json['isOpen'] as bool? ?? false,
        startTime: json['startTime'] as String?,
        endTime: json['endTime'] as String?,
      );

  final int weekday;
  bool isOpen;
  String? startTime;
  String? endTime;

  Map<String, dynamic> toJson() =>
      {'weekday': weekday, 'isOpen': isOpen, 'startTime': startTime, 'endTime': endTime};
}

/// One completed, cash-paid job counted toward a worker's earnings.
class EarningsTransaction {
  const EarningsTransaction({required this.title, required this.amount, required this.when});

  factory EarningsTransaction.fromJson(Map<String, dynamic> json) => EarningsTransaction(
        title: json['title'] as String? ?? 'Completed job',
        amount: (json['amount'] as num?)?.toDouble() ?? 0.0,
        when: DateTime.tryParse(json['when'] as String? ?? '')?.toLocal() ?? DateTime.now(),
      );

  final String title;
  final double amount;
  final DateTime when;
}

/// One tab's worth of the earnings screen (This Week / This Month / All Time):
/// totals, a normalized (0..1) bar chart with matching labels, and the
/// period's transaction list, newest first.
class EarningsPeriod {
  const EarningsPeriod({
    required this.totalEarned,
    required this.jobsDone,
    required this.avgPerJob,
    required this.bars,
    required this.labels,
    required this.transactions,
  });

  factory EarningsPeriod.fromJson(Map<String, dynamic> json) => EarningsPeriod(
        totalEarned: (json['totalEarned'] as num?)?.toDouble() ?? 0.0,
        jobsDone: json['jobsDone'] as int? ?? 0,
        avgPerJob: (json['avgPerJob'] as num?)?.toDouble() ?? 0.0,
        bars: (json['bars'] as List?)?.map((b) => (b as num).toDouble()).toList() ?? const [],
        labels: (json['labels'] as List?)?.whereType<String>().toList() ?? const [],
        transactions: (json['transactions'] as List?)
                ?.whereType<Map<String, dynamic>>()
                .map(EarningsTransaction.fromJson)
                .toList() ??
            const [],
      );

  static const empty = EarningsPeriod(
    totalEarned: 0,
    jobsDone: 0,
    avgPerJob: 0,
    bars: [],
    labels: [],
    transactions: [],
  );

  final double totalEarned;
  final int jobsDone;
  final double avgPerJob;
  final List<double> bars;
  final List<String> labels;
  final List<EarningsTransaction> transactions;
}

/// The full `GET /api/workers/me/earnings` response: one [EarningsPeriod]
/// per tab on the worker earnings screen.
class EarningsSummary {
  const EarningsSummary({required this.week, required this.month, required this.allTime});

  factory EarningsSummary.fromJson(Map<String, dynamic> json) => EarningsSummary(
        week: EarningsPeriod.fromJson(json['week'] as Map<String, dynamic>? ?? const {}),
        month: EarningsPeriod.fromJson(json['month'] as Map<String, dynamic>? ?? const {}),
        allTime: EarningsPeriod.fromJson(json['allTime'] as Map<String, dynamic>? ?? const {}),
      );

  static const empty =
      EarningsSummary(week: EarningsPeriod.empty, month: EarningsPeriod.empty, allTime: EarningsPeriod.empty);

  final EarningsPeriod week;
  final EarningsPeriod month;
  final EarningsPeriod allTime;
}

enum AddressKind { home, work, other }

AddressKind addressKindFromApi(String? raw) => switch (raw) {
      'WORK' => AddressKind.work,
      'OTHER' => AddressKind.other,
      _ => AddressKind.home,
    };

String addressKindToApi(AddressKind kind) => switch (kind) {
      AddressKind.home => 'HOME',
      AddressKind.work => 'WORK',
      AddressKind.other => 'OTHER',
    };

/// A client's saved service address (Home, Work, …). Mutable so the address
/// book can be edited in place. [id] is empty for a not-yet-persisted
/// address; real rows always carry the server's id.
class SavedAddress {
  SavedAddress({
    this.id = '',
    required this.kind,
    required this.label,
    required this.line,
    this.isDefault = false,
  });

  factory SavedAddress.fromJson(Map<String, dynamic> json) => SavedAddress(
        id: json['id'] as String? ?? '',
        kind: addressKindFromApi(json['kind'] as String?),
        label: json['label'] as String? ?? '',
        line: json['line'] as String? ?? '',
        isDefault: json['isDefault'] as bool? ?? false,
      );

  final String id;
  AddressKind kind;
  String label;
  String line;
  bool isDefault;
}
