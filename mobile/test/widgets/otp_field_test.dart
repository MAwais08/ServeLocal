import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/widgets/sl_text_field.dart';

void main() {
  testWidgets('six OTP boxes fit a narrow card without overflow', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: SizedBox(width: 300, child: SLOtpField())),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(SLOtpField)).width, lessThanOrEqualTo(300));
  });
}
