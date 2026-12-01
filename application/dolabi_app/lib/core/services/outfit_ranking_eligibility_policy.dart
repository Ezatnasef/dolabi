import 'outfit_compatibility_scorer.dart';

enum OutfitEvidenceClassification { direct, proxy, unavailable }

class OutfitRankingEligibilityPolicyConfig {
  const OutfitRankingEligibilityPolicyConfig({
    this.minimumEvidenceCoveragePercent = 50.0,
    this.requireDirectEvidence = true,
  }) : assert(minimumEvidenceCoveragePercent >= 0 && minimumEvidenceCoveragePercent <= 100),
       assert(requireDirectEvidence == true || requireDirectEvidence == false);

  final double minimumEvidenceCoveragePercent;
  final bool requireDirectEvidence;
}

class OutfitRankingEligibilityDecision {
  OutfitRankingEligibilityDecision({
    required this.eligible,
    required this.reason,
    required this.totalEvidenceCoverage,
    required this.directEvidenceCoverage,
    required this.proxyEvidenceContribution,
    required this.policyVersion,
    required Map<OutfitCompatibilityComponent, OutfitEvidenceClassification>
        componentClassifications,
    required List<String> missingEvidenceWarnings,
  }) : componentClassifications = Map.unmodifiable(componentClassifications),
       missingEvidenceWarnings = List.unmodifiable(missingEvidenceWarnings);

  final bool eligible;
  final String reason;
  final double totalEvidenceCoverage;
  final double directEvidenceCoverage;
  final double proxyEvidenceContribution;
  final String policyVersion;
  final Map<OutfitCompatibilityComponent, OutfitEvidenceClassification>
    componentClassifications;
  final List<String> missingEvidenceWarnings;
}

class OutfitRankingEligibilityPolicy {
  const OutfitRankingEligibilityPolicy({
    this.config = const OutfitRankingEligibilityPolicyConfig(),
  });

  final OutfitRankingEligibilityPolicyConfig config;

  static const policyVersion = 'eligibility_v1';

  OutfitRankingEligibilityDecision evaluate(OutfitCompatibilityResult result) {
    final componentClassifications =
        <OutfitCompatibilityComponent, OutfitEvidenceClassification>{};
    var directEvidenceWeight = 0.0;
    var proxyEvidenceWeight = 0.0;
    final warnings = <String>[];

    for (final component in OutfitCompatibilityComponent.values) {
      final componentResult = result.components[component];
      if (componentResult == null) {
        componentClassifications[component] = OutfitEvidenceClassification.unavailable;
        continue;
      }

      switch (componentResult.status) {
        case CompatibilityEvidenceStatus.unavailable:
          componentClassifications[component] = OutfitEvidenceClassification.unavailable;
          if (componentResult.missingDataNotes.isNotEmpty) {
            warnings.addAll(componentResult.missingDataNotes);
          }
          break;
        case CompatibilityEvidenceStatus.proxy:
          componentClassifications[component] = OutfitEvidenceClassification.proxy;
          proxyEvidenceWeight += componentResult.weight;
          break;
        case CompatibilityEvidenceStatus.available:
          componentClassifications[component] = OutfitEvidenceClassification.direct;
          directEvidenceWeight += componentResult.weight;
          break;
      }
    }

    final totalEvidenceCoverage = result.evidenceCoveragePercent;
    final directCoverage = directEvidenceWeight / OutfitCompatibilityScorer.totalSemanticWeight * 100;
    final proxyCoverage = proxyEvidenceWeight / OutfitCompatibilityScorer.totalSemanticWeight * 100;
    final onlyProxyEvidence = directEvidenceWeight == 0 && proxyEvidenceWeight > 0;
    final coverageBelowThreshold = totalEvidenceCoverage < config.minimumEvidenceCoveragePercent;

    final eligible =
        result.score != null &&
        !coverageBelowThreshold &&
        !onlyProxyEvidence &&
        (config.requireDirectEvidence ? directEvidenceWeight > 0 : true);

    final reason = eligible
        ? 'Candidate has sufficient direct evidence and coverage.'
        : _reason(
            totalCoverage: totalEvidenceCoverage,
            directCoverage: directCoverage,
            proxyCoverage: proxyCoverage,
            onlyProxyEvidence: onlyProxyEvidence,
            threshold: config.minimumEvidenceCoveragePercent,
            scoreNull: result.score == null,
          );

    return OutfitRankingEligibilityDecision(
      eligible: eligible,
      reason: reason,
      totalEvidenceCoverage: totalEvidenceCoverage,
      directEvidenceCoverage: directCoverage,
      proxyEvidenceContribution: proxyCoverage,
      policyVersion: policyVersion,
      componentClassifications: componentClassifications,
      missingEvidenceWarnings: warnings,
    );
  }

  String _reason({
    required double totalCoverage,
    required double directCoverage,
    required double proxyCoverage,
    required bool onlyProxyEvidence,
    required double threshold,
    required bool scoreNull,
  }) {
    if (scoreNull) {
      return 'No compatibility score was produced; insufficient evidence.';
    }
    if (onlyProxyEvidence) {
      return 'Proxy evidence alone is insufficient; at least one direct semantic component is required.';
    }
    if (directCoverage <= 0) {
      return 'No meaningful direct semantic evidence is available.';
    }
    if (totalCoverage < threshold) {
      return 'Evidence coverage ${totalCoverage.toStringAsFixed(1)}% is below the minimum ${threshold.toStringAsFixed(1)}%.';
    }
    return 'Candidate is ineligible for compatibility-based ranking.';
  }
}
