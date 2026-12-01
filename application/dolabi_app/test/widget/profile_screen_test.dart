import 'package:dolabi/core/l10n/generated/app_localizations.dart';
import 'package:dolabi/core/services/auth_service.dart';
import 'package:dolabi/core/theme/app_theme.dart';
import 'package:dolabi/features/closet/data/wardrobe_repository.dart';
import 'package:dolabi/features/profile/presentation/profile_screen.dart';
import 'package:dolabi/providers/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('profile keeps sign-out visible and style chips fit a phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          wardrobeRepositoryProvider.overrideWithValue(
            MemoryWardrobeRepository(),
          ),
          authServiceProvider.overrideWithValue(const DolabiAuthService()),
        ],
        child: MaterialApp(
          theme: AppTheme.light('en'),
          darkTheme: AppTheme.dark('en'),
          themeMode: ThemeMode.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign out'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('Sign out'))),
      TextDirection.ltr,
    );
    expect(
      Theme.of(tester.element(find.text('Sign out'))).brightness,
      Brightness.light,
    );
    expect(find.text('Delete account'), findsNothing);
    await tester.ensureVisible(find.text('Streetwear'));
    await tester.pumpAndSettle();
    expect(find.byType(FilterChip), findsNWidgets(5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile settings are localized in Arabic', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          wardrobeRepositoryProvider.overrideWithValue(
            MemoryWardrobeRepository(),
          ),
          authServiceProvider.overrideWithValue(const DolabiAuthService()),
        ],
        child: const MaterialApp(
          locale: Locale('ar'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('أسلوبك'), findsOneWidget);
    expect(find.text('حفظ'), findsOneWidget);
    expect(find.text('تسجيل الخروج'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.text('أسلوبك'))),
      TextDirection.rtl,
    );
    expect(find.text('Your style'), findsNothing);
    expect(find.text('Save'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('profile renders with the dark theme without layout errors', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          wardrobeRepositoryProvider.overrideWithValue(
            MemoryWardrobeRepository(),
          ),
          authServiceProvider.overrideWithValue(const DolabiAuthService()),
        ],
        child: MaterialApp(
          theme: AppTheme.light('en'),
          darkTheme: AppTheme.dark('en'),
          themeMode: ThemeMode.dark,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      Theme.of(tester.element(find.text('Sign out'))).brightness,
      Brightness.dark,
    );
    expect(tester.takeException(), isNull);
  });
}
