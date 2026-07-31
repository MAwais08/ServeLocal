import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/models/models.dart';

void main() {
  test('ServiceGig.fromJson parses backend JSON payload correctly', () {
    final json = {
      'id': 'gig-123',
      'workerId': 'worker-456',
      'title': 'Emergency Leak Repair',
      'description': 'Kitchen and bathroom leak repair',
      'price': '120.00',
      'priceType': 'FIXED',
      'active': true,
      'viewsCount': 15,
      'photoUrls': ['https://res.cloudinary.com/test/image/upload/v1/gig.jpg'],
      'category': {'id': 'cat-789', 'name': 'Plumbing'},
      'worker': {'id': 'worker-456', 'fullName': 'Marcus Johnson', 'trade': 'Plumber'}
    };

    final gig = ServiceGig.fromJson(json);

    expect(gig.id, 'gig-123');
    expect(gig.title, 'Emergency Leak Repair');
    expect(gig.category, 'Plumbing');
    expect(gig.price, '\$120.00');
    expect(gig.priceType, 'Flat Rate');
    expect(gig.workerName, 'Marcus Johnson');
    expect(gig.workerAvatar, 'MJ');
    expect(gig.photoUrls.length, 1);
    expect(gig.photoUrls.first, contains('cloudinary'));
  });
}
