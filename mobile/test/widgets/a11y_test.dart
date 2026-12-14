import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servlocal/widgets/common.dart';
import 'package:servlocal/widgets/sl_text_field.dart';

void main() {
  testWidgets('SLTextField is named for screen readers and Show/Hide is a 48 dp target', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SLTextField(hint: 'Password', obscure: true)),
    ));
    expect(find.bySemanticsLabel('Password'), findsWidgets);
    expect(find.bySemanticsLabel('Show password'), findsOneWidget);
    final size = tester.getSize(find.ancestor(of: find.text('Show'), matching: find.byType(ConstrainedBox)).first);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    // Must not stretch across the field and hide the hint text.
    expect(size.width, lessThan(100));
    handle.dispose();
  });

  testWidgets('OTP boxes are named and Back is a 48 dp target', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Column(children: const [SLBackButton(), SLOtpField()])),
    ));
    expect(find.bySemanticsLabel('Code digit 1 of 6'), findsOneWidget);
    expect(tester.getSize(find.byType(SLBackButton)), const Size(48, 48));
    handle.dispose();
  });
}
