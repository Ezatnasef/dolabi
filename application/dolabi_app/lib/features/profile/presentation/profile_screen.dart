import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/services/account_deletion_service.dart';
import '../../../core/services/photo_permission_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/services/local_image_storage.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/photo_preview.dart';
import '../data/backup_service.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _name = TextEditingController();
  final _city = TextEditingController();
  final _deletionPassword = TextEditingController();
  final _picker = ImagePicker();
  final _imageStorage = const LocalImageStorage();
  var _loaded = false;
  var _deletingAccount = false;
  final Set<String> _styles = {};

  @override
  void dispose() {
    _name.dispose();
    _city.dispose();
    _deletionPassword.dispose();
    super.dispose();
  }

  void _load(UserProfile profile) {
    if (_loaded) return;
    _loaded = true;
    _name.text = profile.name;
    _city.text = profile.city;
    _styles.addAll(profile.stylePreferences);
  }

  Future<void> _saveProfile(UserProfile profile) async {
    await ref
        .read(wardrobeRepositoryProvider)
        .saveProfile(
          UserProfile(
            name: _name.text.trim(),
            city: _city.text.trim(),
            gender: profile.gender,
            stylePreferences: _styles.toList(),
            personPhotoPath: profile.personPhotoPath,
          ),
        );
    ref.invalidate(profileProvider);
    ref.invalidate(weatherProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.profileSaved)),
      );
    }
  }

  Future<void> _personPhoto(UserProfile profile) async {
    final strings = AppLocalizations.of(context)!;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.permissionTitle),
        content: Text(strings.permissionPhotos),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.onboardingNext),
          ),
        ],
      ),
    );
    if (accepted != true) return;
    final permission = await PhotoPermissionService.request(camera: false);
    if (!permission.isGranted && !permission.isLimited) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(strings.permissionPhotos),
            action: permission.isPermanentlyDenied
                ? SnackBarAction(
                    label: strings.settings,
                    onPressed: openAppSettings,
                  )
                : null,
          ),
        );
      }
      return;
    }
    String? savedPhotoPath;
    var profileSaved = false;
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: 2048,
        maxHeight: 3072,
      );
      if (image == null || !mounted) return;
      final photoPath = kIsWeb
          ? image.path
          : await _imageStorage.saveImage(
              sourcePath: image.path,
              prefix: 'dolabi_profile',
            );
      savedPhotoPath = photoPath;
      await ref
          .read(wardrobeRepositoryProvider)
          .saveProfile(
            UserProfile(
              name: _name.text.trim(),
              city: _city.text.trim(),
              gender: profile.gender,
              stylePreferences: _styles.toList(),
              personPhotoPath: photoPath,
            ),
          );
      profileSaved = true;
      ref.invalidate(profileProvider);
      if (profile.personPhotoPath != photoPath) {
        if (!kIsWeb) {
          await _imageStorage.deleteImage(profile.personPhotoPath);
        }
      }
    } catch (error) {
      if (!profileSaved && savedPhotoPath != null) {
        if (!kIsWeb) {
          try {
            await _imageStorage.deleteImage(savedPhotoPath);
          } catch (cleanupError) {
            debugPrint(
              'Could not remove an unsaved profile photo: $cleanupError',
            );
          }
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${strings.errorGeneric} ${error.toString()}'),
          ),
        );
      }
    }
  }

  Future<void> _removePersonPhoto(UserProfile profile) async {
    try {
      await ref
          .read(wardrobeRepositoryProvider)
          .saveProfile(
            UserProfile(
              name: profile.name,
              gender: profile.gender,
              city: profile.city,
              stylePreferences: profile.stylePreferences,
            ),
          );
      ref.invalidate(profileProvider);
      if (!kIsWeb) {
        await _imageStorage.deleteImage(profile.personPhotoPath);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.saveSuccess)),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${AppLocalizations.of(context)!.errorGeneric} $error',
            ),
          ),
        );
      }
    }
  }

  Future<void> _useLocation() async {
    final strings = AppLocalizations.of(context)!;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.permissionTitle),
        content: Text(strings.permissionLocation),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.useLocation),
          ),
        ],
      ),
    );
    if (accepted != true) return;
    try {
      final city = await const LocationService().currentCity();
      if (!mounted) return;
      if (city == null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.permissionLocation)));
      } else {
        _city.text = city;
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${strings.errorGeneric} $error')));
    }
  }

  Future<void> _clearData() async {
    final strings = AppLocalizations.of(context)!;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.clearData),
        content: Text(strings.deleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.delete),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final repository = ref.read(wardrobeRepositoryProvider);
    final items = await repository.getItems();
    final profile = await repository.getProfile();
    for (final imagePath in [
      ...items.map((item) => item.photoPath),
      profile.personPhotoPath,
    ].whereType<String>()) {
      final image = File(imagePath);
      if (await image.exists()) await image.delete();
    }
    await repository.clearAll();
    await ref.read(recommendationHistoryProvider).clearAll();
    await ref.read(settingsProvider.notifier).update(const AppSettings());
    ref.invalidate(itemsProvider);
    ref.invalidate(outfitsProvider);
    ref.invalidate(plansProvider);
    ref.invalidate(profileProvider);
    if (mounted) setState(() => _loaded = false);
  }

  Future<void> _backup(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${AppLocalizations.of(context)!.errorGeneric} $error'),
        ),
      );
    }
  }

  Future<void> _signOut() async {
    final strings = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.accountSignOut),
        content: Text(strings.authSignOutConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.accountSignOut),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final authService = ref.read(authServiceProvider);
      if (authService.currentUser != null) {
        await authService.signOut();
      }
      if (mounted) context.go('/auth');
    } catch (error, stackTrace) {
      debugPrint('Sign out failed: $error\n$stackTrace');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.authUnknownError)));
      }
    }
  }

  Future<void> _deleteAccount() async {
    final strings = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.accountDeleteTitle),
        content: Text(strings.accountDeleteWarning),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.accountDelete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    _deletionPassword.clear();
    final password = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(strings.accountDeletePasswordTitle),
          content: TextField(
            controller: _deletionPassword,
            obscureText: true,
            autofocus: true,
            decoration: InputDecoration(
              labelText: strings.authPassword,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setDialogState(() {}),
            onSubmitted: (value) {
              if (value.isNotEmpty) Navigator.pop(context, value);
            },
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(strings.cancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: _deletionPassword.text.isEmpty
                  ? null
                  : () => Navigator.pop(context, _deletionPassword.text),
              child: Text(strings.accountDelete),
            ),
          ],
        ),
      ),
    );
    if (password == null || !mounted) return;

    setState(() => _deletingAccount = true);
    try {
      final service = ref.read(accountDeletionServiceProvider);
      if (service == null) {
        throw StateError('Account deletion is unavailable for this session.');
      }
      await service.deleteAccount(password);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(strings.accountDeleteSuccess)));
      }
    } on AccountDeletionFinalizationException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.accountDeletePartialFailure)),
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Account deletion failed: ${error.runtimeType}');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.accountDeleteFailed)));
      }
    } finally {
      if (mounted) setState(() => _deletingAccount = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final profileState = ref.watch(profileProvider);
    final settings = ref.watch(settingsProvider);
    final signedInUser = ref.watch(authServiceProvider).currentUser;
    return Scaffold(
      appBar: AppBar(title: Text(strings.profile)),
      body: profileState.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text(strings.errorGeneric)),
        data: (profile) {
          _load(profile);
          final styles = {
            'casual': strings.casual,
            'smart': strings.smart,
            'sporty': strings.sporty,
            'modest': strings.modest,
            'streetwear': strings.streetwear,
          };
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                    backgroundImage: profile.personPhotoPath == null
                        ? null
                        : buildPhotoProvider(profile.personPhotoPath!),
                    child: profile.personPhotoPath == null
                        ? const Icon(Icons.person_outline_rounded, size: 34)
                        : null,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.name.isEmpty
                              ? strings.profileTitle
                              : profile.name,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        Text(
                          profile.city,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: strings.addPersonPhoto,
                    onPressed: () => _personPhoto(profile),
                    icon: const Icon(Icons.add_a_photo_outlined),
                  ),
                  if (profile.personPhotoPath != null)
                    IconButton(
                      tooltip: strings.remove,
                      onPressed: () => _removePersonPhoto(profile),
                      icon: const Icon(Icons.close_rounded),
                    ),
                ],
              ),
              if (signedInUser != null) ...[
                const SizedBox(height: AppSpacing.md),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.accountSignedIn,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        SelectableText(
                          signedInUser.email ??
                              signedInUser.displayName ??
                              signedInUser.id,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        Text(
                          strings.authLocalAccountDataNotice,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: _signOut,
                icon: const Icon(Icons.logout_rounded),
                label: Text(strings.accountSignOut),
              ),
              if (signedInUser?.email != null) ...[
                const SizedBox(height: AppSpacing.sm),
                OutlinedButton.icon(
                  onPressed: _deletingAccount ? null : _deleteAccount,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  icon: _deletingAccount
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.delete_forever_outlined),
                  label: Text(
                    _deletingAccount
                        ? strings.accountDeleteInProgress
                        : strings.accountDelete,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: _name,
                decoration: InputDecoration(labelText: strings.name),
                onEditingComplete: () => _saveProfile(profile),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _city,
                decoration: InputDecoration(
                  labelText: strings.city,
                  suffixIcon: IconButton(
                    tooltip: strings.useLocation,
                    onPressed: _useLocation,
                    icon: const Icon(Icons.my_location_rounded),
                  ),
                ),
                onEditingComplete: () => _saveProfile(profile),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                strings.stylePreferences,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: styles.entries.map((entry) {
                  final selected = _styles.contains(entry.key);
                  return FilterChip(
                    label: Text(entry.value),
                    selected: selected,
                    onSelected: (value) => setState(() {
                      value
                          ? _styles.add(entry.key)
                          : _styles.remove(entry.key);
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(
                label: strings.save,
                onPressed: () => _saveProfile(profile),
              ),
              const SizedBox(height: AppSpacing.lg),
              _settingsTitle(context, strings.settings),
              ListTile(
                title: Text(strings.theme),
                leading: const Icon(Icons.palette_outlined),
                trailing: DropdownButton<ThemeChoice>(
                  value: settings.theme,
                  underline: const SizedBox.shrink(),
                  items: [
                    DropdownMenuItem(
                      value: ThemeChoice.system,
                      child: Text(strings.system),
                    ),
                    DropdownMenuItem(
                      value: ThemeChoice.light,
                      child: Text(strings.light),
                    ),
                    DropdownMenuItem(
                      value: ThemeChoice.dark,
                      child: Text(strings.dark),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      ref
                          .read(settingsProvider.notifier)
                          .update(_copySettings(settings, theme: value));
                    }
                  },
                ),
              ),
              ListTile(
                title: Text(strings.language),
                leading: const Icon(Icons.language_rounded),
                trailing: DropdownButton<String>(
                  value: settings.localeCode.isEmpty
                      ? 'system'
                      : settings.localeCode,
                  underline: const SizedBox.shrink(),
                  items: [
                    DropdownMenuItem(
                      value: 'system',
                      child: Text(strings.system),
                    ),
                    DropdownMenuItem(value: 'en', child: Text(strings.english)),
                    DropdownMenuItem(value: 'ar', child: Text(strings.arabic)),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      ref
                          .read(settingsProvider.notifier)
                          .update(
                            _copySettings(
                              settings,
                              localeCode: value == 'system' ? '' : value,
                            ),
                          );
                    }
                  },
                ),
              ),
              SwitchListTile(
                title: Text(strings.temperatureUnit),
                secondary: const Icon(Icons.thermostat_outlined),
                subtitle: Text(
                  settings.temperatureUnit == TemperatureUnit.celsius
                      ? strings.celsius
                      : strings.fahrenheit,
                ),
                value: settings.temperatureUnit == TemperatureUnit.fahrenheit,
                onChanged: (fahrenheit) => ref
                    .read(settingsProvider.notifier)
                    .update(
                      _copySettings(
                        settings,
                        temperatureUnit: fahrenheit
                            ? TemperatureUnit.fahrenheit
                            : TemperatureUnit.celsius,
                      ),
                    ),
              ),
              SwitchListTile(
                title: Text(strings.notifications),
                secondary: const Icon(Icons.notifications_outlined),
                value: settings.notificationsEnabled,
                onChanged: (value) => ref
                    .read(settingsProvider.notifier)
                    .update(
                      _copySettings(settings, notificationsEnabled: value),
                    ),
              ),
              _settingsTitle(context, strings.appTitle),
              ListTile(
                leading: const Icon(Icons.local_laundry_service_outlined),
                title: Text(strings.laundry),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/laundry'),
              ),
              ListTile(
                leading: const Icon(Icons.insert_chart_outlined_rounded),
                title: Text(strings.statsTitle),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/stats'),
              ),
              ListTile(
                leading: const Icon(Icons.person_pin_circle_outlined),
                title: Text(strings.tryOnTitle),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/try-on'),
              ),
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: Text(strings.about),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('/about'),
              ),
              const Divider(height: AppSpacing.xl),
              OutlinedButton.icon(
                onPressed: () => _backup(
                  () => const BackupService().exportBackup(
                    ref.read(wardrobeRepositoryProvider),
                  ),
                ),
                icon: const Icon(Icons.ios_share_rounded),
                label: Text(strings.exportBackup),
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () => _backup(() async {
                  await const BackupService().importBackup(
                    ref.read(wardrobeRepositoryProvider),
                  );
                  ref.invalidate(itemsProvider);
                  ref.invalidate(outfitsProvider);
                  ref.invalidate(profileProvider);
                  ref.invalidate(weatherProvider);
                  await ref
                      .read(settingsProvider.notifier)
                      .update(
                        await ref
                            .read(wardrobeRepositoryProvider)
                            .getSettings(),
                      );
                }),
                icon: const Icon(Icons.file_download_outlined),
                label: Text(strings.importBackup),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextButton.icon(
                onPressed: _clearData,
                icon: const Icon(Icons.delete_outline_rounded),
                label: Text(strings.clearData),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _settingsTitle(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.xs),
    child: Text(title, style: Theme.of(context).textTheme.titleLarge),
  );

  AppSettings _copySettings(
    AppSettings settings, {
    ThemeChoice? theme,
    String? localeCode,
    TemperatureUnit? temperatureUnit,
    bool? notificationsEnabled,
  }) => AppSettings(
    theme: theme ?? settings.theme,
    localeCode: localeCode ?? settings.localeCode,
    temperatureUnit: temperatureUnit ?? settings.temperatureUnit,
    notificationsEnabled: notificationsEnabled ?? settings.notificationsEnabled,
  );
}

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(title: Text(strings.about)),
      body: Padding(
        padding: const EdgeInsets.all(AppSpacing.page),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.appTitle,
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(strings.welcomeSubtitle),
            const SizedBox(height: AppSpacing.lg),
            Text(strings.privacyNote),
          ],
        ),
      ),
    );
  }
}
