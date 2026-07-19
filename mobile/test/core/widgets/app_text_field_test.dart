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

    await tester.enterText(find.byType(TextFormField), 'a@b.com');
    expect(seen, 'a@b.com');
  });

  testWidgets('obscureText hides input', (tester) async {
    await tester.pumpWidget(_host(
      const AppTextField(label: 'Password', obscureText: true),
    ));

    // EditableText is the inner widget that exposes obscureText
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).obscureText,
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

  testWidgets('validator fires on form submit and shows error', (tester) async {
    final formKey = GlobalKey<FormState>();
    await tester.pumpWidget(_host(
      Form(
        key: formKey,
        child: Column(
          children: [
            AppTextField(
              label: 'Email',
              hint: 'you@example.com',
              validator: (v) =>
                  (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
            ),
            ElevatedButton(
              onPressed: () => formKey.currentState!.validate(),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    ));

    await tester.tap(find.text('Submit'));
    await tester.pump();

    expect(find.text('Enter a valid email'), findsOneWidget);
  });

  testWidgets('validator passes when input is valid', (tester) async {
    final formKey = GlobalKey<FormState>();
    await tester.pumpWidget(_host(
      Form(
        key: formKey,
        child: Column(
          children: [
            AppTextField(
              label: 'Email',
              hint: 'you@example.com',
              validator: (v) =>
                  (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
            ),
            ElevatedButton(
              onPressed: () => formKey.currentState!.validate(),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    ));

    await tester.enterText(find.byType(TextFormField), 'user@example.com');
    await tester.tap(find.text('Submit'));
    await tester.pump();

    expect(find.text('Enter a valid email'), findsNothing);
  });

  testWidgets('maxLines parameter is wired to the underlying TextFormField',
      (tester) async {
    await tester.pumpWidget(_host(
      const AppTextField(
        label: 'Description',
        hint: 'Enter description...',
        maxLines: 4,
      ),
    ));

    // AppTextField stores maxLines; check the EditableText which reflects it
    final editableText = tester.widget<EditableText>(find.byType(EditableText));
    expect(editableText.maxLines, 4);
  });

  testWidgets('Key on AppTextField reaches the underlying TextFormField for enterText',
      (tester) async {
    String? seen;
    await tester.pumpWidget(_host(
      AppTextField(
        key: const Key('my_field'),
        label: 'Email',
        onChanged: (v) => seen = v,
      ),
    ));

    await tester.enterText(find.byKey(const Key('my_field')), 'hello@test.com');
    expect(seen, 'hello@test.com');
  });
}
