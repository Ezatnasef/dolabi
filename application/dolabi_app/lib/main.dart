import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/services/auth_service.dart';

import 'core/l10n/generated/app_localizations.dart';
import 'core/services/account_local_data_cleaner.dart';
import 'core/services/reminder_service.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/closet/data/demo_seed.dart';
import 'features/closet/data/wardrobe_repository.dart';
import 'features/closet/data/supabase_wardrobe_repository.dart';
import 'providers/app_providers.dart';
import 'shared/models/models.dart';
import 'supabase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SupabaseClient? supabaseClient;
  if (DolabiSupabaseOptions.isConfigured) {
    try {
      await Supabase.initialize(
        url: DolabiSupabaseOptions.url,
        publishableKey: DolabiSupabaseOptions.publishableKey,
      );
      supabaseClient = Supabase.instance.client;
    } catch (error, stackTrace) {
      debugPrint('Account service initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
  }

  try {
    final preferences = await SharedPreferences.getInstance();
    await retryPendingAccountLocalCleanups(preferences);
    final demoSession =
        supabaseClient == null &&
            (kDebugMode ||
                const bool.fromEnvironment(
                  'DOLABI_DEMO_MODE',
                  defaultValue: false,
                ))
        ? await DemoAuthSession.load(preferences)
        : null;
    runApp(
      AccountScopedApp(
        client: supabaseClient,
        preferences: preferences,
        demoSession: demoSession,
      ),
    );
  } catch (error) {
    runApp(BootstrapErrorApp(error: error));
  }
}

class AccountScopedApp extends StatefulWidget {
  const AccountScopedApp({
    required this.client,
    required this.preferences,
    required this.demoSession,
    super.key,
  });

  final SupabaseClient? client;
  final SharedPreferences preferences;
  final DemoAuthSession? demoSession;

  @override
  State<AccountScopedApp> createState() => _AccountScopedAppState();
}

class _AccountScopedAppState extends State<AccountScopedApp> {
  final Map<String, WardrobeRepository> _localRepositories = {};
  StreamSubscription<AuthState>? _authSubscription;
  _ActiveAccountScope? _activeScope;
  Object? _error;
  String? _requestedAccountId;
  var _hasRequestedAccount = false;
  var _loading = true;
  var _generation = 0;

  @override
  void initState() {
    super.initState();
    final client = widget.client;
    final demoSession = widget.demoSession;
    demoSession?.changes.listen(
      (_) => unawaited(_activateAccount(demoSession.currentUser?.id)),
    );
    if (client != null) {
      _authSubscription = client.auth.onAuthStateChange.listen(
        (state) => unawaited(_activateAccount(state.session?.user.id)),
        onError: (Object error, StackTrace stackTrace) {
          debugPrint('Account session stream failed: $error');
          debugPrintStack(stackTrace: stackTrace);
        },
      );
    }
    unawaited(
      _activateAccount(
        client?.auth.currentUser?.id ?? demoSession?.currentUser?.id,
      ),
    );
  }

  Future<void> _reconcileLaundryNotifications(
    WardrobeRepository repository,
    String? accountId,
    String localeCode,
  ) async {
    final reminders = ReminderService();
    try {
      final items = await repository.getItems();
      for (final item in items) {
        if (!item.inLaundry || item.expectedAvailableAt == null) {
          await reminders.cancelLaundryReminder(
            itemId: item.id,
            accountId: accountId,
          );
        } else {
          await reminders.scheduleLaundryReminder(
            itemId: item.id,
            itemName: item.name,
            accountId: accountId,
            readyAt: item.expectedAvailableAt!,
            title: localeCode.toLowerCase().startsWith('ar')
                ? 'دولابي - الغسيل'
                : 'Dolabi - Laundry',
            body: localeCode.toLowerCase().startsWith('ar')
                ? 'قطعة ${item.name} متوقع تكون جاهزة للاستخدام الآن. تأكد من اكتمال الغسيل والتجفيف.'
                : '${item.name} is expected to be ready. Confirm that washing and drying are complete.',
          );
        }
      }
    } on Object catch (error) {
      debugPrint('Laundry notification reconciliation failed: $error');
    }
  }

  Future<void> _activateAccount(String? accountId) async {
    if (_loading && _hasRequestedAccount && _requestedAccountId == accountId) {
      return;
    }
    if (!_loading && _activeScope?.accountId == accountId) return;

    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
      _requestedAccountId = accountId;
      _hasRequestedAccount = true;
    });

    try {
      final localRepository = await _localRepositoryFor(accountId);
      if (accountId == null) {
        final demoSeeded =
            widget.preferences.getBool('dolabi_demo_seeded') ?? false;
        if (kIsWeb || !demoSeeded) {
          await seedDemoData(localRepository);
          if (!kIsWeb) {
            await widget.preferences.setBool('dolabi_demo_seeded', true);
          }
        }
      }

      final repository = widget.client == null || accountId == null
          ? localRepository
          : SupabaseWardrobeRepository(
              local: localRepository,
              client: widget.client!,
              preferences: widget.preferences,
              accountId: accountId,
            );
      final settings = await repository.getSettings();
      if (!mounted || generation != _generation) return;

      setState(() {
        _activeScope = _ActiveAccountScope(
          accountId: accountId,
          repository: repository,
          localRepository: localRepository,
          settings: settings,
        );
        _loading = false;
        _hasRequestedAccount = false;
      });
      unawaited(
        _reconcileLaundryNotifications(
          repository,
          accountId,
          settings.localeCode,
        ),
      );

      if (accountId != null &&
          appRouter.routeInformationProvider.value.uri.path == '/auth') {
        final displayName =
            widget.client?.auth.currentUser?.userMetadata?['display_name'];
        appRouter.go(
          displayName is String && displayName.trim().isNotEmpty
              ? '/home'
              : '/onboarding',
        );
      } else if (accountId == null &&
          appRouter.routeInformationProvider.value.uri.path != '/auth') {
        appRouter.go('/auth');
      }
    } catch (error, stackTrace) {
      debugPrint('Account data initialization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = error;
        _loading = false;
        _hasRequestedAccount = false;
      });
    }
  }

  Future<WardrobeRepository> _localRepositoryFor(String? accountId) async {
    final key = accountId ?? 'guest';
    final existing = _localRepositories[key];
    if (existing != null) return existing;

    final repository = kIsWeb
        ? DemoPersistentWebRepository(
            preferences: widget.preferences,
            accountId: key,
          )
        : await SqliteWardrobeRepository.openForAccount(accountId);
    _localRepositories[key] = repository;
    return repository;
  }

  Future<void> _deleteLocalAccountDatabase(String accountId) async {
    final repository = _localRepositories[accountId];
    if (repository == null) {
      throw StateError('The local database for this account is unavailable.');
    }

    try {
      if (repository is SqliteWardrobeRepository) {
        await repository.deleteAccountDatabase();
      } else {
        await repository.clearAll();
      }
    } finally {
      _localRepositories.remove(accountId);
    }
  }

  @override
  void dispose() {
    unawaited(_authSubscription?.cancel());
    unawaited(_closeRepositories());
    super.dispose();
  }

  Future<void> _closeRepositories() async {
    for (final repository in _localRepositories.values) {
      if (repository is SqliteWardrobeRepository) {
        try {
          await repository.close();
        } catch (error, stackTrace) {
          debugPrint('Local account database close failed: $error');
          debugPrintStack(stackTrace: stackTrace);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = _activeScope;
    if (_error != null) return BootstrapErrorApp(error: _error!);
    if (_loading || scope == null) {
      return const MaterialApp(
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    return ProviderScope(
      key: ValueKey(scope.accountId ?? 'guest'),
      overrides: [
        supabaseClientProvider.overrideWithValue(widget.client),
        demoAuthSessionProvider.overrideWithValue(widget.demoSession),
        sharedPreferencesProvider.overrideWithValue(widget.preferences),
        accountIdProvider.overrideWithValue(scope.accountId),
        wardrobeRepositoryProvider.overrideWithValue(scope.repository),
        localWardrobeRepositoryProvider.overrideWithValue(
          scope.localRepository,
        ),
        deleteLocalAccountDatabaseProvider.overrideWithValue(
          _deleteLocalAccountDatabase,
        ),
        settingsProvider.overrideWith(() => SettingsNotifier(scope.settings)),
      ],
      child: const DolabiApp(),
    );
  }
}

class _ActiveAccountScope {
  const _ActiveAccountScope({
    required this.accountId,
    required this.repository,
    required this.localRepository,
    required this.settings,
  });

  final String? accountId;
  final WardrobeRepository repository;
  final WardrobeRepository localRepository;
  final AppSettings settings;
}

class DolabiApp extends ConsumerWidget {
  const DolabiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final localeCode = settings.localeCode;
    final locale = localeCode.isEmpty ? null : Locale(localeCode);
    final theme = switch (settings.theme) {
      ThemeChoice.system => ThemeMode.system,
      ThemeChoice.light => ThemeMode.light,
      ThemeChoice.dark => ThemeMode.dark,
    };
    return MaterialApp.router(
      title: 'Dolabi',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(localeCode),
      darkTheme: AppTheme.dark(localeCode),
      themeMode: theme,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: appRouter,
    );
  }
}

class BootstrapErrorApp extends StatelessWidget {
  const BootstrapErrorApp({required this.error, super.key});

  final Object error;

  @override
  Widget build(BuildContext context) => MaterialApp(
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SelectableText(
            'Dolabi could not open its local wardrobe database.\n\n$error',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    ),
  );
}
