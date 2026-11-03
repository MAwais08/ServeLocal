import 'package:firebase_messaging/firebase_messaging.dart';

import 'api_client.dart';

class AppNotification {
  AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.read,
    required this.data,
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool read;
  final Map<String, dynamic> data;

  factory AppNotification.fromJson(Map<String, dynamic> json) => AppNotification(
        id: json['id'] as String,
        type: json['type'] as String? ?? '',
        title: json['title'] as String? ?? '',
        body: json['body'] as String? ?? '',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ?? DateTime.now(),
        read: json['readAt'] != null,
        data: (json['data'] as Map?)?.cast<String, dynamic>() ?? const {},
      );
}

/// The in-app feed (`/notifications`) plus FCM device registration (`/devices`).
/// Feed failures propagate as [ApiException]; push setup is best-effort and
/// lives in [registerThisDevice].
class NotificationService {
  NotificationService({ApiClient? api}) : _api = api ?? ApiClient();

  final ApiClient _api;

  Future<List<AppNotification>> list() async {
    final res = await _api.get('/notifications');
    final raw = res is Map<String, dynamic> ? res['notifications'] : null;
    if (raw is! List) return const [];
    return raw.whereType<Map<String, dynamic>>().map(AppNotification.fromJson).toList();
  }

  Future<void> markAllRead() => _api.post('/notifications/read-all', {});

  Future<void> markRead(String id) => _api.post('/notifications/$id/read', {});

  /// Asks for permission, then registers this phone's FCM token with the backend.
  Future<void> registerThisDevice() async {
    final messaging = FirebaseMessaging.instance;
    final permission = await messaging.requestPermission();
    if (permission.authorizationStatus == AuthorizationStatus.denied) return;
    final token = await messaging.getToken();
    if (token == null) return;
    await _api.post('/devices', {'token': token, 'platform': 'android'});
    messaging.onTokenRefresh.listen(
      (t) => _api.post('/devices', {'token': t, 'platform': 'android'}).catchError((_) {}),
    );
  }

  /// Called on sign-out, while the session token is still valid, so the next
  /// person on this phone doesn't receive the previous user's pushes.
  Future<void> unregisterThisDevice() async {
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _api.delete('/devices', body: {'token': token});
    } catch (_) {}
  }

  Stream<RemoteMessage> get onForegroundMessage => FirebaseMessaging.onMessage;

  /// A push tapped while the app was in the background.
  Stream<RemoteMessage> get onOpened => FirebaseMessaging.onMessageOpenedApp;

  /// The push whose tap launched the app from a closed state, if any.
  Future<RemoteMessage?> launchMessage() => FirebaseMessaging.instance.getInitialMessage();
}
