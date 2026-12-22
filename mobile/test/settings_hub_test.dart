import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile/core/config/app_config.dart';
import 'package:mobile/core/network/api_client.dart';
import 'package:mobile/core/storage/token_storage.dart';
import 'package:mobile/core/theme/kopikita_theme.dart';
import 'package:mobile/features/account/controllers/account_controller.dart';
import 'package:mobile/features/account/data/account_repository.dart';
import 'package:mobile/features/account/screens/change_password_screen.dart';
import 'package:mobile/features/account/screens/edit_profile_screen.dart';
import 'package:mobile/features/account/screens/settings_hub_screen.dart';
import 'package:mobile/features/auth/controllers/auth_controller.dart';

Future<({AuthController auth, AccountController account})> _createControllers({
  bool useMockApi = true,
}) async {
  final config = AppConfig(useMockApi: useMockApi);
  final apiClient = ApiClient(config: config);
  final tokenStorage = TokenStorage(useMemoryOnly: true);
  final auth = AuthController(
    config: config,
    apiClient: apiClient,
    tokenStorage: tokenStorage,
  );
  await auth.restoreSession();
  final ok = await auth.login(
    email: 'customer1@kopikita.test',
    password: 'password',
  );
  expect(ok, isTrue);

  final account = AccountController(
    repository: AccountRepository(apiClient: apiClient),
    tokenProvider: () => auth.token,
    onUserUpdated: auth.updateCurrentUser,
    onUnauthorized: auth.handleUnauthorized,
    onServerTimeUpdated: auth.updateServerTime,
  );
  return (auth: auth, account: account);
}

void main() {
  setUpAll(() {
    KopiKitaTypography.useRuntimeGoogleFonts = false;
  });

  group('AuthController.setThemeMode', () {
    test('updates themeMode across system, light, and dark with no-op guard',
        () async {
      final controllers = await _createControllers();
      addTearDown(() {
        controllers.account.dispose();
        controllers.auth.dispose();
      });

      var notifications = 0;
      controllers.auth.addListener(() => notifications++);

      expect(controllers.auth.themeMode, ThemeMode.system);

      controllers.auth.setThemeMode(ThemeMode.system);
      expect(notifications, 0);

      controllers.auth.setThemeMode(ThemeMode.light);
      expect(controllers.auth.themeMode, ThemeMode.light);
      expect(notifications, 1);

      controllers.auth.setThemeMode(ThemeMode.dark);
      expect(controllers.auth.themeMode, ThemeMode.dark);
      expect(notifications, 2);

      controllers.auth.setThemeMode(ThemeMode.system);
      expect(controllers.auth.themeMode, ThemeMode.system);
      expect(notifications, 3);
    });
  });

  group('SettingsHubScreen & focused sub-screens', () {
    testWidgets(
        'renders profile summary without email mid-word wrap, 3-option theme selector, sub-screens, and logout confirmation at 360x800 (Light & Dark)',
        (WidgetTester tester) async {
      addTearDown(tester.view.reset);

      for (final themeData in <ThemeData>[
        buildKopiKitaLightTheme(),
        buildKopiKitaDarkTheme(),
      ]) {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;

        final controllers = await _createControllers(useMockApi: true);
        addTearDown(() {
          controllers.account.dispose();
          controllers.auth.dispose();
        });

        await tester.pumpWidget(
          ListenableBuilder(
            listenable: controllers.auth,
            builder: (context, _) {
              return MaterialApp(
                theme: themeData,
                darkTheme: buildKopiKitaDarkTheme(),
                home: SettingsHubScreen(
                  authController: controllers.auth,
                  accountController: controllers.account,
                  isEmbeddedTab: true,
                ),
              );
            },
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pengaturan'), findsOneWidget);
        expect(
          find.byKey(const Key('settings_profile_summary_card')),
          findsOneWidget,
        );

        final emailFinder = find.byKey(const Key('settings_profile_email'));
        expect(emailFinder, findsOneWidget);
        final emailText = tester.widget<Text>(emailFinder);
        expect(emailText.data, 'customer1@kopikita.test');
        expect(emailText.maxLines, 1);
        expect(emailText.overflow, TextOverflow.ellipsis);
        final emailParagraph = tester.renderObject<RenderParagraph>(emailFinder);
        expect(emailParagraph.size.height, lessThan(28));

        expect(
          find.byKey(const Key('settings_api_mode_footer')),
          findsOneWidget,
        );
        expect(
          find.text('KopiKita Pre-Order • Mode Mock API'),
          findsOneWidget,
        );

        // 3-option theme selector: Sistem / Terang / Gelap
        expect(find.byKey(const Key('settings_theme_selector')), findsOneWidget);
        await tester.ensureVisible(find.byKey(const Key('theme_option_light')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('theme_option_light')));
        await tester.pumpAndSettle();
        expect(controllers.auth.themeMode, ThemeMode.light);

        await tester.tap(find.byKey(const Key('theme_option_dark')));
        await tester.pumpAndSettle();
        expect(controllers.auth.themeMode, ThemeMode.dark);

        await tester.tap(find.byKey(const Key('theme_option_system')));
        await tester.pumpAndSettle();
        expect(controllers.auth.themeMode, ThemeMode.system);

        // Navigate to EditProfileScreen
        await tester.ensureVisible(
          find.byKey(const Key('settings_edit_profile_tile')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settings_edit_profile_tile')));
        await tester.pumpAndSettle();
        expect(find.byType(EditProfileScreen), findsOneWidget);
        expect(find.byKey(const Key('profile_name_field')), findsOneWidget);
        expect(find.byKey(const Key('pick_photo_camera_button')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Kembali'));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsHubScreen), findsOneWidget);

        // Navigate to ChangePasswordScreen
        await tester.ensureVisible(
          find.byKey(const Key('settings_change_password_tile')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('settings_change_password_tile')));
        await tester.pumpAndSettle();
        expect(find.byType(ChangePasswordScreen), findsOneWidget);
        expect(find.byKey(const Key('current_password_field')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byTooltip('Kembali'));
        await tester.pumpAndSettle();

        // Logout confirmation: Batal preserves session, Keluar logs out.
        await tester.ensureVisible(find.byKey(const Key('logout_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('logout_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('logout_confirm_dialog')), findsOneWidget);

        await tester.tap(find.byKey(const Key('logout_cancel_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('logout_confirm_dialog')), findsNothing);
        expect(controllers.auth.isAuthenticated, isTrue);

        await tester.tap(find.byKey(const Key('logout_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('logout_confirm_button')));
        await tester.pumpAndSettle();
        expect(controllers.auth.isAuthenticated, isFalse);
        expect(tester.takeException(), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
      }
    });
  });
}
