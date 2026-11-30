from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from independent_review import METHODS, REVIEW_FIELDS, _merge_rankings
from score_independent_reviews import (
    GAINS,
    _query_method_metrics,
    calculate_method_metrics,
    reviewer_agreement,
    validate_reviewer_rows,
)


def fixture_rows(task: str, query_id: str) -> list[dict[str, str]]:
    rows = []
    judgments = [
        "Highly relevant",
        "Relevant",
        "Partially relevant",
        "Not relevant",
        "Not relevant",
        "Not relevant",
        "Not relevant",
        "Not relevant",
        "Not relevant",
        "Not relevant",
    ]
    for rank in range(1, 11):
        rows.append({
            "task": task,
            "query_id": query_id,
            "query_text": "text" if task == "text_to_image" else "",
            "query_image_path": "query.png" if task == "image_to_image" else "",
            "result_id": f"{query_id}-item-{rank}",
            "result_image_path": f"{rank}.png",
            "result_category": "tops",
            "ranking_positions": json.dumps({method: rank for method in METHODS}, sort_keys=True),
            "cosine_similarity": json.dumps({method: 1.0 - rank / 100 for method in METHODS}, sort_keys=True),
            "reviewer_id": "reviewer_1",
            "judgment": judgments[rank - 1],
            "reviewer_comment": "",
            "relevant_gallery_total": "4",
        })
    return rows


def manifest_rows(task: str, query_id: str) -> list[dict[str, str]]:
    rows = fixture_rows(task, query_id)
    for row in rows:
        row["reviewer_id"] = ""
        row["judgment"] = ""
        row["reviewer_comment"] = ""
        row["relevant_gallery_total"] = ""
    return rows


