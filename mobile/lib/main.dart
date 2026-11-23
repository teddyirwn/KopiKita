import 'package:flutter/material.dart';

import 'core/config/app_config.dart';
import 'core/network/api_client.dart';
import 'core/storage/token_storage.dart';
import 'core/theme/kopikita_theme.dart';
import 'features/auth/controllers/auth_controller.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/home/screens/authenticated_home_placeholder.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KopiKitaApp());
}

class KopiKitaApp extends StatefulWidget {
  const KopiKitaApp({
    super.key,
    AuthController? authController,
  }) : _injectedAuthController = authController;

  final AuthController? _injectedAuthController;

  @override
  State<KopiKitaApp> createState() => _KopiKitaAppState();
}

class _KopiKitaAppState extends State<KopiKitaApp> {
  late final AuthController _authController;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    if (widget._injectedAuthController != null) {
      _authController = widget._injectedAuthController!;
      _ownsController = false;
    } else {
      final config = AppConfig();
      final apiClient = ApiClient(config: config);
      final tokenStorage = TokenStorage();
      _authController = AuthController(
        config: config,
        apiClient: apiClient,
        tokenStorage: tokenStorage,
      );
      _ownsController = true;
      _authController.restoreSession();
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _authController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _authController,
      builder: (context, _) {
        final disableAnimations = MediaQuery.disableAnimationsOf(context);
        return MaterialApp(
          title: 'KopiKita Pre-Order',
          debugShowCheckedModeBanner: false,
          themeMode: _authController.themeMode,
          theme: buildKopiKitaLightTheme(),
          darkTheme: buildKopiKitaDarkTheme(),
          home: AnimatedSwitcher(
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 200),
            child: _buildRootScreen(),
          ),
        );
      },
    );
  }

  Widget _buildRootScreen() {
    if (_authController.isInitializing) {
      return const _SplashLoadingScreen();
    }
    if (_authController.isAuthenticated) {
      return AuthenticatedHomePlaceholder(authController: _authController);
    }
    return LoginScreen(authController: _authController);
  }
}

class _SplashLoadingScreen extends StatelessWidget {
  const _SplashLoadingScreen();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            CircularProgressIndicator(color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text('Memuat sesi KopiKita...', style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
