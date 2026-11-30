import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../../../core/theme/kopikita_theme.dart';
import '../controllers/auth_controller.dart';
import '../widgets/inline_status_banner.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.authController,
    this.passwordResetTickDuration = const Duration(seconds: 1),
  });

  final AuthController authController;
  final Duration passwordResetTickDuration;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  String? _successMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _successMessage = null;
    });
    widget.authController.clearError();
    if (!_formKey.currentState!.validate()) {
      return;
    }
    await widget.authController.login(
      email: _emailController.text,
      password: _passwordController.text,
    );
  }

  void _fillDemoCustomer() {
    _emailController.text = 'customer1@kopikita.test';
    _passwordController.text = 'password';
    widget.authController.clearError();
  }

  void _openRegister() {
    widget.authController.clearError();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RegisterScreen(authController: widget.authController),
      ),
    );
  }

  Future<void> _openForgotPassword() async {
    widget.authController.clearError();
    setState(() {
      _successMessage = null;
    });
    final resetEmail = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => ForgotPasswordScreen(
          apiClient: widget.authController.apiClient,
          initialEmail: _emailController.text,
          tickDuration: widget.passwordResetTickDuration,
        ),
      ),
    );
    if (resetEmail != null && mounted) {
      _emailController.text = resetEmail;
      _passwordController.clear();
      setState(() {
        _successMessage =
            'Kata sandi berhasil direset. Silakan masuk dengan kata sandi baru.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final isDark = theme.brightness == Brightness.dark;
    final platformBrightness = MediaQuery.platformBrightnessOf(context);

    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: widget.authController,
          builder: (context, _) {
            final controller = widget.authController;
            final errorMessage = controller.errorMessage;

            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 20,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          _EnvironmentPill(useMockApi: controller.useMockApi),
                          IconButton(
                            tooltip: isDark
                                ? 'Beralih ke Mode Terang'
                                : 'Beralih ke Mode Gelap',
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: () => controller
                                .toggleThemeMode(platformBrightness),
                            icon: Icon(
                              isDark
                                  ? PhosphorIconsRegular.sun
                                  : PhosphorIconsRegular.moon,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: colorScheme.primary,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: ExcludeSemantics(
                              child: Icon(
                                PhosphorIconsBold.coffee,
                                color: colorScheme.onPrimary,
                                size: 28,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'KopiKita',
                                  style: theme.textTheme.headlineSmall,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Pre-Order Kopi Perkantoran • 07.00–17.00 WIB',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Text(
                                  'Masuk ke Akun Pelanggan',
                                  style: theme.textTheme.titleLarge,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Pesan kopi lebih cepat tanpa antre di jam sibuk.',
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                if (_successMessage != null) ...<Widget>[
                                  InlineStatusBanner(
                                    key: const Key('login_reset_success_banner'),
                                    message: _successMessage!,
                                    style: statusColors.siapDiambil,
                                    icon: PhosphorIconsRegular.checkCircle,
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                if (errorMessage != null) ...<Widget>[
                                  InlineStatusBanner(
                                    message: errorMessage,
                                    style: statusColors.dibatalkan,
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                TextFormField(
                                  key: const Key('login_email_field'),
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autocorrect: false,
                                  style: theme.textTheme.bodyLarge,
                                  validator: AuthController.validateEmail,
                                  decoration: const InputDecoration(
                                    labelText: 'Email',
                                    hintText: 'nama@perkantoran.id',
                                    prefixIcon: ExcludeSemantics(
                                      child: Icon(
                                        PhosphorIconsRegular.envelopeSimple,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                TextFormField(
                                  key: const Key('login_password_field'),
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => _submit(),
                                  style: theme.textTheme.bodyLarge,
                                  validator: AuthController.validatePassword,
                                  decoration: InputDecoration(
                                    labelText: 'Kata Sandi',
                                    hintText: 'Masukkan kata sandi',
                                    prefixIcon: const ExcludeSemantics(
                                      child: Icon(PhosphorIconsRegular.lockKey),
                                    ),
                                    suffixIcon: IconButton(
                                      tooltip: _obscurePassword
                                          ? 'Tampilkan kata sandi'
                                          : 'Sembunyikan kata sandi',
                                      constraints: const BoxConstraints(
                                        minWidth: 48,
                                        minHeight: 48,
                                      ),
                                      onPressed: () {
                                        setState(() {
                                          _obscurePassword = !_obscurePassword;
                                        });
                                      },
                                      icon: Icon(
                                        _obscurePassword
                                            ? PhosphorIconsRegular.eye
                                            : PhosphorIconsRegular.eyeSlash,
                                      ),
                                    ),
                                  ),
                                ),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    key: const Key(
                                      'go_to_forgot_password_button',
                                    ),
                                    onPressed: controller.isLoading
                                        ? null
                                        : _openForgotPassword,
                                    child: const Text('Lupa password?'),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                FilledButton(
                                  key: const Key('login_submit_button'),
                                  onPressed: controller.isLoading ? null : _submit,
                                  child: controller.isLoading
                                      ? SizedBox(
                                          height: 20,
                                          width: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2.5,
                                            color: colorScheme.onPrimary,
                                          ),
                                        )
                                      : const Text('Masuk'),
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  key: const Key('login_demo_fill_button'),
                                  onPressed: controller.isLoading
                                      ? null
                                      : _fillDemoCustomer,
                                  icon: const ExcludeSemantics(
                                    child: Icon(
                                      PhosphorIconsRegular.sparkle,
                                      size: 18,
                                    ),
                                  ),
                                  label: const Text(
                                    'Isi Akun Uji (customer1@kopikita.test)',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            'Belum punya akun?',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          TextButton(
                            key: const Key('go_to_register_button'),
                            onPressed:
                                controller.isLoading ? null : _openRegister,
                            child: const Text('Daftar Sekarang'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      _MockModeToggleCard(controller: controller),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _EnvironmentPill extends StatelessWidget {
  const _EnvironmentPill({required this.useMockApi});

  final bool useMockApi;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColors = theme.extension<KopiKitaStatusColors>()!;
    final style = useMockApi ? statusColors.diproses : statusColors.siapDiambil;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(9999),
        border: Border.all(color: style.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ExcludeSemantics(
            child: Icon(
              PhosphorIconsRegular.plugsConnected,
              size: 16,
              color: style.foreground,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            useMockApi ? 'Mode Mock In-App' : 'Mode Server API',
            style: theme.textTheme.bodySmall?.copyWith(
              color: style.foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _MockModeToggleCard extends StatelessWidget {
  const _MockModeToggleCard({required this.controller});

  final AuthController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      color: colorScheme.surfaceContainerHighest,
      child: SwitchListTile.adaptive(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        title: Text(
          'Gunakan Mock API In-App',
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          controller.useMockApi
              ? 'Aktif (simulasi offline di dalam aplikasi)'
              : 'Menghubungkan ke ${controller.apiBaseUrl}',
          style: theme.textTheme.bodySmall,
        ),
        value: controller.useMockApi,
        onChanged: controller.isLoading ? null : controller.setUseMockApi,
      ),
    );
  }
}
