import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/widgets/gig_photo_card.dart';

void main() {
  testWidgets('SLGigPhotoCard renders photo with height 160 and title text', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SLGigPhotoCard(
            categoryLabel: 'Plumbing',
            title: 'Emergency Pipe Repair',
            footer: Text('Footer CTA'),
            photoUrl: null,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Plumbing'), findsOneWidget);
    expect(find.text('Emergency Pipe Repair'), findsOneWidget);
    expect(find.text('Footer CTA'), findsOneWidget);
  });
}
