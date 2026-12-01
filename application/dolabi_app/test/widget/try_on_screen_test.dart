import 'dart:io';

import 'package:dolabi/core/l10n/generated/app_localizations.dart';
import 'package:dolabi/core/services/manual_try_on_workflow.dart';
import 'package:dolabi/features/try_on/presentation/try_on_screen.dart';
import 'package:dolabi/providers/app_providers.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;

void main() {
  testWidgets('try-on previews the selected person and garment photos', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('dolabi-try-on-screen-'),
    ))!;
    addTearDown(() async {
      if (await tester.runAsync(() => directory.exists()) == true) {
        await tester.runAsync(() => directory.delete(recursive: true));
      }
    });

    final personPath = '${directory.path}${Platform.pathSeparator}person.png';
    final garmentPath = '${directory.path}${Platform.pathSeparator}garment.png';
    final bytes = image.encodePng(image.Image(width: 8, height: 6));
    await tester.runAsync(() async {
      await File(personPath).writeAsBytes(bytes);
      await File(garmentPath).writeAsBytes(bytes);
    });

    final garment = ClothingItem(
      id: 12,
      name: 'Test shirt',
      category: ClothingCategory.tops,
      color: 'Blue',
      colorValue: 0xff657d9d,
      seasons: [Season.spring],
      styles: ['casual'],
      material: 'Cotton',
      createdAt: DateTime(2026, 1, 1),
      photoPath: garmentPath,
    );
    final garmentWithoutPhoto = ClothingItem(
      id: 13,
      name: 'No photo shirt',
      category: ClothingCategory.tops,
      color: 'Blue',
      colorValue: 0xff657d9d,
      seasons: [Season.spring],
      styles: ['casual'],
      material: 'Cotton',
      createdAt: DateTime(2026, 1, 1),
    );
    final container = ProviderContainer(
      overrides: [
        profileProvider.overrideWith(
          (ref) async => UserProfile(personPhotoPath: personPath),
        ),
        itemsProvider.overrideWith(
          (ref) async => [garment, garmentWithoutPhoto],
        ),
        tryOnSavedResultsProvider.overrideWith(
          (ref) async => const <SavedTryOnResult>[],
        ),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const TryOnScreen(),
        ),
      ),
    );
    await container.read(profileProvider.future);
    await container.read(itemsProvider.future);
    await container.read(tryOnSavedResultsProvider.future);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Person photo preview'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Test shirt'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(FilterChip, 'Test shirt'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Selected garment preview'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Selected garment preview'), findsOneWidget);
    final visibleImagePaths = tester
        .widgetList<Image>(find.byType(Image, skipOffstage: false))
        .map((widget) => widget.image)
        .whereType<FileImage>()
        .map((provider) => provider.file.path);
    expect(visibleImagePaths, contains(garmentPath));
    expect(
      container.read(profileProvider).requireValue.personPhotoPath,
      personPath,
    );
    await tester.scrollUntilVisible(
      find.text('Test shirt'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.widgetWithText(FilterChip, 'Test shirt'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Test shirt'))
          .selected,
      isFalse,
    );
    await tester.scrollUntilVisible(
      find.text('No photo shirt'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('No photo shirt'));
    await tester.pump();
    expect(
      find.text(
        'Add a photo to this wardrobe item before using it for a try-on.',
      ),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'No photo shirt'))
          .selected,
      isFalse,
    );
    expect(
      tester
          .widget<FilterChip>(find.widgetWithText(FilterChip, 'Test shirt'))
          .selected,
      isFalse,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Prepare free Kaggle try-on'),
          )
          .onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });
}
