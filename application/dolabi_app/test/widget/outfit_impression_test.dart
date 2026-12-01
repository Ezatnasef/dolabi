import 'package:dolabi/core/l10n/generated/app_localizations.dart';
import 'package:dolabi/core/router/app_route_observer.dart';
import 'package:dolabi/core/services/recommendation_history_service.dart';
import 'package:dolabi/features/outfits/presentation/outfits_screen.dart';
import 'package:dolabi/providers/app_providers.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:visibility_detector/visibility_detector.dart';

void main() {
  late Duration previousVisibilityUpdateInterval;

  setUp(() {
    previousVisibilityUpdateInterval =
        VisibilityDetectorController.instance.updateInterval;
    VisibilityDetectorController.instance.updateInterval = Duration.zero;
  });

  tearDown(() {
    VisibilityDetectorController.instance.updateInterval =
        previousVisibilityUpdateInterval;
  });

  testWidgets('a visible suggestion is recorded once across rebuilds', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final history = _history(preferences);

    await _pumpScreen(tester, history: history, outfits: [_outfit(1)]);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(history.repetitionCount('1,101'), 1);

    await tester.tap(find.text('Work'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));

    expect(history.repetitionCount('1,101'), 1);
  });

  testWidgets('a card below half visibility is not recorded', (tester) async {
    tester.view.physicalSize = const Size(390, 320);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final history = _history(preferences);

    await _pumpScreen(tester, history: history, outfits: [_outfit(1)]);
    await tester.pump(const Duration(seconds: 2));
    expect(history.entries, isEmpty);

    tester.view.physicalSize = const Size(390, 900);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(history.repetitionCount('1,101'), 1);
  });

  testWidgets('suggestion cards label bags and accessories separately', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final history = _history(preferences);

    await _pumpScreen(
      tester,
      history: history,
      outfits: [_outfit(1)],
      items: [
        _clothingItem(1, ClothingCategory.bags, 'Crossbody bag'),
        _clothingItem(101, ClothingCategory.accessories, 'Silk scarf'),
      ],
    );

    expect(find.text('Bags'), findsOneWidget);
    expect(find.text('Accessories'), findsOneWidget);
  });

  testWidgets('repeated items in separate outfit cards have unique Hero tags', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final errors = <FlutterErrorDetails>[];
    final previousErrorHandler = FlutterError.onError;
    FlutterError.onError = errors.add;
    addTearDown(() => FlutterError.onError = previousErrorHandler);

    await _pumpScreen(
      tester,
      history: _history(preferences),
      outfits: [
        _outfitWithItems(1, [1, 2]),
        _outfitWithItems(2, [1, 3]),
      ],
      items: [
        _clothingItem(1, ClothingCategory.tops, 'Shared top'),
        _clothingItem(2, ClothingCategory.bottoms, 'First bottom'),
        _clothingItem(3, ClothingCategory.bottoms, 'Second bottom'),
      ],
    );
    await tester.pump();

    final tags = tester
        .widgetList<Hero>(find.byType(Hero))
        .map((hero) => hero.tag)
        .toList();
    expect(tags, hasLength(4));
    expect(tags.toSet(), hasLength(tags.length));
    expect(errors, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('suggestions below the viewport are not recorded', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final history = _history(preferences);

    await _pumpScreen(
      tester,
      history: history,
      outfits: List.generate(8, (index) => _outfit(index + 1)),
    );
    await tester.pump(const Duration(seconds: 2));

    expect(
      history.entries.map((entry) => entry.signature),
      isNot(contains('8,108')),
    );
    expect(history.entries.length, lessThan(8));
  });

  testWidgets('leaving the viewport before dwell time cancels the impression', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final history = _history(preferences);

    await _pumpScreen(
      tester,
      history: history,
      outfits: List.generate(8, (index) => _outfit(index + 1)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    final list = find
        .byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        )
        .first;
    await tester.drag(list, const Offset(0, -600));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(
      history.entries.map((entry) => entry.signature),
      isNot(contains('1,101')),
    );
  });

  testWidgets('a covered route pauses dwell and resumes on return', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final history = _history(preferences);

    await _pumpScreen(tester, history: history, outfits: [_outfit(1)]);
    Navigator.of(tester.element(find.byType(OutfitsScreen))).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Covered route')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(history.entries, isEmpty);

    Navigator.of(tester.element(find.text('Covered route'))).pop();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(history.repetitionCount('1,101'), 1);
  });

  testWidgets('backgrounding the app pauses the impression dwell', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final history = _history(preferences);

    await _pumpScreen(tester, history: history, outfits: [_outfit(1)]);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 2));
    expect(history.entries, isEmpty);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(history.repetitionCount('1,101'), 1);
  });

  testWidgets('a new screen presentation can record the same suggestion', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final history = _history(preferences);
    final outfit = _outfit(1);

    await _pumpScreen(tester, history: history, outfits: [outfit]);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(history.repetitionCount('1,101'), 1);

    await tester.pumpWidget(const SizedBox.shrink());
    await _pumpScreen(tester, history: history, outfits: [outfit]);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(history.repetitionCount('1,101'), 2);
  });

  testWidgets('persistence errors are reported and shown to the user', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final history = _FailingHistory(preferences: preferences);
    final reportedErrors = <FlutterErrorDetails>[];
    final previousErrorHandler = FlutterError.onError;
    FlutterError.onError = reportedErrors.add;
    addTearDown(() => FlutterError.onError = previousErrorHandler);

    await _pumpScreen(tester, history: history, outfits: [_outfit(1)]);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();

    expect(reportedErrors, hasLength(1));
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
    expect(history.attempts, 1);
    expect(tester.takeException(), isNull);

    Navigator.of(tester.element(find.byType(OutfitsScreen))).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Covered route')),
      ),
    );
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('Covered route'))).pop();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 2));
    expect(history.attempts, 1);
    expect(history.entries, isEmpty);
  });
}

