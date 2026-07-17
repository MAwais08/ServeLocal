import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/app_text_field.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  testWidgets('renders label and hint, and reports changes', (tester) async {
    String? seen;
    await tester.pumpWidget(_host(
      AppTextField(
        label: 'Email',
        hint: 'you@example.com',
        onChanged: (v) => seen = v,
      ),
    ));

    expect(find.text('Email'), findsOneWidget);
    expect(find.text('you@example.com'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'a@b.com');
    expect(seen, 'a@b.com');
  });

  testWidgets('obscureText hides input', (tester) async {
    await tester.pumpWidget(_host(
      const AppTextField(label: 'Password', obscureText: true),
    ));

    expect(
      tester.widget<TextField>(find.byType(TextField)).obscureText,
      isTrue,
    );
  });

  testWidgets('errorText surfaces the error', (tester) async {
    await tester.pumpWidget(_host(
      const AppTextField(label: 'Email', errorText: 'Invalid email'),
    ));

    expect(find.text('Invalid email'), findsOneWidget);
  });

  testWidgets('search variant renders without a label', (tester) async {
    await tester.pumpWidget(_host(
      const AppTextField(
        hint: 'Search categories...',
        icon: Icons.search_rounded,
        variant: AppTextFieldVariant.search,
      ),
    ));

    expect(find.text('Search categories...'), findsOneWidget);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
  });
}
