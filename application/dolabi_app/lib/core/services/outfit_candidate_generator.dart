import '../../features/outfits/domain/recommendation_rules.dart';
import '../../shared/models/models.dart';
import 'outfit_compatibility_scorer.dart';
import 'outfit_ranking_eligibility_policy.dart';

class OutfitCandidateGeneratorConfig {
  OutfitCandidateGeneratorConfig({
    this.defaultPoolLimit = 6,
    Map<ClothingCategory, int> poolLimits = const {},
    this.beamWidth = 48,
    this.maxCandidates = 12,
    this.maxJaccardOverlap = 0.8,
  }) : poolLimits = Map.unmodifiable(poolLimits) {
    if (defaultPoolLimit < 0 || poolLimits.values.any((limit) => limit < 0)) {
      throw ArgumentError('Category pool limits cannot be negative.');
    }
    if (beamWidth < 1) {
      throw ArgumentError.value(beamWidth, 'beamWidth', 'must be positive');
    }
    if (maxCandidates < 1 || maxCandidates > beamWidth) {
      throw ArgumentError.value(
        maxCandidates,
        'maxCandidates',
        'must be positive and no greater than beamWidth',
      );
    }
    if (!maxJaccardOverlap.isFinite ||
        maxJaccardOverlap < 0 ||
        maxJaccardOverlap > 1) {
      throw ArgumentError.value(
        maxJaccardOverlap,
        'maxJaccardOverlap',
        'must be between 0 and 1',
      );
    }
  }

  final int defaultPoolLimit;
  final Map<ClothingCategory, int> poolLimits;
  final int beamWidth;
  final int maxCandidates;
  final double maxJaccardOverlap;

  int poolLimitFor(ClothingCategory category) =>
      poolLimits[category] ?? defaultPoolLimit;
}

class OutfitCandidateRanking {
  const OutfitCandidateRanking({
    required this.rank,
    required this.compatibilityScore,
    required this.evidenceCoveragePercent,
    required this.novelty,
  });

  final int rank;
  final double? compatibilityScore;
  final double evidenceCoveragePercent;

  /// One minus the greatest Jaccard overlap with candidates ranked before it.
  final double novelty;
}

class OutfitCandidate {
  OutfitCandidate({
    required List<ClothingItem> items,
    required this.compatibility,
    required this.signature,
    required this.ranking,
    required this.eligibility,
    required List<String> uncertaintyNotes,
  }) : items = List.unmodifiable(items),
       uncertaintyNotes = List.unmodifiable(uncertaintyNotes);

  final List<ClothingItem> items;
  final OutfitCompatibilityResult compatibility;
  final String signature;
  final OutfitCandidateRanking ranking;
  final OutfitRankingEligibilityDecision eligibility;
  final List<String> uncertaintyNotes;

  List<int> get itemIds => items.map((item) => item.id).toList(growable: false);

  bool get isEligible => eligibility.eligible;
}

class OutfitCandidateGenerationStats {
  OutfitCandidateGenerationStats({
    required this.inputItemCount,
    required this.excludedLaundryCount,
    required this.excludedInvalidIdCount,
    required this.excludedDuplicateIdCount,
    required this.excludedPreviouslyShownCount,
    required this.baseCandidateCount,
    required this.scoredCandidateCount,
    required this.beamPrunedCandidateCount,
    required this.completedCandidateCount,
    required this.beamWidth,
    required this.maxCandidates,
    required this.maxJaccardOverlap,
    required Map<ClothingCategory, int> poolLimits,
    required Map<ClothingCategory, int> poolSizes,
    required Map<ClothingCategory, int> truncatedCounts,
  }) : poolLimits = Map.unmodifiable(poolLimits),
       poolSizes = Map.unmodifiable(poolSizes),
       truncatedCounts = Map.unmodifiable(truncatedCounts);

  final int inputItemCount;
  final int excludedLaundryCount;
  final int excludedInvalidIdCount;
  final int excludedDuplicateIdCount;
  final int excludedPreviouslyShownCount;
  final int baseCandidateCount;
  final int scoredCandidateCount;
  final int beamPrunedCandidateCount;
  final int completedCandidateCount;
  final int beamWidth;
  final int maxCandidates;
  final double maxJaccardOverlap;
  final Map<ClothingCategory, int> poolLimits;
  final Map<ClothingCategory, int> poolSizes;
  final Map<ClothingCategory, int> truncatedCounts;
}

