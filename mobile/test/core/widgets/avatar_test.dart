import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/theme/app_theme.dart';
import 'package:mobile/core/widgets/avatar.dart';

Widget _host(Widget child) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: Center(child: child)));

void main() {
  testWidgets('renders initials when no image is given', (tester) async {
    await tester.pumpWidget(_host(const Avatar(initials: 'MJ')));
    expect(find.text('MJ'), findsOneWidget);
  });

  testWidgets('size controls the diameter', (tester) async {
    await tester.pumpWidget(_host(
      const Avatar(initials: 'MJ', size: AvatarSize.lg),
    ));

    final box = tester.getSize(find.byType(Avatar));
    expect(box.width, 64);
    expect(box.height, 64);
  });
}
