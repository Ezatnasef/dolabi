import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/services/account_deletion_service.dart';
import '../core/services/account_local_data_cleaner.dart';
import '../core/services/auth_service.dart';
import '../core/services/clothing_classifier.dart';
import '../core/services/local_image_storage.dart';
import '../core/services/laundry_lifecycle.dart';
import '../core/services/manual_try_on_workflow.dart';
import '../core/services/outfit_recommender.dart';
import '../core/services/recommendation_history_service.dart';
import '../core/services/replicate_try_on_service.dart';
import '../core/services/reminder_service.dart';
import '../core/services/try_on_service.dart';
import '../core/services/weather_service.dart';
import '../features/closet/data/wardrobe_repository.dart';
import '../features/try_on/data/remote_try_on_job.dart';
import '../features/try_on/data/remote_try_on_repository.dart';
import '../shared/models/models.dart';

typedef DeleteLocalAccountDatabase = Future<void> Function(String accountId);

final authServiceProvider = Provider<DolabiAuthService>((ref) {
  return DolabiAuthService(
    client: ref.watch(supabaseClientProvider),
    demoSession: ref.watch(demoAuthSessionProvider),
  );
});

final demoAuthSessionProvider = Provider<DemoAuthSession?>((ref) => null);

final supabaseClientProvider = Provider<SupabaseClient?>((ref) => null);

final accountIdProvider = Provider<String?>((ref) => null);

final remoteTryOnEnabledProvider = Provider<bool>(
  (ref) => const bool.fromEnvironment('DOLABI_REMOTE_TRY_ON_ENABLED'),
);

final remoteTryOnRepositoryProvider = Provider<RemoteTryOnRepository?>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final accountId = ref.watch(accountIdProvider);
  if (client == null ||
      accountId == null ||
      client.auth.currentUser?.id != accountId) {
    return null;
  }
  return RemoteTryOnRepository(client: client, accountId: accountId);
});

final remoteTryOnJobsProvider = FutureProvider<List<RemoteTryOnJob>>((ref) {
  if (!ref.watch(remoteTryOnEnabledProvider)) return const [];
  final repository = ref.watch(remoteTryOnRepositoryProvider);
  if (repository == null) return const [];
  return repository.listJobs();
});

final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw StateError('SharedPreferences must be initialized in main.'),
);

final recommendationHistoryProvider = Provider<RecommendationHistoryService>(
  (ref) => RecommendationHistoryService(
    preferences: ref.watch(sharedPreferencesProvider),
    client: ref.watch(supabaseClientProvider),
    accountId: ref.watch(accountIdProvider),
  ),
);

final wardrobeRepositoryProvider = Provider<WardrobeRepository>(
  (ref) => throw StateError('WardrobeRepository must be initialized in main.'),
);

final localWardrobeRepositoryProvider = Provider<WardrobeRepository>(
  (ref) =>
      throw StateError('LocalWardrobeRepository must be initialized in main.'),
);

final deleteLocalAccountDatabaseProvider = Provider<DeleteLocalAccountDatabase>(
  (ref) =>
      throw StateError('Local account cleanup must be initialized in main.'),
);

final accountDeletionServiceProvider = Provider<AccountDeletionService?>((ref) {
  final user = ref.watch(authServiceProvider).currentUser;
  final client = ref.watch(supabaseClientProvider);
  if (user?.email == null || client == null) return null;

  final accountId = user!.id;
  final preferences = ref.watch(sharedPreferencesProvider);
  final repository = ref.watch(localWardrobeRepositoryProvider);
  final deleteDatabase = ref.watch(deleteLocalAccountDatabaseProvider);
  return AccountDeletionService(
    gateway: SupabaseAccountDeletionGateway(
      client: client,
      accountId: accountId,
      email: user.email!,
    ),
    clearLocalData: AccountLocalDataCleaner(
      accountId: accountId,
      repository: repository,
      preferences: preferences,
      imageStorage: const LocalImageStorage(),
      cancelReminder: (id) => ReminderService().cancel(id),
      deleteDatabase: deleteDatabase,
    ).delete,
  );
});

final clothingClassifierProvider = Provider<ClothingClassifier>((ref) {
  final classifier = createTfliteClothingClassifier();
  ref.onDispose(classifier.dispose);
  return classifier;
});

final weatherServiceProvider = Provider<WeatherService>((ref) {
  final service = OpenMeteoWeatherService();
  ref.onDispose(service.close);
  return service;
});

final reminderServiceProvider = Provider<ReminderService>(
  (ref) => ReminderService(),
);

final laundryLifecycleProvider = Provider<LaundryLifecycle>((ref) {
  return LaundryLifecycle(
    repository: ref.watch(wardrobeRepositoryProvider),
    reminders: ref.watch(reminderServiceProvider),
  );
});

final outfitRecommenderProvider = Provider<OutfitRecommender>(
  (ref) => RuleBasedOutfitRecommender(
    history: ref.watch(recommendationHistoryProvider),
  ),
);

final tryOnServiceProvider = Provider<TryOnService>((ref) {
  return const ReplicateTryOnService();
});

final tryOnResultStoreProvider = Provider<LocalTryOnResultStore>((ref) {
  return LocalTryOnResultStore(
    accountId: ref.watch(accountIdProvider),
    preferences: ref.watch(sharedPreferencesProvider),
    imageStorage: const LocalImageStorage(),
  );
});

final tryOnSavedResultsProvider = FutureProvider<List<SavedTryOnResult>>(
  (ref) => ref.watch(tryOnResultStoreProvider).getResults(),
);

final itemsProvider = FutureProvider<List<ClothingItem>>(
  (ref) => ref.watch(wardrobeRepositoryProvider).getItems(),
);

final outfitsProvider = FutureProvider<List<Outfit>>(
  (ref) => ref.watch(wardrobeRepositoryProvider).getOutfits(),
);

final plansProvider = FutureProvider<List<PlannedOutfit>>(
  (ref) => ref.watch(wardrobeRepositoryProvider).getPlans(),
);

final profileProvider = FutureProvider<UserProfile>(
  (ref) => ref.watch(wardrobeRepositoryProvider).getProfile(),
);

final weatherProvider = FutureProvider<WeatherInfo>((ref) async {
  final profile = await ref.watch(profileProvider.future);
  return ref.watch(weatherServiceProvider).getWeather(profile.city);
});

final outfitWeatherProvider = FutureProvider<WeatherInfo?>((ref) async {
  final city = (await ref.watch(profileProvider.future)).city.trim();
  if (city.isEmpty) return null;

  try {
    return await ref.watch(weatherServiceProvider).getWeather(city);
  } on Exception {
    return null;
  }
});

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

extension AsyncValueNullable<T> on AsyncValue<T> {
  T? get valueOrNull {
    final current = this;
    return current is AsyncData<T> ? current.value : null;
  }
}

class SettingsNotifier extends Notifier<AppSettings> {
  SettingsNotifier([this.initial = const AppSettings()]);

  final AppSettings initial;

  @override
  AppSettings build() => initial;

  Future<void> update(AppSettings settings) async {
    await ref.read(wardrobeRepositoryProvider).saveSettings(settings);
    state = settings;
  }
}