class OutfitCandidateGenerationResult {
  OutfitCandidateGenerationResult({
    required List<OutfitCandidate> candidates,
    required this.stats,
    required List<String> exclusionNotes,
    List<OutfitCandidate>? eligibleCandidates,
    List<OutfitCandidate>? ineligibleCandidates,
    List<OutfitStructuralFallbackCandidate>? structuralFallbackCandidates,
  }) : candidates = List.unmodifiable(candidates),
       eligibleCandidates = List.unmodifiable(eligibleCandidates ?? const []),
       ineligibleCandidates = List.unmodifiable(
         ineligibleCandidates ?? const [],
       ),
       structuralFallbackCandidates = List.unmodifiable(
         structuralFallbackCandidates ?? const [],
       ),
       exclusionNotes = List.unmodifiable(exclusionNotes);

  /// Compatibility evaluations, including ineligible diagnostic candidates.
  final List<OutfitCandidate> candidates;
  final List<OutfitCandidate> eligibleCandidates;
  final List<OutfitCandidate> ineligibleCandidates;
  final List<OutfitStructuralFallbackCandidate> structuralFallbackCandidates;
  final OutfitCandidateGenerationStats stats;
  final List<String> exclusionNotes;
}

class OutfitStructuralFallbackCandidate {
  OutfitStructuralFallbackCandidate({
    required List<ClothingItem> items,
    required this.signature,
  }) : items = List.unmodifiable(items);

  final List<ClothingItem> items;
  final String signature;

  List<int> get itemIds => items.map((item) => item.id).toList(growable: false);
}

/// Generates candidates in a deterministic bounded beam, detached from
/// production recommendation providers.
///
/// Defaults cap each category pool at 6, the beam at 48, and returned results
/// at 12. The initial base count is bounded by
/// `dressPool + topPool * bottomPool`; optional expansion scores at most
/// `beamWidth * sum(optionalPoolLimits)` additional candidates. The four
/// optional categories are expanded one at a time. Pool truncation, beam
/// pruning, and history exclusions are reported in the result.
class OutfitCandidateGenerator {
  OutfitCandidateGenerator({
    this.scorer = const OutfitCompatibilityScorer(),
    OutfitCandidateGeneratorConfig? config,
  }) : config = config ?? OutfitCandidateGeneratorConfig();

  static const optionalCategories = [
    ClothingCategory.shoes,
    ClothingCategory.outerwear,
    ClothingCategory.bags,
    ClothingCategory.accessories,
  ];

  static const _allCategories = ClothingCategory.values;

  final OutfitCompatibilityScorer scorer;
  final OutfitCandidateGeneratorConfig config;

