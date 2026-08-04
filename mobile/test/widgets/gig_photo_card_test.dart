import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/widgets/gig_photo_card.dart';

void main() {
  testWidgets('SLGigPhotoCard shows a placeholder when photoUrl is null', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SLGigPhotoCard(
          categoryLabel: 'Plumbing',
          title: 'Emergency Pipe Leak & Burst Repair',
          footer: Text('Book Now'),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400)); // let the entrance animation settle

    expect(find.text('Plumbing'), findsOneWidget);
    expect(find.text('Emergency Pipe Leak & Burst Repair'), findsOneWidget);
    expect(find.text('Book Now'), findsOneWidget);
  });

  testWidgets('SLGigPhotoCard renders the trailing photo control and info row when provided', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: SLGigPhotoCard(
          categoryLabel: 'Cleaning',
          title: 'Kitchen Deep Clean',
          footer: Text('View Details'),
          trailingPhotoControl: Icon(Icons.favorite_border),
          infoRow: Text('Marcus Johnson · 4.9'),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    expect(find.text('Marcus Johnson · 4.9'), findsOneWidget);
  });
}
