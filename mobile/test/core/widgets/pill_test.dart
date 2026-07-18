import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_colors.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/pill.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  testWidgets('renders its label', (tester) async {
    await tester.pumpWidget(_host(const Pill(label: 'Verified')));
    expect(find.text('Verified'), findsOneWidget);
  });

  testWidgets('success tone uses the tinted background', (tester) async {
    await tester.pumpWidget(_host(const Pill(label: 'Verified')));

    final container = tester.widget<Container>(find.byType(Container));
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.successTint);
  });

  testWidgets('successSolid tone uses solid green', (tester) async {
    await tester.pumpWidget(_host(
      const Pill(label: 'BG Checked', tone: PillTone.successSolid),
    ));

    final container = tester.widget<Container>(find.byType(Container));
    final decoration = container.decoration! as BoxDecoration;
    expect(decoration.color, AppColors.green);
  });
}
