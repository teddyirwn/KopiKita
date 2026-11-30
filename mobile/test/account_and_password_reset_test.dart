import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:mobile/core/config/app_config.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/network/api_exception.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/core/theme/kopikita_theme.dart';
import 'package:mobile/features/account/controllers/account_controller.dart';
import 'package:mobile/features/account/data/account_repository.dart';
import 'package:mobile/features/account/data/profile_photo_picker.dart';
import 'package:mobile/features/account/screens/account_settings_screen.dart';
import 'package:mobile/features/account/widgets/user_avatar.dart';
import 'package:mobile/features/auth/controllers/auth_controller.dart';
import 'package:mobile/features/auth/screens/forgot_password_screen.dart';
import 'package:mobile/features/auth/screens/login_screen.dart';
import 'package:mobile/features/auth/screens/reset_password_screen.dart';
import 'package:mobile/features/cart/controllers/cart_controller.dart';
import 'package:mobile/features/cart/screens/cart_screen.dart';
import 'package:mobile/features/catalog/controllers/catalog_controller.dart';
import 'package:mobile/features/catalog/data/catalog_repository.dart';
import 'package:mobile/features/catalog/models/category_model.dart';
import 'package:mobile/features/catalog/models/menu_model.dart';
import 'package:mobile/features/catalog/models/outlet_model.dart';
import 'package:mobile/features/orders/controllers/order_controller.dart';
import 'package:mobile/features/orders/data/order_repository.dart';
import 'package:mobile/main.dart';

/// 1x1 transparent PNG bytes for Image.memory / multipart upload tests.
final Uint8List _validPngBytes = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

class _FakePhotoPicker implements ProfilePhotoPicker {
  PickedProfilePhoto? nextCameraPhoto;
  PickedProfilePhoto? nextGalleryPhoto;

  @override
  Future<PickedProfilePhoto?> pickFromCamera() async => nextCameraPhoto;

  @override
  Future<PickedProfilePhoto?> pickFromGallery() async => nextGalleryPhoto;
}

class _TestHarness {
  _TestHarness({
    DateTime Function()? nowProvider,
    _FakePhotoPicker? photoPicker,
  }) : photoPicker = photoPicker ?? _FakePhotoPicker() {
    config = AppConfig(useMockApi: true);
    apiClient = ApiClient(config: config, nowProvider: nowProvider);
    tokenStorage = TokenStorage(useMemoryOnly: true);
    authController = AuthController(
      config: config,
      apiClient: apiClient,
      tokenStorage: tokenStorage,
    );
    catalogController = CatalogController(
      repository: CatalogRepository(apiClient: apiClient),
      tokenProvider: () => authController.token,
      onUnauthorized: authController.handleUnauthorized,
      onServerTimeUpdated: authController.updateServerTime,
    );
    cartController = CartController();
    orderController = OrderController(
      repository: OrderRepository(apiClient: apiClient),
      tokenProvider: () => authController.token,
      onUnauthorized: authController.handleUnauthorized,
      onServerTimeUpdated: authController.updateServerTime,
    );
    accountController = AccountController(
      repository: AccountRepository(apiClient: apiClient),
      tokenProvider: () => authController.token,
      onUserUpdated: authController.updateCurrentUser,
      onUnauthorized: authController.handleUnauthorized,
      onServerTimeUpdated: authController.updateServerTime,
      photoPicker: this.photoPicker,
      tickDuration: const Duration(milliseconds: 10),
    );
  }

  late final AppConfig config;
  late final ApiClient apiClient;
  late final TokenStorage tokenStorage;
  late final AuthController authController;
  late final CatalogController catalogController;
  late final CartController cartController;
  late final OrderController orderController;
  late final AccountController accountController;
  final _FakePhotoPicker photoPicker;

  Future<void> loginDemoCustomer() async {
    await authController.restoreSession();
    final ok = await authController.login(
      email: 'customer1@kopikita.test',
      password: 'password',
    );
    expect(ok, isTrue);
  }

  void dispose() {
    accountController.dispose();
    orderController.dispose();
    cartController.dispose();
    catalogController.dispose();
    authController.dispose();
  }
}

