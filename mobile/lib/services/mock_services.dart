import '../data/mock_data.dart';
import '../models/models.dart';
import 'api_client.dart';

const _latency = Duration(milliseconds: 350);
final _defaultApiClient = ApiClient();

String _titleCase(String s) => s
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .map((w) => w[0].toUpperCase() + w.substring(1))
    .join(' ');

class AuthService {
  final ApiClient _api;
  AuthService({ApiClient? api}) : _api = api ?? _defaultApiClient;

  Future<AppUser> signIn({
    required String email,
    required String password,
    required UserRole role,
  }) async {
    try {
      final res = await _api.post('/auth/login', {
        'email': email,
        'password': password,
      });
      if (res is Map<String, dynamic> && res.containsKey('token')) {
        _api.setToken(res['token'] as String);
        if (res.containsKey('user') && res['user'] is Map<String, dynamic>) {
          return AppUser.fromJson(res['user'] as Map<String, dynamic>);
        }
      }
    } catch (_) {}

    await Future<void>.delayed(_latency);
    final derived = email.contains('@') ? email.split('@').first : email;
    final name = _titleCase(derived.replaceAll(RegExp(r'[._-]+'), ' '));
    return AppUser(name: name.isEmpty ? 'ServLocal User' : name, email: email, role: role);
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _api.post('/auth/password-reset/request', {'email': email});
    } catch (_) {}
    await Future<void>.delayed(_latency);
  }

  Future<bool> verifyOtp(String code) async {
    try {
      final res = await _api.post('/auth/verify-phone', {'code': code});
      if (res is Map<String, dynamic> && res['success'] == true) return true;
    } catch (_) {}
    await Future<void>.delayed(_latency);
    return code.length == 6;
  }

  Future<AppUser> register(SignupDraft draft, UserRole role) async {
    try {
      final res = await _api.post('/auth/signup', {
        'name': draft.name,
        'email': draft.email,
        'password': draft.password,
        'phone': draft.phone.isEmpty ? '+15551234567' : draft.phone,
        'role': role == UserRole.pro ? 'WORKER' : 'CLIENT',
      });
      if (res is Map<String, dynamic> && res.containsKey('token')) {
        _api.setToken(res['token'] as String);
        if (res.containsKey('user') && res['user'] is Map<String, dynamic>) {
          return AppUser.fromJson(res['user'] as Map<String, dynamic>);
        }
      }
    } catch (_) {}
    await Future<void>.delayed(_latency);
    return draft.toUser(role);
  }

  Future<AppUser> socialSignIn({required String provider, required UserRole role}) async {
    await Future<void>.delayed(_latency * 2);
    final name = provider == 'apple' ? 'Alex Rivera' : 'Sam Carter';
    final email = '${name.toLowerCase().replaceAll(' ', '.')}@$provider.example.com';
    return AppUser(name: name, email: email, role: role);
  }
}

class CatalogService {
  final ApiClient _api;
  CatalogService({ApiClient? api}) : _api = api ?? _defaultApiClient;

  List<Pro> allPros() => MockData.pros;

  List<Pro> searchPros(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return MockData.pros;
    return MockData.pros
        .where((p) => p.name.toLowerCase().contains(q) || p.trade.toLowerCase().contains(q))
        .toList();
  }

  Future<List<Pro>> fetchProsFromApi({String? query}) async {
    try {
      final path = (query != null && query.isNotEmpty)
          ? '/workers/search?query=${Uri.encodeComponent(query)}'
          : '/workers/search';
      final res = await _api.get(path);
      if (res is List) {
        final list = res.map((e) => Pro.fromJson(e as Map<String, dynamic>)).toList();
        if (list.isNotEmpty) return list;
      }
    } catch (_) {}
    return searchPros(query ?? '');
  }
}

class BookingService {
  final ApiClient _api;
  BookingService({ApiClient? api}) : _api = api ?? _defaultApiClient;

  Future<Booking> submit(BookingDraft draft, String ref) async {
    try {
      final res = await _api.post('/bookings', {
        'workerId': draft.pro?.name ?? '',
        'service': draft.serviceLabel,
        'dateLabel': draft.dateLabel,
        'timeLabel': draft.timeLabel,
        'address': draft.address,
        'total': draft.total,
        'description': draft.description,
      });
      if (res is Map<String, dynamic> && res.containsKey('booking')) {
        return Booking.fromJson(res['booking'] as Map<String, dynamic>);
      }
    } catch (_) {}

    await Future<void>.delayed(_latency);
    return Booking(
      ref: ref,
      pro: draft.pro ?? MockData.marcus,
      service: draft.serviceLabel,
      dateLabel: draft.dateLabel,
      timeLabel: draft.timeLabel,
      address: draft.address,
      total: draft.total,
      description: draft.description,
    );
  }
}

class JobService {
  final ApiClient _api;
  JobService({ApiClient? api}) : _api = api ?? _defaultApiClient;

  Future<JobPost> post(JobDraft draft, String id) async {
    try {
      final res = await _api.post('/job-posts', {
        'category': draft.category,
        'title': draft.title,
        'description': draft.description,
        'location': draft.location,
        'urgency': draft.urgency,
        'budget': draft.budget,
      });
      if (res is Map<String, dynamic> && res.containsKey('jobPost')) {
        return JobPost.fromJson(res['jobPost'] as Map<String, dynamic>);
      }
    } catch (_) {}

    await Future<void>.delayed(_latency);
    return JobPost(
      id: id,
      category: draft.category,
      title: draft.title,
      description: draft.description,
      location: draft.location,
      urgency: draft.urgency,
      views: 14,
      offers: 3,
    );
  }
}

class ChatService {
  final ApiClient _api;
  ChatService({ApiClient? api}) : _api = api ?? _defaultApiClient;

  Future<List<Map<String, dynamic>>> getConversations() async {
    try {
      final res = await _api.get('/conversations');
      if (res is List) {
        return res.cast<Map<String, dynamic>>();
      }
    } catch (_) {}
    return [];
  }

  Future<List<ChatItem>> getMessages(String conversationId, {required bool isClient}) async {
    try {
      final res = await _api.get('/conversations/$conversationId/messages');
      if (res is Map<String, dynamic> && res['messages'] is List) {
        final list = res['messages'] as List;
        return list.map((item) {
          final map = item as Map<String, dynamic>;
          final content = map['content'] as String? ?? '';
          final imageUrl = map['imageUrl'] as String?;
          final createdAt = map['createdAt'] as String? ?? '';
          final timeStr = createdAt.length >= 16 ? createdAt.substring(11, 16) : 'Just now';
          if (imageUrl != null && imageUrl.isNotEmpty) {
            return ChatItem.image(fromClient: isClient, time: timeStr, imageBytes: null);
          }
          return ChatItem.text(fromClient: isClient, time: timeStr, text: content);
        }).toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> sendMessage(String conversationId, String content) async {
    try {
      await _api.post('/conversations/$conversationId/messages', {'content': content});
    } catch (_) {}
  }
}
