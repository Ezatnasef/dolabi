import 'package:dolabi/core/services/outfit_candidate_generator.dart';
import 'package:dolabi/core/services/outfit_compatibility_scorer.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('generates dress bases without pairing them with separates', () {
    final result = OutfitCandidateGenerator().generate(
      items: [
        _item(1, ClothingCategory.dresses),
        _item(2, ClothingCategory.shoes),
      ],
    );

    expect(result.candidates, isNotEmpty);
    for (final candidate in result.candidates) {
      expect(
        candidate.items.any(
          (item) => item.category == ClothingCategory.dresses,
        ),
        isTrue,
      );
      expect(
        candidate.items.any((item) => item.category == ClothingCategory.tops),
        isFalse,
      );
      expect(
        candidate.items.any(
          (item) => item.category == ClothingCategory.bottoms,
        ),
        isFalse,
      );
    }
  });

  test('returns no candidates when no valid base can be formed', () {
    final result = OutfitCandidateGenerator().generate(
      items: [
        _item(1, ClothingCategory.tops),
        _item(2, ClothingCategory.shoes),
      ],
    );

    expect(result.candidates, isEmpty);
    expect(result.stats.baseCandidateCount, 0);
    expect(result.exclusionNotes.join(' '), contains('No valid'));
  });

  test(
    'generates top and bottom bases with distinct optional bag/accessory slots',
    () {
      final result = OutfitCandidateGenerator().generate(
        items: [
          _item(1, ClothingCategory.tops),
          _item(2, ClothingCategory.bottoms),
          _item(3, ClothingCategory.bags),
          _item(4, ClothingCategory.accessories),
        ],
      );

      expect(result.candidates, isNotEmpty);
      expect(
        result.candidates.any(
          (candidate) =>
              candidate.items.any(
                (item) => item.category == ClothingCategory.bags,
              ) &&
              candidate.items.any(
                (item) => item.category == ClothingCategory.accessories,
              ),
        ),
        isTrue,
      );
      for (final candidate in result.candidates) {
        expect(
          candidate.items.where(
            (item) => item.category == ClothingCategory.bags,
          ),
          hasLength(lessThanOrEqualTo(1)),
        );
        expect(
          candidate.items.where(
            (item) => item.category == ClothingCategory.accessories,
          ),
          hasLength(lessThanOrEqualTo(1)),
        );
      }
    },
  );

  test('optional slots are not required', () {
    final result =
        OutfitCandidateGenerator(
          config: OutfitCandidateGeneratorConfig(
            poolLimits: {
              ClothingCategory.shoes: 0,
              ClothingCategory.outerwear: 0,
              ClothingCategory.bags: 0,
              ClothingCategory.accessories: 0,
            },
          ),
        ).generate(
          items: [
            _item(1, ClothingCategory.tops),
            _item(2, ClothingCategory.bottoms),
          ],
        );

    expect(result.candidates, isNotEmpty);
    expect(
      result.candidates.every((candidate) => candidate.items.length == 2),
      isTrue,
    );
  });

  test('excludes laundry and invalid IDs and reports exclusion counts', () {
    final result = OutfitCandidateGenerator().generate(
      items: [
        _item(1, ClothingCategory.tops),
        _item(2, ClothingCategory.bottoms),
        _item(0, ClothingCategory.tops),
        _item(-1, ClothingCategory.bottoms),
        _item(3, ClothingCategory.shoes, inLaundry: true),
      ],
    );

    expect(result.stats.excludedInvalidIdCount, 2);
    expect(result.stats.excludedLaundryCount, 1);
    expect(
      result.candidates.every(
        (candidate) =>
            candidate.items.every((item) => item.id > 0 && !item.inLaundry),
      ),
      isTrue,
    );
  });

  test('excludes all conflicting wardrobe rows that share an ID', () {
    final result = OutfitCandidateGenerator().generate(
      items: [
        _item(1, ClothingCategory.tops),
        _item(1, ClothingCategory.bags),
        _item(2, ClothingCategory.bottoms),
      ],
    );

    expect(result.stats.excludedDuplicateIdCount, 2);
    expect(result.candidates, isEmpty);
    expect(result.structuralFallbackCandidates, isEmpty);
  });

  test('records category pool limits and truncation deterministically', () {
    final result =
        OutfitCandidateGenerator(
          config: OutfitCandidateGeneratorConfig(
            defaultPoolLimit: 2,
            poolLimits: {ClothingCategory.shoes: 1},
            beamWidth: 12,
            maxCandidates: 6,
          ),
        ).generate(
          items: [
            for (var id = 1; id <= 4; id++) _item(id, ClothingCategory.tops),
            for (var id = 5; id <= 8; id++) _item(id, ClothingCategory.bottoms),
            for (var id = 9; id <= 11; id++) _item(id, ClothingCategory.shoes),
          ],
        );

    expect(result.stats.poolSizes[ClothingCategory.tops], 2);
    expect(result.stats.poolSizes[ClothingCategory.bottoms], 2);
    expect(result.stats.poolSizes[ClothingCategory.shoes], 1);
    expect(result.stats.truncatedCounts[ClothingCategory.tops], 2);
    expect(result.stats.truncatedCounts[ClothingCategory.shoes], 2);
    expect(result.stats.baseCandidateCount, 4);
    expect(result.candidates.length, lessThanOrEqualTo(6));
  });

  test('beam width bounds each expansion stage and candidate output', () {
    final result =
        OutfitCandidateGenerator(
          config: OutfitCandidateGeneratorConfig(
            defaultPoolLimit: 5,
            beamWidth: 7,
            maxCandidates: 5,
          ),
        ).generate(
          items: [
            for (final category in ClothingCategory.values)
              for (var index = 0; index < 25; index++)
                _item(category.index * 100 + index + 1, category),
          ],
        );

    const optionalCategoryCount = 4;
    const maximumBaseCount = 5 + 5 * 5;
    const maximumExpansionCount = optionalCategoryCount * 7 * (5 + 1);
    expect(result.stats.baseCandidateCount, maximumBaseCount);
    expect(
      result.stats.scoredCandidateCount,
      lessThanOrEqualTo(maximumBaseCount + maximumExpansionCount),
    );
    expect(result.stats.beamWidth, 7);
    expect(result.candidates.length, lessThanOrEqualTo(5));
    expect(result.stats.poolSizes.values.every((size) => size <= 5), isTrue);
  });

  test('candidate items have unique IDs and deterministic signatures', () {
    final items = [
      _item(1, ClothingCategory.tops),
      _item(2, ClothingCategory.bottoms),
      _item(3, ClothingCategory.shoes),
      _item(4, ClothingCategory.bags),
      _item(5, ClothingCategory.accessories),
    ];
    final first = OutfitCandidateGenerator().generate(items: items);
    final second = OutfitCandidateGenerator().generate(
      items: items.reversed.toList(),
    );

    expect(
      first.candidates.map((candidate) => candidate.signature),
      second.candidates.map((candidate) => candidate.signature),
    );
    expect(
      first.candidates.map((candidate) => candidate.signature).toSet(),
      hasLength(first.candidates.length),
    );
    for (final candidate in first.candidates) {
      expect(
        candidate.items.map((item) => item.id).toSet(),
        hasLength(candidate.items.length),
      );
      expect(
        candidate.signature,
        (candidate.itemIds.toList()..sort()).join(','),
      );
    }
  });

  test('avoids repeated signatures supplied as history', () {
    const history = {'1,2,3'};
    final result =
        OutfitCandidateGenerator(
          config: OutfitCandidateGeneratorConfig(maxCandidates: 6),
        ).generate(
          items: [
            _item(1, ClothingCategory.tops),
            _item(6, ClothingCategory.tops),
            _item(2, ClothingCategory.bottoms),
            _item(3, ClothingCategory.shoes),
          ],
          previouslyShownSignatures: history,
        );

    expect(
      result.candidates.map((candidate) => candidate.signature),
      isNot(contains('1,2,3')),
    );
    expect(result.stats.excludedPreviouslyShownCount, greaterThan(0));
    expect(result.candidates.first.uncertaintyNotes, isNotEmpty);
  });

  test('diversifies selected candidates and reports novelty independently', () {
    final result =
        OutfitCandidateGenerator(
          config: OutfitCandidateGeneratorConfig(
            poolLimits: {
              ClothingCategory.tops: 5,
              ClothingCategory.bottoms: 5,
              ClothingCategory.shoes: 0,
              ClothingCategory.outerwear: 0,
              ClothingCategory.bags: 0,
              ClothingCategory.accessories: 0,
            },
            beamWidth: 20,
            maxCandidates: 10,
            maxJaccardOverlap: 0.6,
          ),
        ).generate(
          items: [
            for (var id = 1; id <= 5; id++) _item(id, ClothingCategory.tops),
            for (var id = 11; id <= 15; id++)
              _item(id, ClothingCategory.bottoms),
          ],
        );

    expect(result.candidates.length, greaterThan(1));
    for (var index = 0; index < result.candidates.length; index++) {
      final candidate = result.candidates[index];
      expect(candidate.ranking.rank, index + 1);
      expect(candidate.ranking.novelty, inInclusiveRange(0, 1));
      for (final previous in result.candidates.take(index)) {
        expect(
          _jaccard(candidate.itemIds.toSet(), previous.itemIds.toSet()),
          lessThanOrEqualTo(0.6),
        );
      }
    }
  });

  test('integrates scorer results and exposes unavailable evidence', () {
    final result = OutfitCandidateGenerator().generate(
      items: [
        _item(1, ClothingCategory.tops, styles: ['casual']),
        _item(2, ClothingCategory.bottoms, styles: ['casual']),
      ],
      stylePreferences: const ['casual'],
    );

    final candidate = result.candidates.first;
    expect(candidate.compatibility, isA<OutfitCompatibilityResult>());
    expect(candidate.compatibility.score, isNotNull);
    expect(candidate.compatibility.scorerVersion, 'compatibility_v1');
    expect(
      candidate
          .compatibility
          .components[OutfitCompatibilityComponent.pattern]!
          .score,
      isNull,
    );
    expect(
      candidate.uncertaintyNotes.join(' ').toLowerCase(),
      contains('pattern'),
    );
  });

  test('keeps insufficient compatibility evidence null, not zero', () {
    final result =
        OutfitCandidateGenerator(
          config: OutfitCandidateGeneratorConfig(
            poolLimits: {
              ClothingCategory.shoes: 0,
              ClothingCategory.outerwear: 0,
              ClothingCategory.bags: 0,
              ClothingCategory.accessories: 0,
            },
          ),
        ).generate(
          items: [
            _item(
              1,
              ClothingCategory.tops,
              colorValue: 0x01000000,
              styles: [],
              seasons: [],
            ),
            _item(
              2,
              ClothingCategory.bottoms,
              colorValue: 0x01000001,
              styles: [],
              seasons: [],
            ),
          ],
        );

    expect(result.candidates, hasLength(1));
    expect(result.candidates.single.compatibility.score, isNull);
    expect(result.candidates.single.ranking.compatibilityScore, isNull);
    expect(result.candidates.single.ranking.evidenceCoveragePercent, 0);
    expect(result.candidates.single.uncertaintyNotes, isNotEmpty);
  });

  test('applies eligibility before the final candidate cap', () {
    final result =
        OutfitCandidateGenerator(
          config: OutfitCandidateGeneratorConfig(
            maxCandidates: 1,
            poolLimits: {
              ClothingCategory.shoes: 0,
              ClothingCategory.outerwear: 0,
              ClothingCategory.bags: 0,
              ClothingCategory.accessories: 0,
            },
          ),
        ).generate(
          items: [
            _item(
              1,
              ClothingCategory.tops,
              colorValue: 0xff000000,
              styles: [],
              seasons: [],
            ),
            _item(
              2,
              ClothingCategory.bottoms,
              colorValue: 0xff000000,
              styles: [],
              seasons: [],
            ),
            _item(
              3,
              ClothingCategory.tops,
              colorValue: -1,
              styles: ['formal'],
              seasons: [Season.spring],
            ),
            _item(
              4,
              ClothingCategory.bottoms,
              colorValue: -1,
              styles: ['sport'],
              seasons: [Season.spring],
            ),
          ],
          stylePreferences: const ['casual'],
          season: Season.spring,
        );

    expect(result.eligibleCandidates, hasLength(1));
    expect(result.eligibleCandidates.single.signature, '3,4');
    expect(result.candidates, hasLength(1));
    expect(result.candidates.single.isEligible, isTrue);
    expect(result.structuralFallbackCandidates, isEmpty);
  });

  test(
    'returns separate score-less structural fallback when strict is empty',
    () {
      final result =
          OutfitCandidateGenerator(
            config: OutfitCandidateGeneratorConfig(
              poolLimits: {
                ClothingCategory.shoes: 0,
                ClothingCategory.outerwear: 0,
                ClothingCategory.bags: 0,
                ClothingCategory.accessories: 0,
              },
            ),
          ).generate(
            items: [
              _item(
                1,
                ClothingCategory.tops,
                colorValue: -1,
                styles: [],
                seasons: [],
              ),
              _item(
                2,
                ClothingCategory.bottoms,
                colorValue: -1,
                styles: [],
                seasons: [],
              ),
            ],
          );

      expect(result.eligibleCandidates, isEmpty);
      expect(result.ineligibleCandidates, hasLength(1));
      expect(result.structuralFallbackCandidates, hasLength(1));
      final fallback = result.structuralFallbackCandidates.single;
      expect(fallback.signature, '1,2');
      expect(
        OutfitCompatibilityScorer.validateStructure(fallback.items),
        isEmpty,
      );
      expect(fallback.itemIds.toSet(), hasLength(fallback.itemIds.length));
      expect(fallback, isA<OutfitStructuralFallbackCandidate>());
      expect(result.ineligibleCandidates.single.compatibility.score, isNull);
    },
  );

  test(
    'structural fallback preserves filtering and deterministic signatures',
    () {
      final generator = OutfitCandidateGenerator(
        config: OutfitCandidateGeneratorConfig(
          poolLimits: {
            ClothingCategory.shoes: 0,
            ClothingCategory.outerwear: 0,
            ClothingCategory.bags: 0,
            ClothingCategory.accessories: 0,
          },
        ),
      );
      final items = [
        _item(
          1,
          ClothingCategory.tops,
          colorValue: -1,
          styles: [],
          seasons: [],
        ),
        _item(
          2,
          ClothingCategory.bottoms,
          colorValue: -1,
          styles: [],
          seasons: [],
        ),
        _item(
          3,
          ClothingCategory.tops,
          colorValue: -1,
          styles: [],
          seasons: [],
        ),
        _item(
          4,
          ClothingCategory.bottoms,
          colorValue: -1,
          styles: [],
          seasons: [],
        ),
        _item(
          0,
          ClothingCategory.tops,
          colorValue: -1,
          styles: [],
          seasons: [],
        ),
        _item(
          5,
          ClothingCategory.shoes,
          colorValue: -1,
          styles: [],
          seasons: [],
          inLaundry: true,
        ),
      ];

      final first = generator.generate(items: items);
      final second = generator.generate(items: items.reversed.toList());
      final firstFallback = first.structuralFallbackCandidates
          .map((candidate) => candidate.signature)
          .toList();
      final secondFallback = second.structuralFallbackCandidates
          .map((candidate) => candidate.signature)
          .toList();

      expect(first.stats.excludedInvalidIdCount, 1);
      expect(first.stats.excludedLaundryCount, 1);
      expect(firstFallback, isNotEmpty);
      expect(firstFallback, secondFallback);
      for (final fallback in first.structuralFallbackCandidates) {
        expect(
          OutfitCompatibilityScorer.validateStructure(fallback.items),
          isEmpty,
        );
        expect(
          fallback.items.every((item) => item.id > 0 && !item.inLaundry),
          isTrue,
        );
        expect(fallback.itemIds.toSet(), hasLength(fallback.itemIds.length));
      }
    },
  );

  test('does not return fallback for history-excluded structures', () {
    final result =
        OutfitCandidateGenerator(
          config: OutfitCandidateGeneratorConfig(
            poolLimits: {
              ClothingCategory.shoes: 0,
              ClothingCategory.outerwear: 0,
              ClothingCategory.bags: 0,
              ClothingCategory.accessories: 0,
            },
          ),
        ).generate(
          items: [
            _item(
              1,
              ClothingCategory.tops,
              colorValue: -1,
              styles: [],
              seasons: [],
            ),
            _item(
              2,
              ClothingCategory.bottoms,
              colorValue: -1,
              styles: [],
              seasons: [],
            ),
          ],
          previouslyShownSignatures: const {'1,2'},
        );

    expect(result.candidates, isEmpty);
    expect(result.structuralFallbackCandidates, isEmpty);
    expect(result.stats.excludedPreviouslyShownCount, 1);
  });

  test('rejects invalid generation limits and overlap settings', () {
    expect(
      () => OutfitCandidateGeneratorConfig(defaultPoolLimit: -1),
      throwsArgumentError,
    );
    expect(
      () => OutfitCandidateGeneratorConfig(beamWidth: 2, maxCandidates: 3),
      throwsArgumentError,
    );
    expect(
      () => OutfitCandidateGeneratorConfig(maxJaccardOverlap: 1.1),
      throwsArgumentError,
    );
  });
}

double _jaccard(Set<int> left, Set<int> right) =>
    left.intersection(right).length / left.union(right).length;

ClothingItem _item(
  int id,
  ClothingCategory category, {
  int colorValue = 0xff657d9d,
  List<String> styles = const ['casual'],
  List<Season> seasons = const [Season.spring],
  bool inLaundry = false,
}) => ClothingItem(
  id: id,
  name: 'Piece $id',
  category: category,
  color: 'Blue',
  colorValue: colorValue,
  seasons: seasons,
  styles: styles,
  material: '',
  createdAt: DateTime(2026, 1, 1),
  inLaundry: inLaundry,
);