RecommendationHistoryService _history(SharedPreferences preferences) =>
    RecommendationHistoryService(preferences: preferences, client: null);

Future<void> _pumpScreen(
  WidgetTester tester, {
  required RecommendationHistoryService history,
  required List<Outfit> outfits,
  List<ClothingItem> items = const [],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        itemsProvider.overrideWith((ref) async => items),
        outfitsProvider.overrideWith((ref) async => const <Outfit>[]),
        suggestionsProvider.overrideWith((ref, occasion) async => outfits),
        outfitWeatherProvider.overrideWith((ref) async => _weather),
        recommendationHistoryProvider.overrideWith((ref) => history),
      ],
      child: MaterialApp(
        navigatorObservers: [appRouteObserver],
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const OutfitsScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Outfit _outfit(int index) => Outfit(
  id: index,
  name: 'Look $index',
  itemIds: [index, index + 100],
  occasion: Occasion.casual,
  season: Season.spring,
  reason: 'mild',
  createdAt: DateTime(2026, 11, 8),
);

Outfit _outfitWithItems(int index, List<int> itemIds) => Outfit(
  id: index,
  name: 'Look $index',
  itemIds: itemIds,
  occasion: Occasion.casual,
  season: Season.spring,
  reason: 'mild',
  createdAt: DateTime(2026, 11, 8),
);

ClothingItem _clothingItem(int id, ClothingCategory category, String name) =>
    ClothingItem(
      id: id,
      name: name,
      category: category,
      color: 'Blue',
      colorValue: 0xff657d9d,
      seasons: const [Season.spring],
      styles: const ['casual'],
      material: 'Cotton',
      createdAt: DateTime(2026, 11, 8),
    );

class _FailingHistory extends RecommendationHistoryService {
  _FailingHistory({required super.preferences}) : super(client: null);

  int attempts = 0;

  @override
  Future<void> recordShown({
    required List<int> itemIds,
    required String occasion,
    required String reason,
  }) async {
    attempts++;
    throw StateError('test persistence failure');
  }
}

const _weather = WeatherInfo(
  city: 'Cairo',
  temperature: 24,
  feelsLike: 23,
  condition: 'Clear',
  windSpeed: 3,
  forecast: [],
);
