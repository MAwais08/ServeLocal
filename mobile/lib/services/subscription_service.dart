import 'api_client.dart';

/// Worker subscription reads and mutations. Card details are only ever entered
/// on Stripe's own hosted pages (checkout / billing portal); the app just opens
/// the URLs the backend hands back. Shape follows [WorkerService].
class SubscriptionService {
  final ApiClient _api;

  SubscriptionService({ApiClient? api}) : _api = api ?? ApiClient();

  /// `GET /api/subscriptions/me` → `{ subscriptionStatus, currentPeriodEnd }`.
  Future<Map<String, dynamic>> getMySubscription() async {
    final res = await _api.get('/subscriptions/me');
    if (res is Map<String, dynamic>) return res;
    throw ApiException(statusCode: 500, message: 'Failed to load subscription');
  }

  /// `GET /api/subscriptions/invoices` → the `invoices` array (raw JSON maps).
  Future<List<Map<String, dynamic>>> listInvoices({int page = 1, int limit = 20}) async {
    final res = await _api.get('/subscriptions/invoices?page=$page&limit=$limit');
    if (res is Map<String, dynamic> && res['invoices'] is List) {
      return (res['invoices'] as List).whereType<Map<String, dynamic>>().toList();
    }
    return const [];
  }

  /// `POST /api/subscriptions/checkout` → Stripe Checkout URL for the $5/month plan.
  Future<String> startCheckout() async {
    final res = await _api.post('/subscriptions/checkout', {});
    if (res is Map<String, dynamic> && res['checkoutUrl'] is String) return res['checkoutUrl'] as String;
    throw ApiException(statusCode: 500, message: 'Could not start checkout');
  }

  /// `POST /api/subscriptions/portal` → Stripe Billing Portal URL (change card, cancel).
  Future<String> openPortal() async {
    final res = await _api.post('/subscriptions/portal', {});
    if (res is Map<String, dynamic> && res['portalUrl'] is String) return res['portalUrl'] as String;
    throw ApiException(statusCode: 500, message: 'Could not open billing');
  }

  /// `POST /api/subscriptions/cancel`. Succeeds silently, or throws
  /// [ApiException] with status 409 / message `'No active subscription to cancel'`.
  Future<void> cancel() async {
    await _api.post('/subscriptions/cancel', {});
  }

  /// `POST /api/subscriptions/mock-trial` → `{ subscriptionStatus, currentPeriodEnd }`.
  /// A development shortcut that sets `TRIALING` + 30 days with no payment.
  /// The backend does not mount this route in production.
  Future<Map<String, dynamic>> startMockTrial() async {
    final res = await _api.post('/subscriptions/mock-trial', {});
    if (res is Map<String, dynamic>) return res;
    throw ApiException(statusCode: 500, message: 'Failed to start trial');
  }
}
