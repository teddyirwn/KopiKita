import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:mobile/core/config/app_config.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/core/theme/kopikita_theme.dart';
import 'package:mobile/features/auth/controllers/auth_controller.dart';
import 'package:mobile/main.dart';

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

  group('Indonesian phone validation', () {
    test('accepts valid 08, +628, and 628 phone formats', () {
      expect(AuthController.validateIndonesianPhone('081234567890'), isNull);
      expect(AuthController.validateIndonesianPhone('081234567'), isNull);
      expect(AuthController.validateIndonesianPhone('+6281234567890'), isNull);
      expect(AuthController.validateIndonesianPhone('6281234567890'), isNull);
      expect(AuthController.validateIndonesianPhone('0812-3456-7890'), isNull);
    });

    test('rejects empty, landline, short, or non-numeric inputs', () {
      expect(AuthController.validateIndonesianPhone(''), isNotNull);
      expect(AuthController.validateIndonesianPhone('   '), isNotNull);
      expect(AuthController.validateIndonesianPhone('0215551234'), isNotNull);
      expect(AuthController.validateIndonesianPhone('08123'), isNotNull);
      expect(AuthController.validateIndonesianPhone('abcde12345'), isNotNull);
    });
  });

  group('DESIGN.md theme contrast compliance', () {
    test('light and dark themes enforce Espresso Ink on Mango Tango', () {
      final lightTheme = buildKopiKitaLightTheme();
      final darkTheme = buildKopiKitaDarkTheme();

      expect(lightTheme.colorScheme.primary, KopiKitaColors.mangoTango);
      expect(lightTheme.colorScheme.onPrimary, KopiKitaColors.espressoInk);
      expect(
        lightTheme.scaffoldBackgroundColor,
        KopiKitaColors.linen,
      );
      expect(lightTheme.extension<KopiKitaStatusColors>(), isNotNull);

      expect(darkTheme.colorScheme.primary, KopiKitaColors.mangoTango);
      expect(darkTheme.colorScheme.onPrimary, KopiKitaColors.espressoInk);
      expect(
        darkTheme.scaffoldBackgroundColor,
        KopiKitaColors.darkCanvas,
      );
      expect(darkTheme.extension<KopiKitaStatusColors>(), isNotNull);
    });
  });

  group('API-02 configuration and HTTP client contract', () {
    test('AppConfig defaults to API-02 Mock Server at localhost:4010', () {
      final config = AppConfig();
      expect(config.apiBaseUrl, 'http://localhost:4010/api/v1');
      expect(config.useMockApi, isFalse);
    });

    test('ApiClient sends HTTP login request and parses API-02 envelope', () async {
      late Uri capturedUri;
      late Map<String, String> capturedHeaders;

      final mockHttp = MockClient((request) async {
        capturedUri = request.url;
        capturedHeaders = request.headers;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'success': true,
            'message': 'Login berhasil',
            'meta': <String, dynamic>{'server_time': '2026-11-23T14:40:00+07:00'},
            'data': <String, dynamic>{
              'token': 'mock_sanctum_token_customer',
              'user': <String, dynamic>{
                'id': 1,
                'name': 'Budi Santoso',
                'email': 'customer1@kopikita.test',
                'phone_number': '081234567890',
                'role': 'customer',
                'outlet_id': null,
              },
            },
          }),
          200,
        );
      });

      final client = ApiClient(
        config: AppConfig(mockScenario: 'OUTLET_CLOSED'),
        httpClient: mockHttp,
      );

      final response = await client.login(
        email: 'customer1@kopikita.test',
        password: 'password',
      );

      expect(capturedUri.toString(), 'http://localhost:4010/api/v1/auth/login');
      expect(capturedHeaders['Accept'], 'application/json');
      expect(capturedHeaders['X-Mock-Scenario'], 'OUTLET_CLOSED');
      expect(response.data.token, 'mock_sanctum_token_customer');
      expect(response.data.user.name, 'Budi Santoso');
      expect(response.rawServerTime, '2026-11-23T14:40:00+07:00');
    });
  });

  group('MOB-01 Auth flow widget tests', () {
    testWidgets('login with demo customer and logout returns to login screen', (
      WidgetTester tester,
    ) async {
      final authController = createTestAuthController();
      await authController.restoreSession();

      await tester.pumpWidget(KopiKitaApp(authController: authController));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akun Pelanggan'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('login_demo_fill_button')),
      );
      await tester.tap(find.byKey(const Key('login_demo_fill_button')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('login_submit_button')),
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Halo, Budi Santoso'), findsOneWidget);
      expect(find.text('Pilih Outlet KopiKita'), findsOneWidget);
      expect(find.text('KopiKita Sudirman Plaza'), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_tab_settings')));
      await tester.pumpAndSettle();
      expect(find.text('Budi Santoso'), findsOneWidget);
      expect(find.text('081234567890'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('logout_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('logout_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('logout_confirm_button')));
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akun Pelanggan'), findsOneWidget);
      authController.dispose();
    });

    testWidgets('rejects staff account login on customer mobile app', (
      WidgetTester tester,
    ) async {
      final authController = createTestAuthController();
      await authController.restoreSession();

      await tester.pumpWidget(KopiKitaApp(authController: authController));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'barista.sudirman@kopikita.test',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'password',
      );
      await tester.ensureVisible(
        find.byKey(const Key('login_submit_button')),
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Dashboard Web KopiKita'), findsOneWidget);
      expect(find.text('Masuk ke Akun Pelanggan'), findsOneWidget);
      authController.dispose();
    });

    testWidgets('register enforces phone_number and authenticates on success', (
      WidgetTester tester,
    ) async {
      final authController = createTestAuthController();
      await authController.restoreSession();

      await tester.pumpWidget(KopiKitaApp(authController: authController));
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('go_to_register_button')),
      );
      await tester.tap(find.byKey(const Key('go_to_register_button')));
      await tester.pumpAndSettle();

      expect(find.text('Buat Akun KopiKita'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('register_name_field')),
        'Budi Santoso',
      );
      await tester.enterText(
        find.byKey(const Key('register_email_field')),
        'budi.santoso@perkantoran.id',
      );
      await tester.enterText(
        find.byKey(const Key('register_password_field')),
        'Password123!',
      );

      // Submit without phone number should trigger validation error.
      await tester.ensureVisible(
        find.byKey(const Key('register_submit_button')),
      );
      await tester.tap(find.byKey(const Key('register_submit_button')));
      await tester.pumpAndSettle();

      expect(
        find.text('Nomor HP wajib diisi agar barista dapat menghubungi Anda.'),
        findsOneWidget,
      );

      await tester.enterText(
        find.byKey(const Key('register_phone_field')),
        '081398765432',
      );
      await tester.ensureVisible(
        find.byKey(const Key('register_submit_button')),
      );
      await tester.tap(find.byKey(const Key('register_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Halo, Budi Santoso'), findsOneWidget);
      expect(find.text('Pilih Outlet KopiKita'), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_tab_settings')));
      await tester.pumpAndSettle();
      expect(find.text('081398765432'), findsOneWidget);
      authController.dispose();
    });
  });
}
