import 'package:dolabi/core/services/outfit_compatibility_scorer.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const warm = WeatherInfo(
    city: 'Cairo',
    temperature: 30,
    feelsLike: 32,
    condition: 'Sunny',
    windSpeed: 4,
    forecast: [],
  );

  group('structural validation', () {
    test('accepts a dress base with optional categories omitted', () {
      expect(
        OutfitCompatibilityScorer.validateStructure([
          _item(1, ClothingCategory.dresses),
        ]),
        isEmpty,
      );
    });

    test(
      'accepts a top and bottom base with bags and accessories distinct',
      () {
        expect(
          OutfitCompatibilityScorer.validateStructure([
            _item(1, ClothingCategory.tops),
            _item(2, ClothingCategory.bottoms),
            _item(3, ClothingCategory.bags),
            _item(4, ClothingCategory.accessories),
          ]),
          isEmpty,
        );
      },
    );

    test('rejects missing base, dress mixed with separates, duplicates, '
        'and duplicate slots', () {
      expect(
        OutfitCompatibilityScorer.validateStructure([
          _item(1, ClothingCategory.shoes),
        ]),
        isNotEmpty,
      );
      expect(
        OutfitCompatibilityScorer.validateStructure([
          _item(1, ClothingCategory.dresses),
          _item(2, ClothingCategory.tops),
          _item(3, ClothingCategory.bottoms),
        ]),
        isNotEmpty,
      );
      expect(
        OutfitCompatibilityScorer.validateStructure([
          _item(1, ClothingCategory.tops),
          _item(1, ClothingCategory.bottoms),
        ]),
        isNotEmpty,
      );
      expect(
        OutfitCompatibilityScorer.validateStructure([
          _item(1, ClothingCategory.tops),
          _item(2, ClothingCategory.bottoms),
          _item(3, ClothingCategory.bags),
          _item(4, ClothingCategory.bags),
        ]),
        isNotEmpty,
      );
    });

    test('scoring rejects invalid outfit structure', () {
      expect(
        () => OutfitCompatibilityScorer().score(
          items: [_item(1, ClothingCategory.tops)],
        ),
        throwsA(isA<OutfitStructureException>()),
      );
    });
  });

  group('color compatibility', () {
    test('scores pairwise color interactions and is deterministic', () {
      final items = [
        _item(1, ClothingCategory.tops, colorValue: 0xff000000),
        _item(2, ClothingCategory.bottoms, colorValue: 0xff000000),
        _item(3, ClothingCategory.shoes, colorValue: 0xffffffff),
      ];

      final first = OutfitCompatibilityScorer().score(items: items);
      final second = OutfitCompatibilityScorer().score(items: items);
      final component = first.components[OutfitCompatibilityComponent.color]!;

      expect(component.status, CompatibilityEvidenceStatus.available);
      expect(component.score, closeTo(33.3, 1));
      expect(component.evidence.join(' '), contains('3 item pairs'));
      expect(second.score, first.score);
      expect(
        second.components[OutfitCompatibilityComponent.color]!.evidence,
        component.evidence,
      );
    });

    test('supports 24-bit RGB and opaque ARGB, rejects invalid colors', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, colorValue: 0x000000),
          _item(2, ClothingCategory.bottoms, colorValue: 0xff000000),
          _item(3, ClothingCategory.shoes, colorValue: 0x01000000),
        ],
      );
      final color = result.components[OutfitCompatibilityComponent.color]!;

      expect(color.status, CompatibilityEvidenceStatus.available);
      expect(color.evidence.join(' '), contains('1 item pair'));
      expect(color.missingDataNotes, isNotEmpty);
    });

    test('reports insufficient color evidence when no valid pair exists', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, colorValue: 0x01000000),
          _item(2, ClothingCategory.bottoms, colorValue: 0x01000001),
        ],
      );

      expect(
        result.components[OutfitCompatibilityComponent.color]!.status,
        CompatibilityEvidenceStatus.unavailable,
      );
    });
  });

  group('style and personalization', () {
    test('scores shared style tags with pairwise Jaccard overlap', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, styles: ['casual', 'smart']),
          _item(2, ClothingCategory.bottoms, styles: ['casual']),
        ],
      );

      expect(
        result.components[OutfitCompatibilityComponent.style]!.score,
        closeTo(50, 0.001),
      );
    });

    test('disjoint style tags score zero without invalidating the outfit', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, styles: ['casual']),
          _item(2, ClothingCategory.bottoms, styles: ['formal']),
        ],
      );

      expect(result.score, isNotNull);
      expect(result.components[OutfitCompatibilityComponent.style]!.score, 0);
    });

    test('empty item tags are unknown, not a match', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, styles: []),
          _item(2, ClothingCategory.bottoms, styles: ['casual']),
        ],
        stylePreferences: const ['casual'],
      );

      expect(
        result.components[OutfitCompatibilityComponent.style]!.status,
        CompatibilityEvidenceStatus.unavailable,
      );
      expect(
        result.components[OutfitCompatibilityComponent.personalization]!.score,
        100,
      );
      expect(
        result
            .components[OutfitCompatibilityComponent.personalization]!
            .missingDataNotes,
        isNotEmpty,
      );
    });

    test('averages pairwise style overlap and explains each comparison', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, styles: ['casual']),
          _item(2, ClothingCategory.bottoms, styles: ['casual']),
          _item(3, ClothingCategory.shoes, styles: ['smart']),
        ],
      );
      final style = result.components[OutfitCompatibilityComponent.style]!;

      expect(style.score, closeTo(33.333, 0.001));
      expect(style.evidence.join(' '), contains('Items 1 and 2'));
      expect(style.evidence.join(' '), contains('Items 1 and 3'));
      expect(style.evidence.join(' '), contains('Items 2 and 3'));
    });

    test('personalization is separate from style consistency and ignores '
        'favorite and wear history', () {
      final items = [
        _item(
          1,
          ClothingCategory.tops,
          styles: ['casual'],
          favorite: true,
          timesWorn: 80,
        ),
        _item(
          2,
          ClothingCategory.bottoms,
          styles: ['formal'],
          favorite: false,
          timesWorn: 0,
        ),
      ];
      final scorer = OutfitCompatibilityScorer();
      final result = scorer.score(
        items: items,
        stylePreferences: const ['casual'],
      );
      final withoutBehavioralMetadata = scorer.score(
        items: [
          _item(1, ClothingCategory.tops, styles: ['casual']),
          _item(2, ClothingCategory.bottoms, styles: ['formal']),
        ],
        stylePreferences: const ['casual'],
      );

      expect(result.components[OutfitCompatibilityComponent.style]!.score, 0);
      expect(
        result.components[OutfitCompatibilityComponent.personalization]!.score,
        50,
      );
      expect(result.score, withoutBehavioralMetadata.score);
    });

    test(
      'no preference match scores zero and empty preferences are unavailable',
      () {
        final scorer = OutfitCompatibilityScorer();
        final noMatch = scorer.score(
          items: [
            _item(1, ClothingCategory.tops, styles: ['formal']),
            _item(2, ClothingCategory.bottoms, styles: ['formal']),
          ],
          stylePreferences: const ['casual'],
        );
        final noPreferences = scorer.score(
          items: [
            _item(1, ClothingCategory.tops),
            _item(2, ClothingCategory.bottoms),
          ],
        );

        expect(
          noMatch
              .components[OutfitCompatibilityComponent.personalization]!
              .score,
          0,
        );
        expect(
          noPreferences
              .components[OutfitCompatibilityComponent.personalization]!
              .status,
          CompatibilityEvidenceStatus.unavailable,
        );
      },
    );
  });

  group('occasion, pattern, and season evidence', () {
    test('occasion and pattern are unavailable rather than inferred', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops),
          _item(2, ClothingCategory.bottoms),
        ],
        occasion: Occasion.wedding,
      );

      expect(
        result.components[OutfitCompatibilityComponent.occasion]!.status,
        CompatibilityEvidenceStatus.unavailable,
      );
      expect(
        result.components[OutfitCompatibilityComponent.pattern]!.status,
        CompatibilityEvidenceStatus.unavailable,
      );
      expect(
        result
            .components[OutfitCompatibilityComponent.occasion]!
            .missingDataNotes,
        contains(contains('item-level occasion')),
      );
      expect(
        result
            .components[OutfitCompatibilityComponent.pattern]!
            .missingDataNotes,
        contains(contains('Pattern')),
      );
    });

    test('scores matching seasons from explicit weather-derived context', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, seasons: [Season.summer]),
          _item(2, ClothingCategory.bottoms, seasons: [Season.summer]),
        ],
        weather: warm,
        weatherIsCurrent: true,
      );

      final season =
          result.components[OutfitCompatibilityComponent.seasonWeather]!;
      expect(season.status, CompatibilityEvidenceStatus.proxy);
      expect(season.score, 100);
      expect(season.explanation, contains('season'));
      expect(season.explanation, isNot(contains('rainproof')));
    });

    test('scores non-matching seasons and ignores missing item seasons', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, seasons: [Season.winter]),
          _item(2, ClothingCategory.bottoms, seasons: []),
        ],
        season: Season.summer,
      );

      final season =
          result.components[OutfitCompatibilityComponent.seasonWeather]!;
      expect(season.score, 0);
      expect(season.missingDataNotes, isNotEmpty);
    });

    test('season component is unavailable without context or item seasons', () {
      final noContext = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, seasons: [Season.summer]),
          _item(2, ClothingCategory.bottoms, seasons: [Season.summer]),
        ],
      );
      final noItemSeasons = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, seasons: []),
          _item(2, ClothingCategory.bottoms, seasons: []),
        ],
        season: Season.summer,
      );

      expect(
        noContext
            .components[OutfitCompatibilityComponent.seasonWeather]!
            .status,
        CompatibilityEvidenceStatus.unavailable,
      );
      expect(
        noItemSeasons
            .components[OutfitCompatibilityComponent.seasonWeather]!
            .status,
        CompatibilityEvidenceStatus.unavailable,
      );
    });

    test('weather is not used as positive evidence unless freshness is '
        'confirmed', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, seasons: [Season.summer]),
          _item(2, ClothingCategory.bottoms, seasons: [Season.summer]),
        ],
        weather: warm,
      );

      expect(
        result.components[OutfitCompatibilityComponent.seasonWeather]!.status,
        CompatibilityEvidenceStatus.unavailable,
      );
      expect(
        result
            .components[OutfitCompatibilityComponent.seasonWeather]!
            .missingDataNotes,
        contains(contains('freshness')),
      );
    });
  });

  group('complete score', () {
    test('excludes unavailable components from score and reports coverage', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, colorValue: 0xff000000),
          _item(2, ClothingCategory.bottoms, colorValue: 0xff000000),
          _item(3, ClothingCategory.shoes, styles: ['casual']),
        ],
        stylePreferences: const ['casual'],
        season: Season.spring,
      );

      expect(result.score, inInclusiveRange(0, 100));
      expect(result.evidenceCoveragePercent, closeTo(75.6, 0.1));
      expect(
        result.components[OutfitCompatibilityComponent.occasion]!.score,
        isNull,
      );
      expect(
        result.components[OutfitCompatibilityComponent.pattern]!.score,
        isNull,
      );
      expect(result.components[OutfitCompatibilityComponent.color]!.weight, 22);
      expect(result.scorerVersion, 'compatibility_v1');
    });

    test('returns insufficient evidence when all semantic components are '
        'unavailable', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, colorValue: 0x01000000, styles: []),
          _item(
            2,
            ClothingCategory.bottoms,
            colorValue: 0x01000001,
            styles: [],
          ),
        ],
      );

      expect(result.score, isNull);
      expect(result.hasSufficientEvidence, isFalse);
      expect(result.evidenceCoveragePercent, 0);
    });

    test('score and explanations are deterministic', () {
      final scorer = OutfitCompatibilityScorer();
      final items = [
        _item(1, ClothingCategory.tops, colorValue: 0xff657d9d),
        _item(2, ClothingCategory.bottoms, colorValue: 0xff657d9d),
      ];

      final first = scorer.score(items: items);
      final second = scorer.score(items: items);
      expect(second.score, first.score);
      expect(second.components, hasLength(first.components.length));
      for (final component in first.components.keys) {
        expect(
          second.components[component]!.explanation,
          first.components[component]!.explanation,
        );
        expect(
          second.components[component]!.evidence,
          first.components[component]!.evidence,
        );
      }
    });

    test('rejects simultaneous explicit season and weather context', () {
      expect(
        () => OutfitCompatibilityScorer().score(
          items: [
            _item(1, ClothingCategory.tops),
            _item(2, ClothingCategory.bottoms),
          ],
          season: Season.summer,
          weather: warm,
        ),
        throwsArgumentError,
      );
    });
  });
}

ClothingItem _item(
  int id,
  ClothingCategory category, {
  int colorValue = 0xff657d9d,
  List<String> styles = const ['casual'],
  List<Season> seasons = const [Season.spring],
  bool favorite = false,
  int timesWorn = 0,
}) => ClothingItem(
  id: id,
  name: 'Piece $id',
  category: category,
  color: 'Blue',
  colorValue: colorValue,
  seasons: seasons,
  styles: styles,
  material: '',
  createdAt: DateTime(2026, 1, id),
  isFavorite: favorite,
  timesWorn: timesWorn,
);