void main() {
  setUpAll(() {
    KopiKitaTypography.useRuntimeGoogleFonts = false;
  });

  group('ApiClient HTTP contract for MOB-06 endpoints', () {
    test(
      'sends forgot-password, reset-password, profile, multipart photo, delete photo, and change-password',
      () async {
        final recordedRequests = <String>[];
        String? capturedMultipartField;
        String? capturedMultipartFilename;
        String? capturedAuthHeader;

        final mockHttp = MockClient((request) async {
          recordedRequests.add('${request.method} ${request.url.path}');
          if (request.url.path == '/api/v1/auth/forgot-password') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['email'], 'budi@kopikita.test');
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'message': 'Jika email terdaftar, kode OTP telah dikirim.',
                'meta': <String, dynamic>{
                  'server_time': '2026-11-27T10:00:00+07:00',
                },
                'data': <String, dynamic>{
                  'expires_in': 600,
                  'resend_after': 60,
                },
              }),
              200,
            );
          }
          if (request.url.path == '/api/v1/auth/reset-password') {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['otp'], '123456');
            expect(body['password'], 'PasswordBaru123');
            expect(body['password_confirmation'], 'PasswordBaru123');
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'message': 'Password berhasil direset.',
                'meta': <String, dynamic>{
                  'server_time': '2026-11-27T10:01:00+07:00',
                },
                'data': null,
              }),
              200,
            );
          }
          if (request.url.path == '/api/v1/profile' &&
              request.method == 'PUT') {
            expect(request.headers['Authorization'], 'Bearer token_123');
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'message': 'Profil berhasil diperbarui',
                'meta': <String, dynamic>{
                  'server_time': '2026-11-27T10:02:00+07:00',
                },
                'data': <String, dynamic>{
                  'id': 1,
                  'name': 'Budi Baru',
                  'email': 'budi@kopikita.test',
                  'phone_number': '081299998888',
                  'profile_photo_url': null,
                  'role': 'customer',
                  'outlet_id': null,
                },
              }),
              200,
            );
          }
          if (request.url.path == '/api/v1/profile/photo' &&
              request.method == 'POST') {
            capturedAuthHeader = request.headers['Authorization'];
            final bodyText = utf8.decode(request.bodyBytes, allowMalformed: true);
            capturedMultipartField = bodyText.contains('name="photo"')
                ? 'photo'
                : null;
            capturedMultipartFilename = bodyText.contains('filename="avatar.png"')
                ? 'avatar.png'
                : null;
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'message': 'Foto profil berhasil diperbarui',
                'meta': <String, dynamic>{
                  'server_time': '2026-11-27T10:03:00+07:00',
                },
                'data': <String, dynamic>{
                  'id': 1,
                  'name': 'Budi Baru',
                  'email': 'budi@kopikita.test',
                  'phone_number': '081299998888',
                  'profile_photo_url': '/storage/profile-photos/abc.png',
                  'role': 'customer',
                  'outlet_id': null,
                },
              }),
              200,
            );
          }
          if (request.url.path == '/api/v1/profile/photo' &&
              request.method == 'DELETE') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'message': 'Foto profil berhasil dihapus',
                'meta': <String, dynamic>{
                  'server_time': '2026-11-27T10:04:00+07:00',
                },
                'data': <String, dynamic>{
                  'id': 1,
                  'name': 'Budi Baru',
                  'email': 'budi@kopikita.test',
                  'phone_number': '081299998888',
                  'profile_photo_url': null,
                  'role': 'customer',
                  'outlet_id': null,
                },
              }),
              200,
            );
          }
          if (request.url.path == '/api/v1/profile/password' &&
              request.method == 'PUT') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'message': 'Password berhasil diperbarui',
                'meta': <String, dynamic>{
                  'server_time': '2026-11-27T10:05:00+07:00',
                },
                'data': null,
              }),
              200,
            );
          }
          return http.Response('Not Found', 404);
        });

        final client = ApiClient(config: AppConfig(), httpClient: mockHttp);

        final forgot = await client.forgotPassword(email: 'budi@kopikita.test');
        expect(forgot.data.expiresIn, 600);
        expect(forgot.data.resendAfter, 60);

        await client.resetPassword(
          email: 'budi@kopikita.test',
          otp: '123456',
          password: 'PasswordBaru123',
          passwordConfirmation: 'PasswordBaru123',
        );

        final updated = await client.updateProfile(
          token: 'token_123',
          name: 'Budi Baru',
          email: 'budi@kopikita.test',
          phoneNumber: '081299998888',
        );
        expect(updated.data.name, 'Budi Baru');

        final uploaded = await client.uploadProfilePhoto(
          token: 'token_123',
          bytes: _validPngBytes,
          filename: 'avatar.png',
        );
        expect(capturedAuthHeader, 'Bearer token_123');
        expect(capturedMultipartField, 'photo');
        expect(capturedMultipartFilename, 'avatar.png');
        expect(
          uploaded.data.profilePhotoUrl,
          '/storage/profile-photos/abc.png',
        );

        final deleted = await client.deleteProfilePhoto(token: 'token_123');
        expect(deleted.data.profilePhotoUrl, isNull);

        await client.changePassword(
          token: 'token_123',
          currentPassword: 'password',
          password: 'PasswordBaru123',
          passwordConfirmation: 'PasswordBaru123',
        );

        expect(recordedRequests, <String>[
          'POST /api/v1/auth/forgot-password',
          'POST /api/v1/auth/reset-password',
          'PUT /api/v1/profile',
          'POST /api/v1/profile/photo',
          'DELETE /api/v1/profile/photo',
          'PUT /api/v1/profile/password',
        ]);
      },
    );

    test(
      'parses 429 Retry-After / retry_after_seconds and 422 CURRENT_PASSWORD_INVALID',
      () async {
        final mockHttp = MockClient((request) async {
          if (request.url.path == '/api/v1/auth/forgot-password') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': false,
                'error': <String, dynamic>{
                  'code': 'TOO_MANY_REQUESTS',
                  'message': 'Terlalu banyak percobaan.',
                  'details': <String, dynamic>{'retry_after_seconds': 42},
                },
              }),
              429,
              headers: <String, String>{'retry-after': '42'},
            );
          }
          return http.Response(
            jsonEncode(<String, dynamic>{
              'success': false,
              'error': <String, dynamic>{
                'code': 'CURRENT_PASSWORD_INVALID',
                'message': 'Password lama salah.',
              },
            }),
            422,
          );
        });

        final client = ApiClient(config: AppConfig(), httpClient: mockHttp);

        await expectLater(
          () => client.forgotPassword(email: 'budi@kopikita.test'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 429)
                .having((e) => e.code, 'code', 'TOO_MANY_REQUESTS')
                .having((e) => e.retryAfterSeconds, 'retryAfterSeconds', 42),
          ),
        );

        await expectLater(
          () => client.changePassword(
            token: 'token',
            currentPassword: 'salah',
            password: 'PasswordBaru123',
            passwordConfirmation: 'PasswordBaru123',
          ),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 422)
                .having((e) => e.code, 'code', 'CURRENT_PASSWORD_INVALID'),
          ),
        );
      },
    );
  });

  group('FR-M08 Account Settings flow', () {
    testWidgets(
      'navigates from home card, updates profile & syncs to home, validates photo preview/2MB/delete, and highlights wrong current password',
      (tester) async {
        final harness = _TestHarness();
        addTearDown(harness.dispose);
        await harness.loginDemoCustomer();

        await tester.pumpWidget(
          KopiKitaApp(
            authController: harness.authController,
            catalogController: harness.catalogController,
            cartController: harness.cartController,
            orderController: harness.orderController,
            accountController: harness.accountController,
          ),
        );
        await tester.pumpAndSettle();

        // Open Pengaturan tab -> Edit Profil & Foto
        await tester.tap(find.byKey(const Key('nav_tab_settings')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settings_edit_profile_tile')));
        await tester.pumpAndSettle();

        expect(find.text('Edit Profil & Foto'), findsOneWidget);
        expect(
          find.text(
            'Nomor ini dipakai barista untuk menghubungi Anda jika ada kendala pesanan',
          ),
          findsOneWidget,
        );

        // Verify minimum 48dp touch targets for interactive buttons
        final saveProfileSize = tester.getSize(
          find.byKey(const Key('save_profile_button')),
        );
        expect(saveProfileSize.height, greaterThanOrEqualTo(48));

        // Update profile
        await tester.enterText(
          find.byKey(const Key('profile_name_field')),
          'Budi Updated',
        );
        await tester.enterText(
          find.byKey(const Key('profile_phone_field')),
          '081277776666',
        );
        await tester.ensureVisible(find.byKey(const Key('save_profile_button')));
        await tester.tap(find.byKey(const Key('save_profile_button')));
        await tester.pumpAndSettle();

        expect(harness.authController.currentUser?.name, 'Budi Updated');
        expect(
          harness.authController.currentUser?.phoneNumber,
          '081277776666',
        );

        // Reject photo > 2 MB client-side
        harness.photoPicker.nextGalleryPhoto = PickedProfilePhoto(
          bytes: Uint8List(2 * 1024 * 1024 + 10),
          filename: 'too_big.png',
        );
        await tester.ensureVisible(
          find.byKey(const Key('pick_photo_gallery_button')),
        );
        await tester.tap(find.byKey(const Key('pick_photo_gallery_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('photo_error_banner')), findsOneWidget);
        expect(find.text('Ukuran foto maksimal 2 MB.'), findsOneWidget);

        // Pick valid photo -> preview shown -> upload -> delete
        harness.photoPicker.nextCameraPhoto = PickedProfilePhoto(
          bytes: _validPngBytes,
          filename: 'avatar.png',
        );
        await tester.tap(find.byKey(const Key('pick_photo_camera_button')));
        await tester.pumpAndSettle();

        expect(find.text('Pratinjau: avatar.png'), findsOneWidget);
        expect(
          find.byKey(const Key('upload_photo_confirm_button')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('upload_photo_confirm_button')));
        await tester.pumpAndSettle();

        expect(
          harness.authController.currentUser?.profilePhotoUrl,
          isNotNull,
        );
        expect(find.byKey(const Key('delete_photo_button')), findsOneWidget);

        // Delete photo with confirmation
        await tester.tap(find.byKey(const Key('delete_photo_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('delete_photo_confirm_dialog')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('delete_photo_confirm_button')));
        await tester.pumpAndSettle();
        expect(harness.authController.currentUser?.profilePhotoUrl, isNull);
        expect(find.text('BU'), findsOneWidget); // Initials for Budi Updated

        // Navigate back to SettingsHubScreen -> open ChangePasswordScreen
        await tester.tap(find.byTooltip('Kembali'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('settings_change_password_tile')),
        );
        await tester.pumpAndSettle();

        // Change password: wrong current password shows inline error
        await tester.ensureVisible(
          find.byKey(const Key('current_password_field')),
        );
        await tester.enterText(
          find.byKey(const Key('current_password_field')),
          'wrongpass',
        );
        await tester.enterText(
          find.byKey(const Key('new_password_field')),
          'PasswordBaru123',
        );
        await tester.enterText(
          find.byKey(const Key('confirm_new_password_field')),
          'PasswordBaru123',
        );
        await tester.ensureVisible(
          find.byKey(const Key('change_password_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('change_password_submit_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Password lama salah.'), findsOneWidget);

        // Change password: valid current password succeeds and keeps session active
        await tester.enterText(
          find.byKey(const Key('current_password_field')),
          'password',
        );
        await tester.ensureVisible(
          find.byKey(const Key('change_password_submit_button')),
        );
        await tester.tap(
          find.byKey(const Key('change_password_submit_button')),
        );
        await tester.pumpAndSettle();
        expect(harness.authController.isAuthenticated, isTrue);

        // Navigate back to SettingsHubScreen and Tab 0 to confirm updated name
        await tester.tap(find.byTooltip('Kembali'));
        await tester.pumpAndSettle();
        expect(find.text('Budi Updated'), findsOneWidget);

        await tester.tap(find.byKey(const Key('nav_tab_outlets')));
        await tester.pumpAndSettle();
        expect(find.text('Halo, Budi Updated'), findsOneWidget);
      },
    );

    testWidgets('renders AccountSettingsScreen cleanly in Dark Mode', (
      tester,
    ) async {
      final harness = _TestHarness();
      addTearDown(harness.dispose);
      await harness.loginDemoCustomer();

      await tester.pumpWidget(
        MaterialApp(
          theme: buildKopiKitaLightTheme(),
          darkTheme: buildKopiKitaDarkTheme(),
          themeMode: ThemeMode.dark,
          home: AccountSettingsScreen(
            authController: harness.authController,
            accountController: harness.accountController,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(UserAvatar), findsOneWidget);
      expect(find.text('Pengaturan Akun'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      'CartScreen shows Lengkapi Nomor HP action on PHONE_NUMBER_REQUIRED error',
      (tester) async {
        final mockHttp = MockClient((request) async {
          if (request.url.path == '/api/v1/auth/login') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': true,
                'message': 'Login berhasil',
                'meta': <String, dynamic>{
                  'server_time': '2026-11-27T10:00:00+07:00',
                },
                'data': <String, dynamic>{
                  'token': 'token_no_phone',
                  'user': <String, dynamic>{
                    'id': 1,
                    'name': 'Budi',
                    'email': 'budi@kopikita.test',
                    'phone_number': null,
                    'role': 'customer',
                  },
                },
              }),
              200,
            );
          }
          if (request.url.path == '/api/v1/orders' &&
              request.method == 'POST') {
            return http.Response(
              jsonEncode(<String, dynamic>{
                'success': false,
                'error': <String, dynamic>{
                  'code': 'PHONE_NUMBER_REQUIRED',
                  'message': 'Lengkapi nomor HP pada profil Anda.',
                },
              }),
              422,
            );
          }
          return http.Response('Not Found', 404);
        });

        final config = AppConfig(useMockApi: false);
        final apiClient = ApiClient(config: config, httpClient: mockHttp);
        final authController = AuthController(
          config: config,
          apiClient: apiClient,
          tokenStorage: TokenStorage(useMemoryOnly: true),
        );
        final catalogController = CatalogController(
          repository: CatalogRepository(apiClient: apiClient),
          tokenProvider: () => authController.token,
          onUnauthorized: authController.handleUnauthorized,
          onServerTimeUpdated: authController.updateServerTime,
        );
        final cartController = CartController();
        final orderController = OrderController(
          repository: OrderRepository(apiClient: apiClient),
          tokenProvider: () => authController.token,
          onUnauthorized: authController.handleUnauthorized,
          onServerTimeUpdated: authController.updateServerTime,
        );
        addTearDown(() {
          orderController.dispose();
          cartController.dispose();
          catalogController.dispose();
          authController.dispose();
        });

        await authController.login(
          email: 'budi@kopikita.test',
          password: 'password',
        );

        const outlet = OutletModel(
          id: 1,
          code: 'OUT-01',
          name: 'KopiKita Sudirman Plaza',
          locationDetail: 'Lobby Utara',
          openTime: '07:00:00',
          closeTime: '17:00:00',
          isOpenNow: true,
        );
        const menu = MenuModel(
          id: 1,
          code: 'MN-01',
          name: 'Es Kopi Susu Gula Aren',
          description: 'Espresso & gula aren',
          basePrice: 22000,
          imageUrl: null,
          isAvailable: true,
          category: CategoryModel(
            id: 1,
            slug: 'kopi-susu',
            name: 'Kopi Susu',
            icon: 'coffee',
            sortOrder: 1,
          ),
        );
        cartController.addItem(outlet: outlet, menu: menu);
        await orderController.submitCheckout(
          cartController: cartController,
          catalogController: catalogController,
        );

        var openedSettings = false;
        await tester.pumpWidget(
          MaterialApp(
            theme: buildKopiKitaLightTheme(),
            home: CartScreen(
              authController: authController,
              catalogController: catalogController,
              cartController: cartController,
              orderController: orderController,
              onOpenAccountSettings: () => openedSettings = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final actionBtn = find.byKey(
          const Key('cart_checkout_open_settings_button'),
        );
        expect(actionBtn, findsOneWidget);
        await tester.tap(actionBtn);
        await tester.pump();
        expect(openedSettings, isTrue);
      },
    );
  });

  group('FR-M09 & BR-09 2-step OTP Forgot & Reset Password flow', () {
    testWidgets(
      'navigates from LoginScreen, treats unregistered & registered emails identically, preserves password fields on resend after 60s, handles OTP errors, and logs in with new password',
      (tester) async {
        var now = DateTime(2026, 11, 27, 10, 0, 0);
        final harness = _TestHarness(nowProvider: () => now);
        addTearDown(harness.dispose);

        // 1. From LoginScreen tap "Lupa password?"
        await tester.pumpWidget(
          MaterialApp(
            theme: buildKopiKitaLightTheme(),
            home: LoginScreen(
              authController: harness.authController,
              passwordResetTickDuration: const Duration(milliseconds: 50),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('go_to_forgot_password_button')));
        await tester.pumpAndSettle();
        expect(find.text('Lupa Kata Sandi'), findsOneWidget);

        // 2. Unregistered email still gets generic message and moves to Screen 2
        await tester.enterText(
          find.byKey(const Key('forgot_password_email_field')),
          'unknown@kopikita.test',
        );
        await tester.tap(find.byKey(const Key('forgot_password_submit_button')));
        await tester.pumpAndSettle();

        expect(
          find.text('Jika email terdaftar, kode OTP telah dikirim.'),
          findsOneWidget,
        );
        expect(find.text('Atur Kata Sandi Baru'), findsOneWidget);

        // Go back to ForgotPasswordScreen and test registered email
        await tester.tap(find.byTooltip('Kembali'));
        await tester.pumpAndSettle();
        expect(find.text('Lupa Kata Sandi'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('forgot_password_email_field')),
          'customer1@kopikita.test',
        );
        await tester.tap(find.byKey(const Key('forgot_password_submit_button')));
        await tester.pumpAndSettle();

        expect(find.text('Atur Kata Sandi Baru'), findsOneWidget);
        expect(
          find.byKey(const Key('reset_otp_expiry_banner')),
          findsOneWidget,
        );

        final firstOtp = harness.apiClient.debugMockOtpFor(
          'customer1@kopikita.test',
        );
        expect(firstOtp, isNotNull);

        // Type new password & confirmation BEFORE cooldown finishes
        await tester.enterText(
          find.byKey(const Key('reset_new_password_field')),
          'PasswordBaru123',
        );
        await tester.enterText(
          find.byKey(const Key('reset_confirm_password_field')),
          'PasswordBaru123',
        );

        // Resend button is initially disabled during 60s cooldown
        final resendBtn = find.byKey(const Key('reset_resend_otp_button'));
        expect(
          tester.widget<OutlinedButton>(resendBtn).onPressed,
          isNull,
        );

        // Advance fake clock past 60 * 50ms = 3000ms cooldown
        await tester.pump(const Duration(seconds: 4));
        expect(
          tester.widget<OutlinedButton>(resendBtn).onPressed,
          isNotNull,
        );

        // Tap Resend OTP -> password fields MUST NOT be cleared!
        await tester.tap(resendBtn);
        await tester.pumpAndSettle();

        final newPasswordField = tester.widget<TextFormField>(
          find.byKey(const Key('reset_new_password_field')),
        );
        final confirmPasswordField = tester.widget<TextFormField>(
          find.byKey(const Key('reset_confirm_password_field')),
        );
        expect(newPasswordField.controller?.text, 'PasswordBaru123');
        expect(confirmPasswordField.controller?.text, 'PasswordBaru123');

        final secondOtp = harness.apiClient.debugMockOtpFor(
          'customer1@kopikita.test',
        );
        expect(secondOtp, isNotNull);

        // Submit wrong OTP -> OTP_INVALID
        final wrongOtp = secondOtp == '000000' ? '999999' : '000000';
        await tester.enterText(
          find.byKey(const Key('reset_otp_field')),
          wrongOtp,
        );
        await tester.ensureVisible(
          find.byKey(const Key('reset_password_submit_button')),
        );
        await tester.tap(find.byKey(const Key('reset_password_submit_button')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Kode OTP salah'), findsWidgets);

        // Submit correct OTP -> resets password and returns to LoginScreen
        await tester.enterText(
          find.byKey(const Key('reset_otp_field')),
          secondOtp!,
        );
        await tester.ensureVisible(
          find.byKey(const Key('reset_password_submit_button')),
        );
        await tester.tap(find.byKey(const Key('reset_password_submit_button')));
        await tester.pumpAndSettle();

        expect(find.text('Masuk ke Akun Pelanggan'), findsOneWidget);
        expect(
          find.byKey(const Key('login_reset_success_banner')),
          findsOneWidget,
        );

        // Old password fails, new password succeeds
        final loginWithOld = await harness.authController.login(
          email: 'customer1@kopikita.test',
          password: 'password',
        );
        expect(loginWithOld, isFalse);

        final loginWithNew = await harness.authController.login(
          email: 'customer1@kopikita.test',
          password: 'PasswordBaru123',
        );
        expect(loginWithNew, isTrue);
      },
    );

    testWidgets(
      'shows OTP_ATTEMPTS_EXCEEDED, OTP_EXPIRED, and 429 countdown',
      (tester) async {
        final harness = _TestHarness();
        addTearDown(harness.dispose);

        await harness.apiClient.forgotPassword(
          email: 'customer1@kopikita.test',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: buildKopiKitaLightTheme(),
            home: ResetPasswordScreen(
              apiClient: harness.apiClient,
              email: 'customer1@kopikita.test',
              tickDuration: const Duration(milliseconds: 5),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final validOtp = harness.apiClient.debugMockOtpFor(
          'customer1@kopikita.test',
        );
        final wrongOtp = validOtp == '000000' ? '999999' : '000000';

        await tester.enterText(
          find.byKey(const Key('reset_otp_field')),
          wrongOtp,
        );
        await tester.enterText(
          find.byKey(const Key('reset_new_password_field')),
          'PasswordBaru123',
        );
        await tester.enterText(
          find.byKey(const Key('reset_confirm_password_field')),
          'PasswordBaru123',
        );

        // Fail 5 times -> OTP_ATTEMPTS_EXCEEDED
        for (var i = 0; i < 5; i++) {
          await tester.ensureVisible(
            find.byKey(const Key('reset_password_submit_button')),
          );
          await tester.tap(
            find.byKey(const Key('reset_password_submit_button')),
          );
          await tester.pumpAndSettle();
        }
        expect(
          find.textContaining('Kode OTP salah 5 kali'),
          findsWidgets,
        );

        // Request another OTP and expire it -> OTP_EXPIRED
        await harness.apiClient.forgotPassword(
          email: 'customer1@kopikita.test',
        );
        harness.apiClient.expireMockOtpFor('customer1@kopikita.test');
        await tester.tap(find.byKey(const Key('reset_password_submit_button')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Kode OTP sudah kedaluwarsa'),
          findsWidgets,
        );

        // Trigger 429 TOO_MANY_REQUESTS -> submit button shows countdown and disables
        harness.config.mockScenario = 'TOO_MANY_REQUESTS';
        await tester.tap(find.byKey(const Key('reset_password_submit_button')));
        await tester.pump();
        expect(find.textContaining('Tunggu '), findsWidgets);
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const Key('reset_password_submit_button')),
              )
              .onPressed,
          isNull,
        );
        harness.config.mockScenario = null;
        await tester.pump(const Duration(milliseconds: 300));
      },
    );

    testWidgets(
      'photo upload shows 429 rate-limit countdown and re-enables button after cooldown',
      (tester) async {
        final harness = _TestHarness();
        addTearDown(harness.dispose);
        await harness.loginDemoCustomer();

        await tester.pumpWidget(
          MaterialApp(
            theme: buildKopiKitaLightTheme(),
            home: AccountSettingsScreen(
              authController: harness.authController,
              accountController: harness.accountController,
            ),
          ),
        );
        await tester.pumpAndSettle();

        harness.photoPicker.nextGalleryPhoto = PickedProfilePhoto(
          bytes: _validPngBytes,
          filename: 'avatar.png',
        );
        await tester.tap(find.byKey(const Key('pick_photo_gallery_button')));
        await tester.pumpAndSettle();

        harness.config.mockScenario = 'TOO_MANY_REQUESTS';
        await tester.tap(find.byKey(const Key('upload_photo_confirm_button')));
        await tester.pump();

        expect(find.byKey(const Key('photo_error_banner')), findsOneWidget);
        expect(find.textContaining('Tunggu '), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const Key('upload_photo_confirm_button')),
              )
              .onPressed,
          isNull,
        );

        harness.config.mockScenario = null;
        // 45 ticks * 10ms = 450ms
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.text('Simpan Foto'), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.byKey(const Key('upload_photo_confirm_button')),
              )
              .onPressed,
          isNotNull,
        );
      },
    );

    testWidgets(
      'ForgotPasswordScreen and ResetPasswordScreen render cleanly at 375x812 in Dark Mode',
      (tester) async {
        tester.view.physicalSize = const Size(375, 812);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final harness = _TestHarness();
        addTearDown(harness.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: buildKopiKitaLightTheme(),
            darkTheme: buildKopiKitaDarkTheme(),
            themeMode: ThemeMode.dark,
            home: ForgotPasswordScreen(
              apiClient: harness.apiClient,
              initialEmail: 'customer1@kopikita.test',
              tickDuration: const Duration(milliseconds: 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Lupa Kata Sandi'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(
          MaterialApp(
            theme: buildKopiKitaLightTheme(),
            darkTheme: buildKopiKitaDarkTheme(),
            themeMode: ThemeMode.dark,
            home: ResetPasswordScreen(
              apiClient: harness.apiClient,
              email: 'customer1@kopikita.test',
              tickDuration: const Duration(milliseconds: 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Atur Kata Sandi Baru'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
