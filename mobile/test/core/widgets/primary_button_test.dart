import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/primary_button.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('renders its label and fires onPressed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(PrimaryButton(label: 'Sign In', onPressed: () => taps++)),
    );

    expect(find.text('Sign In'), findsOneWidget);
    await tester.tap(find.byType(PrimaryButton));
    expect(taps, 1);
  });

  testWidgets('a null onPressed disables the button', (tester) async {
    await tester.pumpWidget(
      _host(const PrimaryButton(label: 'Sign In', onPressed: null)),
    );

    final button = tester.widget<ElevatedButton>(find.byType(ElevatedButton));
    expect(button.onPressed, isNull);
  });

  testWidgets('isLoading shows a spinner, hides the label, blocks taps', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(
        PrimaryButton(
          label: 'Sign In',
          isLoading: true,
          onPressed: () => taps++,
        ),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Sign In'), findsNothing);

    await tester.tap(find.byType(PrimaryButton));
    expect(taps, 0);
  });

  testWidgets('SecondaryButton renders and fires onPressed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(SecondaryButton(label: 'Cancel', onPressed: () => taps++)),
    );

    expect(find.text('Cancel'), findsOneWidget);
    await tester.tap(find.byType(SecondaryButton));
    expect(taps, 1);
  });
}
