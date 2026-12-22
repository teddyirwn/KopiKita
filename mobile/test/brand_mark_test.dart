import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:mobile/core/config/app_config.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/core/theme/kopikita_theme.dart';
import 'package:mobile/core/widgets/kopikita_brand_mark.dart';
import 'package:mobile/features/auth/controllers/auth_controller.dart';
import 'package:mobile/features/auth/screens/login_screen.dart';

void main() {
  setUpAll(() {
    KopiKitaTypography.useRuntimeGoogleFonts = false;
  });

  AuthController createTestAuthController() {
    final config = AppConfig(useMockApi: true);
    final apiClient = ApiClient(config: config);
    final tokenStorage = TokenStorage(useMemoryOnly: true);
    return AuthController(
      config: config,
      apiClient: apiClient,
      tokenStorage: tokenStorage,
    );
  }

  group('KopiKitaBrandMark', () {
    testWidgets('renders logo AssetImage cleanly in Light Mode', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaLightTheme(),
          home: const Scaffold(
            body: Center(
              child: KopiKitaBrandMark(size: 52),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(KopiKitaBrandMark), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(KopiKitaBrandMark),
          matching: find.byType(ExcludeSemantics),
        ),
        findsOneWidget,
      );
      final image = tester.widget<Image>(
        find.descendant(
          of: find.byType(KopiKitaBrandMark),
          matching: find.byType(Image),
        ),
      );
      expect(
        image.image,
        const AssetImage(KopiKitaBrandMark.logoAssetPath),
      );
      expect(
        find.descendant(
          of: find.byType(KopiKitaBrandMark),
          matching: find.byType(Icon),
        ),
        findsNothing,
      );
    });

    testWidgets('renders logo AssetImage cleanly in Dark Mode', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaDarkTheme(),
          home: const Scaffold(
            body: Center(
              child: KopiKitaBrandMark(size: 64),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(KopiKitaBrandMark), findsOneWidget);
      final image = tester.widget<Image>(
        find.descendant(
          of: find.byType(KopiKitaBrandMark),
          matching: find.byType(Image),
        ),
      );
      expect(
        image.image,
        const AssetImage(KopiKitaBrandMark.logoAssetPath),
      );
      expect(
        find.descendant(
          of: find.byType(KopiKitaBrandMark),
          matching: find.byType(Icon),
        ),
        findsNothing,
      );
    });

    testWidgets('LoginScreen renders Key(login_brand_mark) in Light and Dark Mode', (
      WidgetTester tester,
    ) async {
      final authController = createTestAuthController();
      addTearDown(authController.dispose);
      await authController.restoreSession();

      await tester.pumpWidget(
        MaterialApp(
          themeMode: ThemeMode.light,
          theme: buildKopiKitaLightTheme(),
          darkTheme: buildKopiKitaDarkTheme(),
          home: LoginScreen(authController: authController),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('login_brand_mark')), findsOneWidget);
      expect(find.byType(KopiKitaBrandMark), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          themeMode: ThemeMode.dark,
          theme: buildKopiKitaLightTheme(),
          darkTheme: buildKopiKitaDarkTheme(),
          home: LoginScreen(authController: authController),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('login_brand_mark')), findsOneWidget);
      expect(find.byType(KopiKitaBrandMark), findsOneWidget);
    });
  });
}
