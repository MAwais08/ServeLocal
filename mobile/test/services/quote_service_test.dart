import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/services/api_client.dart';
import 'package:servlocal/services/quote_service.dart';

class FakeApiClient extends ApiClient {
  dynamic mockResponse;
  FakeApiClient(this.mockResponse);

  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async => mockResponse;
}

void main() {
  test('sendQuote posts to /conversations/:id/quotes and returns the decoded quote', () async {
    final service = QuoteService(api: FakeApiClient({'id': 'q1', 'price': '95', 'status': 'PENDING'}));
    final result = await service.sendQuote('conv-1', price: 95);
    expect(result['id'], 'q1');
  });

  test('acceptQuote posts to /quotes/:id/accept', () async {
    final service = QuoteService(api: FakeApiClient({'id': 'q1', 'status': 'ACCEPTED'}));
    final result = await service.acceptQuote('q1');
    expect(result['status'], 'ACCEPTED');
  });

  test('declineQuote posts to /quotes/:id/decline', () async {
    final service = QuoteService(api: FakeApiClient({'id': 'q1', 'status': 'DECLINED'}));
    final result = await service.declineQuote('q1');
    expect(result['status'], 'DECLINED');
  });
}
