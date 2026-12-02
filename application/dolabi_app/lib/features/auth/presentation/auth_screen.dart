import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/assets/app_assets.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/models/models.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({this.createAccount = false, super.key});

  final bool createAccount;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  var _createAccount = false;
  var _showPassword = false;
  var _busy = false;

  @override
  void initState() {
    super.initState();
    _createAccount = widget.createAccount;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final service = ref.read(authServiceProvider);
    if (!service.isConfigured) {
      _showError(AppLocalizations.of(context)!.authServiceUnavailable);
      return;
    }

    setState(() => _busy = true);
    try {
      if (_createAccount) {
        final response = await service.createAccount(
          email: _emailController.text,
          password: _passwordController.text,
          displayName: _nameController.text,
        );
        if (response.session == null) {
          if (mounted) {
            _showError(AppLocalizations.of(context)!.authCheckEmail);
          }
          return;
        }
      } else {
        await service.signIn(
          email: _emailController.text,
          password: _passwordController.text,
        );
      }
      await _continueToApp();
    } catch (error, stackTrace) {
      debugPrint('Email authentication failed: $error\n$stackTrace');
      if (mounted) _showError(_authError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetPassword() async {
    final strings = AppLocalizations.of(context)!;
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      _showError(strings.authEnterEmailForReset);
      return;
    }

    setState(() => _busy = true);
    try {
      await ref.read(authServiceProvider).sendPasswordResetEmail(email);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.authResetEmailSent)));
      }
    } catch (error, stackTrace) {
      debugPrint('Password reset failed: $error\n$stackTrace');
      if (mounted) _showError(_authError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _continueToApp() async {
    if (!mounted) return;
    if (ref.read(authServiceProvider).currentUser != null) {
      context.go(_createAccount ? '/onboarding' : '/home');
      return;
    }
    final profile = await ref.read(wardrobeRepositoryProvider).getProfile();
    if (!mounted) return;
    context.go(profile.name.trim().isEmpty ? '/onboarding' : '/home');
  }

  String _authError(Object error) {
    final strings = AppLocalizations.of(context)!;
    if (error is AuthException) {
      final message = error.message.toLowerCase();
      if (error.statusCode == '429' ||
          message.contains('rate limit') ||
          message.contains('too many')) {
        return strings.authRateLimited;
      }
      if (message.contains('already registered')) {
        return strings.authEmailAlreadyInUse;
      }
      if (message.contains('invalid login credentials') ||
          message.contains('user not found')) {
        return strings.authInvalidCredentials;
      }
      if (message.contains('password') && message.contains('at least')) {
        return strings.authWeakPassword;
      }
      if (message.contains('email not confirmed')) {
        return strings.authEmailNotConfirmed;
      }
      if (message.contains('network')) return strings.authNetworkError;
    }
    if (error is StateError) {
      return strings.authServiceUnavailable;
    }
    return strings.authUnknownError;
  }

  Future<void> _continueLocally() async {
    final profile = await ref.read(wardrobeRepositoryProvider).getProfile();
    if (!mounted) return;
    context.go(profile.name.trim().isEmpty ? '/onboarding' : '/home');
  }

  Future<void> _toggleLanguage() async {
    final settings = ref.read(settingsProvider);
    final localeCode = Localizations.localeOf(context).languageCode == 'ar'
        ? 'en'
        : 'ar';
    await ref
        .read(settingsProvider.notifier)
        .update(
          AppSettings(
            theme: settings.theme,
            localeCode: localeCode,
            temperatureUnit: settings.temperatureUnit,
            notificationsEnabled: settings.notificationsEnabled,
          ),
        );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String? _requiredName(String? value, AppLocalizations strings) {
    if (_createAccount && (value == null || value.trim().isEmpty)) {
      return strings.authEnterName;
    }
    return null;
  }

  String? _requiredEmail(String? value, AppLocalizations strings) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) return strings.authEnterEmail;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return strings.authInvalidEmail;
    }
    return null;
  }

  String? _requiredPassword(String? value, AppLocalizations strings) {
    if (value == null || value.isEmpty) return strings.authEnterPassword;
    if (value.length < 6) return strings.authWeakPassword;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final authService = ref.watch(authServiceProvider);
    final configured = authService.isConfigured;
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.page),
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: strings.back,
                      onPressed: () => context.go('/splash'),
                      icon: const Icon(Icons.arrow_back_rounded),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: _toggleLanguage,
                      icon: const Icon(Icons.language_rounded),
                      label: Text(
                        Localizations.localeOf(context).languageCode == 'ar'
                            ? strings.english
                            : strings.arabic,
                      ),
                    ),
                    Text(
                      strings.appTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                  child: SizedBox(
                    height: AppSpacing.welcomePhotoHeight,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          AppAssets.authEditorial,
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -0.15),
                          errorBuilder: (context, error, stackTrace) =>
                              const ColoredBox(color: AppColors.primary),
                        ),
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: AlignmentDirectional.centerStart,
                              end: AlignmentDirectional.centerEnd,
                              colors: [
                                AppColors.photoCaptionScrim,
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                        PositionedDirectional(
                          start: AppSpacing.md,
                          bottom: AppSpacing.md,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.checkroom_outlined,
                                color: AppColors.white,
                                size: 24,
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Text(
                                strings.appTitle,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: AppColors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.04),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Column(
                    key: ValueKey(_createAccount),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _createAccount
                            ? strings.authCreateWelcomeTitle
                            : strings.authWelcomeTitle,
                        style: theme.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        _createAccount
                            ? strings.authCreateWelcomeSubtitle
                            : strings.authWelcomeSubtitle,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeInOut,
                        child: _createAccount
                            ? Padding(
                                key: const ValueKey('account-name'),
                                padding: const EdgeInsets.only(
                                  bottom: AppSpacing.md,
                                ),
                                child: TextFormField(
                                  controller: _nameController,
                                  textCapitalization: TextCapitalization.words,
                                  autofillHints: const [AutofillHints.name],
                                  textInputAction: TextInputAction.next,
                                  validator: (value) =>
                                      _requiredName(value, strings),
                                  decoration: InputDecoration(
                                    labelText: strings.authName,
                                    prefixIcon: const Icon(
                                      Icons.person_outline_rounded,
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(
                                key: ValueKey('no-account-name'),
                              ),
                      ),
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        autocorrect: false,
                        textInputAction: TextInputAction.next,
                        validator: (value) => _requiredEmail(value, strings),
                        decoration: InputDecoration(
                          labelText: strings.authEmail,
                          prefixIcon: const Icon(Icons.mail_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _passwordController,
                        obscureText: !_showPassword,
                        autofillHints: [
                          _createAccount
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        validator: (value) => _requiredPassword(value, strings),
                        decoration: InputDecoration(
                          labelText: strings.authPassword,
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            tooltip: _showPassword
                                ? strings.authHidePassword
                                : strings.authShowPassword,
                            onPressed: () =>
                                setState(() => _showPassword = !_showPassword),
                            icon: Icon(
                              _showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!_createAccount) ...[
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: _busy ? null : _resetPassword,
                      child: Text(strings.authForgotPassword),
                    ),
                  ),
                ] else
                  const SizedBox(height: AppSpacing.md),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: _busy
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: Text(
                              _createAccount
                                  ? strings.authCreateAccount
                                  : strings.authSignIn,
                              key: ValueKey(_createAccount),
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                if (!configured) ...[
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _continueLocally,
                    icon: const Icon(Icons.phone_android_rounded),
                    label: Text(strings.authContinueLocal),
                  ),
                  if (const bool.fromEnvironment(
                    'DOLABI_DEMO_MODE',
                    defaultValue: false,
                  )) ...[
                    const SizedBox(height: AppSpacing.sm),
                    const Text(
                      'DEMO / LOCAL MODE — account data is isolated only by this app.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              await ref
                                  .read(authServiceProvider)
                                  .signIn(
                                    email: DemoAuthSession.accountAEmail,
                                    password: '',
                                  );
                              await _continueToApp();
                            },
                      child: const Text('Demo User 1'),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    OutlinedButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              await ref
                                  .read(authServiceProvider)
                                  .signIn(
                                    email: DemoAuthSession.accountBEmail,
                                    password: '',
                                  );
                              await _continueToApp();
                            },
                      child: const Text('Demo User 2'),
                    ),
                  ],
                ],
                const SizedBox(height: AppSpacing.md),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() => _createAccount = !_createAccount),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Text(
                      _createAccount
                          ? strings.authHaveAccount
                          : strings.authNeedAccount,
                      key: ValueKey('toggle-$_createAccount'),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  strings.authLocalDataNotice,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
