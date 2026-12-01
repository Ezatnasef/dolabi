import 'package:dolabi/core/services/outfit_compatibility_scorer.dart';
import 'package:dolabi/core/services/outfit_candidate_generator.dart';
import 'package:dolabi/core/services/outfit_ranking_eligibility_policy.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('eligibility policy', () {
    test('accepts a candidate above the default evidence threshold', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, colorValue: 0xff0000ff, styles: ['casual']),
          _item(2, ClothingCategory.bottoms, colorValue: 0xff00ff00, styles: ['casual']),
          _item(3, ClothingCategory.shoes, colorValue: 0xffff0000, styles: ['casual']),
        ],
        season: Season.spring,
        stylePreferences: const ['casual'],
      );

      final decision = OutfitRankingEligibilityPolicy().evaluate(result);
      expect(decision.eligible, isTrue);
      expect(decision.totalEvidenceCoverage, greaterThanOrEqualTo(50.0));
      expect(decision.directEvidenceCoverage, greaterThan(0.0));
      expect(decision.reason, contains('sufficient'));
    });

    test('honors an exact threshold value when the result coverage matches it', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, colorValue: 0xff0000ff, styles: ['casual']),
          _item(2, ClothingCategory.bottoms, colorValue: 0xff00ff00, styles: ['casual']),
          _item(3, ClothingCategory.shoes, colorValue: 0xffff0000, styles: ['casual']),
        ],
        season: Season.spring,
        stylePreferences: const ['casual'],
      );

      final decision = OutfitRankingEligibilityPolicy(
        config: OutfitRankingEligibilityPolicyConfig(
          minimumEvidenceCoveragePercent: result.evidenceCoveragePercent,
        ),
      ).evaluate(result);

      expect(decision.eligible, isTrue);
      expect(decision.totalEvidenceCoverage, result.evidenceCoveragePercent);
    });

    test('uses the configured threshold and rejects low coverage candidates', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, colorValue: 0xff0000ff, styles: const [], seasons: const []),
          _item(2, ClothingCategory.bottoms, colorValue: 0xff00ff00, styles: const [], seasons: const []),
        ],
      );

      final defaultDecision = const OutfitRankingEligibilityPolicy().evaluate(result);
      expect(defaultDecision.eligible, isFalse);

      final customPolicy = OutfitRankingEligibilityPolicy(
        config: const OutfitRankingEligibilityPolicyConfig(
          minimumEvidenceCoveragePercent: 0,
        ),
      );
      final decision = customPolicy.evaluate(result);
      expect(decision.eligible, isTrue);
      expect(decision.directEvidenceCoverage, greaterThan(0.0));
    });

    test('rejects a candidate below the threshold even with a valid score', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, colorValue: 0xff0000ff, styles: const [], seasons: const []),
          _item(2, ClothingCategory.bottoms, colorValue: 0xff00ff00, styles: const [], seasons: const []),
        ],
        stylePreferences: const ['casual'],
      );

      final decision = OutfitRankingEligibilityPolicy().evaluate(result);
      expect(result.score, isNotNull);
      expect(decision.eligible, isFalse);
      expect(decision.reason, contains('coverage'));
    });

    test('rejects proxy-only evidence and requires at least one direct component', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, colorValue: -1, styles: const [], seasons: const [Season.summer]),
          _item(2, ClothingCategory.bottoms, colorValue: -1, styles: const [], seasons: const [Season.summer]),
        ],
        weather: const WeatherInfo(
          city: 'Cairo',
          temperature: 30,
          feelsLike: 32,
          condition: 'Sunny',
          windSpeed: 4,
          forecast: [],
        ),
        weatherIsCurrent: true,
      );

      final decision = OutfitRankingEligibilityPolicy().evaluate(result);
      expect(result.components[OutfitCompatibilityComponent.seasonWeather]!.status,
          CompatibilityEvidenceStatus.proxy);
      expect(decision.eligible, isFalse);
      expect(decision.directEvidenceCoverage, 0);
      expect(decision.proxyEvidenceContribution, greaterThan(0));
      expect(decision.reason, contains('Proxy'));
    });

    test('classifies direct, proxy, and unavailable evidence correctly', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, colorValue: 0xff0000ff, styles: ['casual']),
          _item(2, ClothingCategory.bottoms, colorValue: 0xff00ff00, styles: ['casual'], seasons: [Season.spring]),
        ],
        weather: const WeatherInfo(
          city: 'Cairo',
          temperature: 25,
          feelsLike: 26,
          condition: 'Clear',
          windSpeed: 4,
          forecast: [],
        ),
        weatherIsCurrent: true,
        stylePreferences: const ['casual'],
      );

      final decision = OutfitRankingEligibilityPolicy().evaluate(result);
      expect(decision.componentClassifications[OutfitCompatibilityComponent.color],
          OutfitEvidenceClassification.direct);
      expect(decision.componentClassifications[OutfitCompatibilityComponent.style],
          OutfitEvidenceClassification.direct);
      expect(decision.componentClassifications[OutfitCompatibilityComponent.seasonWeather],
          OutfitEvidenceClassification.proxy);
      expect(decision.componentClassifications[OutfitCompatibilityComponent.occasion],
          OutfitEvidenceClassification.unavailable);
      expect(decision.componentClassifications[OutfitCompatibilityComponent.pattern],
          OutfitEvidenceClassification.unavailable);
      expect(decision.eligible, isTrue);
    });

    test('keeps ineligible candidates with original score while reporting reason', () {
      final result = OutfitCompatibilityScorer().score(
        items: [
          _item(1, ClothingCategory.tops, colorValue: 0xff0000ff, styles: ['casual']),
          _item(2, ClothingCategory.bottoms, colorValue: 0xff00ff00, styles: ['formal']),
        ],
      );

      final decision = OutfitRankingEligibilityPolicy().evaluate(result);
      expect(result.score, isNotNull);
      expect(decision.eligible, isFalse);
      expect(decision.totalEvidenceCoverage, lessThan(50.0));
      expect(decision.reason, contains('coverage'));
    });
  });

  group('candidate generator ranking', () {
    test('eligible candidates are ranked ahead of ineligible candidates', () {
      final result = OutfitCandidateGenerator(
        config: OutfitCandidateGeneratorConfig(
          defaultPoolLimit: 6,
          beamWidth: 12,
          maxCandidates: 10,
          poolLimits: {
            ClothingCategory.shoes: 0,
            ClothingCategory.outerwear: 0,
            ClothingCategory.bags: 0,
            ClothingCategory.accessories: 0,
          },
        ),
      ).generate(
        items: [
          _item(1, ClothingCategory.tops, styles: ['casual']),
          _item(2, ClothingCategory.bottoms, styles: ['casual']),
          _item(3, ClothingCategory.tops, styles: ['formal']),
          _item(4, ClothingCategory.bottoms, styles: ['formal']),
        ],
        stylePreferences: const ['casual'],
      );

      expect(result.candidates, isNotEmpty);
      expect(result.eligibleCandidates, isNotEmpty);
      expect(result.candidates.first.isEligible, isTrue);
      expect(result.candidates.first.eligibility.eligible, isTrue);
    });
  });
}

ClothingItem _item(
  int id,
  ClothingCategory category, {
  int colorValue = 0xff657d9d,
  List<String> styles = const ['casual'],
  List<Season> seasons = const [Season.spring],
}) => ClothingItem(
  id: id,
  name: 'Piece $id',
  category: category,
  color: 'Blue',
  colorValue: colorValue,
  seasons: seasons,
  styles: styles,
  material: 'cotton',
  createdAt: DateTime(2026, 1, 1),
);