class IndependentReviewTests(unittest.TestCase):
    def test_exact_label_mapping_and_binary_relevance(self) -> None:
        self.assertEqual(GAINS, {
            "Highly relevant": 3,
            "Relevant": 2,
            "Partially relevant": 1,
            "Not relevant": 0,
        })

    def test_precision_mrr_ndcg_and_recall_metrics(self) -> None:
        rows = fixture_rows("image_to_image", "q")
        metrics = _query_method_metrics(rows, "cosine", 4)
        self.assertEqual(metrics["precision_at_1"], 1.0)
        precision_3 = metrics["precision_at_3"]
        precision_5 = metrics["precision_at_5"]
        recall_5 = metrics["recall_at_5"]
        self.assertIsNotNone(precision_3)
        self.assertIsNotNone(precision_5)
        self.assertIsNotNone(recall_5)
        if precision_3 is None or precision_5 is None or recall_5 is None:
            self.fail("Expected scored ranking metrics")
        self.assertAlmostEqual(precision_3, 2 / 3)
        self.assertAlmostEqual(precision_5, 2 / 5)
        self.assertEqual(metrics["mrr_at_10"], 1.0)
        self.assertEqual(metrics["ndcg_at_5"], 1.0)
        self.assertEqual(metrics["ndcg_at_10"], 1.0)
        self.assertEqual(recall_5, 0.5)

    def test_recall_is_unavailable_without_full_gallery_denominator(self) -> None:
        rows = fixture_rows("text_to_image", "q")
        metrics = _query_method_metrics(rows, "cosine", None)
        self.assertIsNone(metrics["recall_at_5"])

    def test_validation_detects_missing_duplicate_invalid_and_wrong_ids(self) -> None:
        expected = manifest_rows("image_to_image", "q")
        actual = fixture_rows("image_to_image", "q")
        actual[0]["judgment"] = ""
        actual[1]["judgment"] = "Somewhat relevant"
        actual[2]["reviewer_id"] = "reviewer_2"
        actual[3]["result_id"] = "unknown-image-id"
        actual.append(dict(actual[4]))
        result = validate_reviewer_rows(expected, actual, "reviewer_1")
        self.assertFalse(result["valid"])
        self.assertEqual(result["missing_judgment_count"], 1)
        self.assertEqual(result["invalid_label_count"], 1)
        self.assertEqual(result["duplicate_judgment_count"], 1)
        self.assertEqual(len(result["errors"]["wrong_reviewer_ids"]), 1)
        self.assertEqual(len(result["errors"]["unknown_result_ids"]), 1)
        self.assertGreater(len(result["errors"]["missing_rows"]), 0)

    def test_validation_detects_incorrect_query_result_association(self) -> None:
        expected = manifest_rows("image_to_image", "q")
        actual = fixture_rows("image_to_image", "q")
        actual[0]["query_id"] = "q-item-1"
        result = validate_reviewer_rows(expected, actual, "reviewer_1")
        self.assertEqual(len(result["errors"]["unknown_queries"]), 1)
        self.assertFalse(result["valid"])

    def test_reviewer_agreement_reports_without_adjudicating(self) -> None:
        expected = manifest_rows("text_to_image", "q")
        first = fixture_rows("text_to_image", "q")
        second = [dict(row) for row in first]
        second[0]["judgment"] = "Not relevant"
        agreement = reviewer_agreement(expected, first, second)["text_to_image"]
        self.assertEqual(agreement["judged_items"], 10)
        self.assertAlmostEqual(agreement["raw_four_level_agreement"], 0.9)
        self.assertEqual(agreement["disagreement_count"], 1)
        self.assertLess(agreement["cohen_kappa_binary"], 1.0)
        self.assertLess(
            agreement["cohen_kappa_quadratic_weighted_ordinal"],
            1.0,
        )

    def test_kappa_is_unavailable_for_constant_ratings(self) -> None:
        expected = manifest_rows("text_to_image", "q")
        first = fixture_rows("text_to_image", "q")
        second = [dict(row) for row in first]
        for rows in (first, second):
            for row in rows:
                row["judgment"] = "Relevant"
        agreement = reviewer_agreement(expected, first, second)["text_to_image"]
        self.assertEqual(agreement["raw_four_level_agreement"], 1.0)
        self.assertIsNone(agreement["cohen_kappa_binary"])
        self.assertIsNone(agreement["cohen_kappa_quadratic_weighted_ordinal"])

    def test_paired_bootstrap_is_reproducible(self) -> None:
        expected = (
            manifest_rows("image_to_image", "iq")
            + manifest_rows("text_to_image", "tq")
        )
        reviewer_1 = (
            fixture_rows("image_to_image", "iq")
            + fixture_rows("text_to_image", "tq")
        )
        reviewer_2 = [dict(row) for row in reviewer_1]
        for rows, reviewer in ((reviewer_1, "reviewer_1"), (reviewer_2, "reviewer_2")):
            for row in rows:
                row["reviewer_id"] = reviewer
        reviewer_2[0]["judgment"] = "Relevant"
        first = calculate_method_metrics(
            expected,
            {"reviewer_1": reviewer_1, "reviewer_2": reviewer_2},
            seed=17,
            replicates=100,
        )
        second = calculate_method_metrics(
            expected,
            {"reviewer_1": reviewer_1, "reviewer_2": reviewer_2},
            seed=17,
            replicates=100,
        )
        self.assertEqual(first, second)
        self.assertEqual(first[1]["image_to_image"]["seed"], 17)

    def test_review_schema_includes_reviewer_and_comment_fields(self) -> None:
        self.assertIn("reviewer_id", REVIEW_FIELDS)
        self.assertIn("reviewer_comment", REVIEW_FIELDS)
        self.assertIn("relevant_gallery_total", REVIEW_FIELDS)

    def test_merge_rankings_preserves_top10_positions_for_all_methods(self) -> None:
        records = {
            f"result-{index}": {
                "id": f"result-{index}",
                "path": f"{index}.jpg",
                "label": "tops",
            }
            for index in range(10)
        }
        rankings = {
            method: [
                {
                    "id": f"result-{index}",
                    "label": "tops",
                    "score": 0.9 - index / 100,
                }
                for index in range(10)
            ]
            for method in METHODS
        }
        rows = _merge_rankings(
            {
                "task": "image_to_image",
                "query_id": "query",
                "query_text": "",
                "query_image_path": "query.jpg",
            },
            rankings,
            records,
        )
        self.assertEqual(len(rows), 10)
        self.assertEqual(json.loads(rows[0]["ranking_positions"]), {
            "cosine": 1,
            "deduplicated_cosine": 1,
            "diversity_mmr": 1,
        })
        self.assertEqual(set(json.loads(rows[0]["cosine_similarity"])), set(METHODS))

    def test_merge_rankings_rejects_duplicate_ids_or_scores(self) -> None:
        records = {
            f"result-{index}": {
                "id": f"result-{index}",
                "path": f"{index}.jpg",
                "label": "tops",
            }
            for index in range(10)
        }
        rankings = {
            method: [
                {
                    "id": f"result-{index}",
                    "label": "tops",
                    "score": 0.9 - index / 100,
                }
                for index in range(10)
            ]
            for method in METHODS
        }
        rankings["cosine"][1]["id"] = rankings["cosine"][0]["id"]
        with self.assertRaisesRegex(ValueError, "duplicate result ids"):
            _merge_rankings(
                {
                    "task": "image_to_image",
                    "query_id": "query",
                    "query_text": "",
                    "query_image_path": "query.jpg",
                },
                rankings,
                records,
            )


if __name__ == "__main__":
    unittest.main()
