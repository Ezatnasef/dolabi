import unittest

from recommendation_evaluation import binary_metrics, evaluate_rows, ranking_metrics


class RecommendationEvaluationTests(unittest.TestCase):
    def test_ranking_metrics_at_three(self):
        result = ranking_metrics([3, 0, 1, 0])
        self.assertAlmostEqual(result["precision_at_3"], 2 / 3)
        self.assertEqual(result["recall_at_3"], 1.0)
        self.assertEqual(result["hit_rate_at_3"], 1.0)
        self.assertAlmostEqual(result["mrr"], 1.0)
        self.assertGreater(result["ndcg_at_3"], 0)

    def test_empty_ranking_is_missing_not_zero(self):
        result = ranking_metrics([])
        self.assertIsNone(result["precision_at_3"])
        self.assertIsNone(result["recall_at_3"])
        self.assertIsNone(result["ndcg_at_3"])

    def test_binary_metrics_reject_length_mismatch(self):
        with self.assertRaises(ValueError):
            binary_metrics([True], [True, False])

    def test_empty_unlabeled_dataset_is_blocked(self):
        result = evaluate_rows(
            [{"split": "test", "human_relevance": None, "score": None}]
        )
        self.assertEqual(result["status"], "blocked_missing_human_labels_or_scores")
        self.assertIsNone(result["ranking"]["precision_at_3"])

    def test_compatibility_threshold_requires_validation_calibration(self):
        rows = [
            {
                "split": "test",
                "query_id": "q",
                "candidate_id": "c1",
                "score": 1.0,
                "human_relevance": 3,
                "human_compatible": "true",
                "compatibility_score": 0.9,
                "occasion": "casual",
                "weather": "mild",
            }
        ]
        result = evaluate_rows(rows)
        self.assertIsNone(result["outfit_compatibility"]["accuracy"])


if __name__ == "__main__":
    unittest.main()