  OutfitCandidateGenerationResult generate({
    required List<ClothingItem> items,
    List<String> stylePreferences = const [],
    WeatherInfo? weather,
    Season? season,
    Occasion? occasion,
    bool weatherIsCurrent = false,
    Set<String> previouslyShownSignatures = const {},
  }) {
    if (weather != null && season != null) {
      throw ArgumentError(
        'Provide either weather or season context, not both.',
      );
    }
    if (weatherIsCurrent && weather == null) {
      throw ArgumentError('weatherIsCurrent requires a weather context.');
    }

    final exclusionNotes = <String>[];
    var excludedLaundryCount = 0;
    var excludedInvalidIdCount = 0;
    var excludedDuplicateIdCount = 0;

    final available = <ClothingItem>[];
    for (final item in items) {
      if (!item.isAvailable) {
        excludedLaundryCount++;
      } else if (item.id <= 0) {
        excludedInvalidIdCount++;
      } else {
        available.add(item);
      }
    }

    final itemsById = <int, List<ClothingItem>>{};
    for (final item in available) {
      itemsById.putIfAbsent(item.id, () => []).add(item);
    }
    final ambiguousIds = itemsById.entries
        .where((entry) => entry.value.length > 1)
        .map((entry) => entry.key)
        .toSet();
    excludedDuplicateIdCount = ambiguousIds.fold<int>(
      0,
      (count, id) => count + itemsById[id]!.length,
    );
    final uniqueAvailable = available
        .where((item) => !ambiguousIds.contains(item.id))
        .toList(growable: false);

    final rankingStyles = <String>{
      ...stylePreferences.map((style) => style.trim().toLowerCase()),
      if (occasion != null) ...RecommendationRules.stylesFor(occasion),
      if (weather != null && weatherIsCurrent)
        ...RecommendationRules.weatherStylesFor(weather),
    };
    final rankingSeasons = season != null
        ? {season}
        : weather != null && weatherIsCurrent
        ? RecommendationRules.seasonsFor(weather)
        : const <Season>{};

    final poolLimits = <ClothingCategory, int>{};
    final poolSizes = <ClothingCategory, int>{};
    final truncatedCounts = <ClothingCategory, int>{};
    final pools = <ClothingCategory, List<ClothingItem>>{};
    for (final category in _allCategories) {
      final categoryItems = uniqueAvailable
          .where((item) => item.category == category)
          .toList();
      categoryItems.sort(
        (left, right) =>
            _compareItems(left, right, rankingSeasons, rankingStyles),
      );
      final limit = config.poolLimitFor(category);
      final selected = categoryItems.take(limit).toList(growable: false);
      poolLimits[category] = limit;
      poolSizes[category] = selected.length;
      truncatedCounts[category] = categoryItems.length - selected.length;
      pools[category] = selected;
    }

    var scoredCandidateCount = 0;
    var beamPrunedCandidateCount = 0;
    _ScoredCandidate scoreCandidate(List<ClothingItem> candidateItems) {
      final ordered = [...candidateItems]
        ..sort((left, right) => left.id.compareTo(right.id));
      final scored = _ScoredCandidate(
        items: List.unmodifiable(ordered),
        signature: _signature(ordered),
        compatibility: scorer.score(
          items: ordered,
          stylePreferences: stylePreferences,
          weather: weather,
          season: season,
          occasion: occasion,
          weatherIsCurrent: weatherIsCurrent,
        ),
      );
      scoredCandidateCount++;
      return scored;
    }

    final bases = <_ScoredCandidate>[];
    for (final dress in pools[ClothingCategory.dresses]!) {
      bases.add(scoreCandidate([dress]));
    }
    for (final top in pools[ClothingCategory.tops]!) {
      for (final bottom in pools[ClothingCategory.bottoms]!) {
        bases.add(scoreCandidate([top, bottom]));
      }
    }
    final baseCandidateCount = bases.length;
    var beam = _selectDiverse(
      bases,
      limit: config.beamWidth,
      maxJaccardOverlap: config.maxJaccardOverlap,
    );
    beamPrunedCandidateCount += bases.length - beam.length;

    for (final category in optionalCategories) {
      final expanded = <_ScoredCandidate>[...beam];
      final categoryPool = pools[category]!;
      for (final candidate in beam) {
        for (final optionalItem in categoryPool) {
          if (candidate.items.any((item) => item.id == optionalItem.id)) {
            continue;
          }
          expanded.add(scoreCandidate([...candidate.items, optionalItem]));
        }
      }
      final nextBeam = _selectDiverse(
        expanded,
        limit: config.beamWidth,
        maxJaccardOverlap: config.maxJaccardOverlap,
      );
      beamPrunedCandidateCount += expanded.length - nextBeam.length;
      beam = nextBeam;
    }

    final completedCandidateCount = beam.length;
    final previouslyShown = previouslyShownSignatures
        .map((signature) => signature.trim())
        .where((signature) => signature.isNotEmpty)
        .toSet();
    final freshBeam = beam
        .where((candidate) => !previouslyShown.contains(candidate.signature))
        .toList(growable: false);
    final excludedPreviouslyShownCount = beam.length - freshBeam.length;
    final eligibilityPolicy = OutfitRankingEligibilityPolicy();
    final eligibleBeam = freshBeam
        .where(
          (candidate) =>
              eligibilityPolicy.evaluate(candidate.compatibility).eligible,
        )
        .toList(growable: false);
    final ineligibleBeam = freshBeam
        .where(
          (candidate) =>
              !eligibilityPolicy.evaluate(candidate.compatibility).eligible,
        )
        .toList(growable: false);
    final eligibleSelection = _selectDiverse(
      eligibleBeam,
      limit: config.maxCandidates,
      maxJaccardOverlap: config.maxJaccardOverlap,
    );
    final ineligibleSelection = _selectDiverse(
      ineligibleBeam,
      limit: config.maxCandidates - eligibleSelection.length,
      maxJaccardOverlap: config.maxJaccardOverlap,
    );
    final orderedSelection = [...eligibleSelection, ...ineligibleSelection];
    final structuralFallbackCandidates = eligibleSelection.isEmpty
        ? _selectStructuralFallback(freshBeam)
        : const <OutfitStructuralFallbackCandidate>[];

    if (excludedLaundryCount > 0) {
      exclusionNotes.add('$excludedLaundryCount laundry items were excluded.');
    }
    if (excludedInvalidIdCount > 0) {
      exclusionNotes.add(
        '$excludedInvalidIdCount items with non-positive IDs were excluded.',
      );
    }
    if (excludedDuplicateIdCount > 0) {
      exclusionNotes.add(
        '$excludedDuplicateIdCount rows with ambiguous duplicate IDs were excluded.',
      );
    }
    for (final category in _allCategories) {
      final truncated = truncatedCounts[category]!;
      if (truncated > 0) {
        exclusionNotes.add(
          '$truncated ${category.name} items exceeded the configured pool limit.',
        );
      }
    }
    if (excludedPreviouslyShownCount > 0) {
      exclusionNotes.add(
        '$excludedPreviouslyShownCount exact previously shown candidates were excluded.',
      );
    }
    if (beamPrunedCandidateCount > 0) {
      exclusionNotes.add(
        '$beamPrunedCandidateCount candidates were pruned or deduplicated by the bounded beam and overlap policy.',
      );
    }
    if (baseCandidateCount == 0) {
      exclusionNotes.add(
        'No valid dress or top-and-bottom base could be formed from the capped category pools.',
      );
    }

    final candidateList = <OutfitCandidate>[];
    final eligibleCandidates = <OutfitCandidate>[];
    final ineligibleCandidates = <OutfitCandidate>[];
    for (var index = 0; index < orderedSelection.length; index++) {
      final publicCandidate = _publicCandidate(
        orderedSelection[index],
        rank: index + 1,
        previous: orderedSelection.take(index),
      );
      candidateList.add(publicCandidate);
      if (publicCandidate.isEligible) {
        eligibleCandidates.add(publicCandidate);
      } else {
        ineligibleCandidates.add(publicCandidate);
      }
    }

    return OutfitCandidateGenerationResult(
      candidates: candidateList,
      eligibleCandidates: eligibleCandidates,
      ineligibleCandidates: ineligibleCandidates,
      structuralFallbackCandidates: structuralFallbackCandidates,
      exclusionNotes: exclusionNotes,
      stats: OutfitCandidateGenerationStats(
        inputItemCount: items.length,
        excludedLaundryCount: excludedLaundryCount,
        excludedInvalidIdCount: excludedInvalidIdCount,
        excludedDuplicateIdCount: excludedDuplicateIdCount,
        excludedPreviouslyShownCount: excludedPreviouslyShownCount,
        baseCandidateCount: baseCandidateCount,
        scoredCandidateCount: scoredCandidateCount,
        beamPrunedCandidateCount: beamPrunedCandidateCount,
        completedCandidateCount: completedCandidateCount,
        beamWidth: config.beamWidth,
        maxCandidates: config.maxCandidates,
        maxJaccardOverlap: config.maxJaccardOverlap,
        poolLimits: poolLimits,
        poolSizes: poolSizes,
        truncatedCounts: truncatedCounts,
      ),
    );
  }

