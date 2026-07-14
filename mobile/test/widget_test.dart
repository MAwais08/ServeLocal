import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/features/splash/splash_screen.dart';
import 'package:mobile/main.dart';

class MockTokenStorage extends Mock implements TokenStorage {}

void main() {
  testWidgets('app boots and renders the splash screen', (tester) async {
    final mockTokenStorage = MockTokenStorage();
    when(() => mockTokenStorage.readToken()).thenAnswer((_) async => null);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tokenStorageProvider.overrideWithValue(mockTokenStorage),
          healthCheckProvider.overrideWith((ref) async => false),
        ],
        child: const ServLocalApp(),
      ),
    );

    expect(find.byType(SplashScreen), findsOneWidget);
  });
}