  List<OutfitStructuralFallbackCandidate> _selectStructuralFallback(
    Iterable<_ScoredCandidate> candidates,
  ) {
    final remaining = candidates.toList()
      ..sort((left, right) => left.signature.compareTo(right.signature));
    final selected = <_ScoredCandidate>[];
    while (selected.length < config.maxCandidates && remaining.isNotEmpty) {
      final nextIndex = remaining.indexWhere((candidate) {
        return selected.every(
          (previous) =>
              _jaccard(candidate.itemIds.toSet(), previous.itemIds.toSet()) <=
              config.maxJaccardOverlap,
        );
      });
      if (nextIndex < 0) break;
      selected.add(remaining.removeAt(nextIndex));
    }

    return List.unmodifiable(
      selected.map(
        (candidate) => OutfitStructuralFallbackCandidate(
          items: candidate.items,
          signature: candidate.signature,
        ),
      ),
    );
  }

  OutfitCandidate _publicCandidate(
    _ScoredCandidate candidate, {
    required int rank,
    required Iterable<_ScoredCandidate> previous,
  }) {
    final previousItems = previous
        .map((entry) => entry.itemIds.toSet())
        .toList();
    final greatestOverlap = previousItems.isEmpty
        ? 0.0
        : previousItems
              .map((ids) => _jaccard(candidate.itemIds.toSet(), ids))
              .reduce((left, right) => left > right ? left : right);
    final uncertaintyNotes = <String>{};
    for (final component in candidate.compatibility.components.values) {
      if (component.status == CompatibilityEvidenceStatus.unavailable) {
        uncertaintyNotes.addAll(component.missingDataNotes);
      } else if (component.status == CompatibilityEvidenceStatus.proxy) {
        uncertaintyNotes.add(component.explanation);
        uncertaintyNotes.addAll(component.missingDataNotes);
      } else {
        uncertaintyNotes.addAll(component.missingDataNotes);
      }
    }

    final eligibility = OutfitRankingEligibilityPolicy().evaluate(
      candidate.compatibility,
    );

    return OutfitCandidate(
      items: candidate.items,
      compatibility: candidate.compatibility,
      signature: candidate.signature,
      ranking: OutfitCandidateRanking(
        rank: rank,
        compatibilityScore: candidate.compatibility.score,
        evidenceCoveragePercent:
            candidate.compatibility.evidenceCoveragePercent,
        novelty: 1 - greatestOverlap,
      ),
      eligibility: eligibility,
      uncertaintyNotes: uncertaintyNotes.toList()..sort(),
    );
  }

  List<_ScoredCandidate> _selectDiverse(
    Iterable<_ScoredCandidate> candidates, {
    required int limit,
    required double maxJaccardOverlap,
  }) {
    final uniqueBySignature = <String, _ScoredCandidate>{};
    for (final candidate in candidates) {
      uniqueBySignature.putIfAbsent(candidate.signature, () => candidate);
    }
    final remaining = uniqueBySignature.values.toList();
    final selected = <_ScoredCandidate>[];
    while (selected.length < limit && remaining.isNotEmpty) {
      final eligible = remaining.where((candidate) {
        return selected.every(
          (previous) =>
              _jaccard(candidate.itemIds.toSet(), previous.itemIds.toSet()) <=
              maxJaccardOverlap,
        );
      }).toList();
      if (eligible.isEmpty) break;
      eligible.sort((left, right) {
        final scoreComparison = _compareCompatibility(left, right);
        if (scoreComparison != 0) return scoreComparison;
        final coverageComparison = right.compatibility.evidenceCoveragePercent
            .compareTo(left.compatibility.evidenceCoveragePercent);
        if (coverageComparison != 0) return coverageComparison;
        final leftNovelty = _novelty(left, selected);
        final rightNovelty = _novelty(right, selected);
        final noveltyComparison = rightNovelty.compareTo(leftNovelty);
        if (noveltyComparison != 0) return noveltyComparison;
        return left.signature.compareTo(right.signature);
      });
      final next = eligible.first;
      selected.add(next);
      remaining.removeWhere(
        (candidate) => candidate.signature == next.signature,
      );
    }
    return selected;
  }

  static int _compareCompatibility(
    _ScoredCandidate left,
    _ScoredCandidate right,
  ) {
    final leftScore = left.compatibility.score;
    final rightScore = right.compatibility.score;
    if (leftScore != null && rightScore != null) {
      return rightScore.compareTo(leftScore);
    }
    if (leftScore != null) return -1;
    if (rightScore != null) return 1;
    return 0;
  }

  static double _novelty(
    _ScoredCandidate candidate,
    List<_ScoredCandidate> selected,
  ) {
    if (selected.isEmpty) return 1;
    final ids = candidate.itemIds.toSet();
    var greatestOverlap = 0.0;
    for (final previous in selected) {
      final overlap = _jaccard(ids, previous.itemIds.toSet());
      if (overlap > greatestOverlap) greatestOverlap = overlap;
    }
    return 1 - greatestOverlap;
  }

  static int _compareItems(
    ClothingItem left,
    ClothingItem right,
    Set<Season> seasons,
    Set<String> styles,
  ) {
    int coarseScore(ClothingItem item) {
      var value = 0;
      if (seasons.isNotEmpty && item.seasons.any(seasons.contains)) value += 4;
      if (item.styles.any((style) => styles.contains(style.toLowerCase()))) {
        value += 3;
      }
      if (item.isFavorite) value += 2;
      if (item.timesWorn == 0) value += 1;
      return value;
    }

    final scoreComparison = coarseScore(right).compareTo(coarseScore(left));
    if (scoreComparison != 0) return scoreComparison;
    final wearComparison = left.timesWorn.compareTo(right.timesWorn);
    if (wearComparison != 0) return wearComparison;
    final favoriteComparison = (right.isFavorite ? 1 : 0).compareTo(
      left.isFavorite ? 1 : 0,
    );
    if (favoriteComparison != 0) return favoriteComparison;
    return left.id.compareTo(right.id);
  }

  static String _signature(Iterable<ClothingItem> items) =>
      (items.map((item) => item.id).toList()..sort()).join(',');

  static double _jaccard(Set<int> left, Set<int> right) {
    final unionSize = left.union(right).length;
    if (unionSize == 0) return 1;
    return left.intersection(right).length / unionSize;
  }
}

class _ScoredCandidate {
  const _ScoredCandidate({
    required this.items,
    required this.signature,
    required this.compatibility,
  });

  final List<ClothingItem> items;
  final String signature;
  final OutfitCompatibilityResult compatibility;

  List<int> get itemIds => items.map((item) => item.id).toList(growable: false);
}
