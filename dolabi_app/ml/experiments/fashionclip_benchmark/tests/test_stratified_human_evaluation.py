from __future__ import annotations

import json
import sys
import tempfile
import unittest
from collections import Counter
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from config import LABELS
from prepare_stratified_human_evaluation import (
    JUDGMENT_LABELS,
    METHODS,
    REVIEW_FIELDS,
    _build_review_data,
    _render_reviewer_html,
)
from score_stratified_human_evaluation import (
    calculate_metrics,
    query_metrics,
    validate_submission,
)


def fixture_benchmark() -> tuple[dict[str, Any], list[dict[str, Any]]]:
    records: list[dict[str, Any]] = []
    examples: list[dict[str, Any]] = []
    for category in LABELS:
        for query_number in range(11):
            query_id = f"{category}/query-{query_number}.jpg"
            records.append({
                "id": query_id,
                "path": f"C:\\dataset\\{query_id}",
                "label": category,
                "sha256": f"query-sha-{category}-{query_number}",
                "duplicate_group": f"query-group-{category}-{query_number}",
            })
            rankings: dict[str, list[dict[str, Any]]] = {}
            for method_index, method in enumerate(METHODS):
                results = []
                for rank in range(1, 6):
                    result_id = f"{category}/result-{query_number}-{method_index}-{rank}.jpg"
                    if not any(record["id"] == result_id for record in records):
                        records.append({
                            "id": result_id,
                            "path": f"C:\\dataset\\{result_id}",
                            "label": category,
                            "sha256": f"sha-{result_id}",
                            "duplicate_group": f"group-{result_id}",
                        })
                    result = {
                        "id": result_id,
                        "label": category,
                        "score": 0.9 - rank * 0.01,
                        "sha256": f"sha-{result_id}",
                        "duplicate_group": f"group-{result_id}",
                    }
                    if method == "diversity_mmr":
                        result["ranking_score"] = 0.7 - rank * 0.02
                    results.append(result)
                rankings[method] = results
            examples.append({
                "query_id": query_id,
                "query_label": category,
                "query_sha256": f"query-sha-{category}-{query_number}",
                "query_duplicate_group": f"query-group-{category}-{query_number}",
                "rankings": rankings,
                "category_metrics": {
                    method: {
                        "precision_at_5": 0.8,
                        "recall_at_5": 0.2,
                        "mrr": 0.9,
                    }
                    for method in METHODS
                },
            })
    benchmark = {
        "source_run": "C:\\package\\source-run",
        "image_to_image": {"examples": examples},
    }
    return benchmark, records


def completed_rows(
    rows: list[dict[str, str]],
    reviewer_id: str,
    *,
    alternating: bool = False,
) -> list[dict[str, str]]:
    result = []
    for index, row in enumerate(rows):
        complete = dict(row)
        complete["reviewer_id"] = reviewer_id
        complete["judgment"] = (
            "Relevant" if not alternating or index % 2 == 0 else "Not relevant"
        )
        complete["reviewer_comment"] = ""
        result.append(complete)
    return result


class StratifiedHumanEvaluationTests(unittest.TestCase):
    def test_sample_is_reproducible_balanced_and_preserves_top5_metadata(self) -> None:
        benchmark, audit = fixture_benchmark()
        manifest_a, rows_a, proxy_a = _build_review_data(benchmark, audit, seed=42)
        manifest_b, rows_b, proxy_b = _build_review_data(benchmark, audit, seed=42)
        self.assertEqual(
            [q["query_id"] for q in manifest_a["selected_queries"]],
            [q["query_id"] for q in manifest_b["selected_queries"]],
        )
        self.assertEqual(rows_a, rows_b)
        self.assertEqual(proxy_a, proxy_b)
        self.assertEqual(manifest_a["query_count"], 60)
        self.assertEqual(
            manifest_a["sampling"]["composition"],
            {category: 10 for category in LABELS},
        )
        counts = Counter(q["query_category"] for q in manifest_a["selected_queries"])
        self.assertEqual(counts, Counter({category: 10 for category in LABELS}))
        self.assertEqual(len(rows_a), manifest_a["judgments_required_per_reviewer"])
        query = manifest_a["selected_queries"][0]
        self.assertEqual(
            {method: len(results) for method, results in query["rankings"].items()},
            {method: 5 for method in METHODS},
        )
        self.assertIn("ranking_score", query["rankings"]["diversity_mmr"][0])
        row = rows_a[0]
        metadata = json.loads(row["source_result_metadata"])
        self.assertIn("sha256", next(iter(metadata.values())))
        self.assertEqual(json.loads(row["ranking_positions"]).keys(), metadata.keys())
        self.assertIn("result_duplicate_group", row)
        self.assertEqual(proxy_a["status"], "category_proxy_only_not_human_relevance")

    def test_reviewers_receive_same_blanks_but_separate_interfaces(self) -> None:
        benchmark, audit = fixture_benchmark()
        manifest, rows, _ = _build_review_data(benchmark, audit, seed=42)
        reviewer_1 = [{**row, "reviewer_id": "reviewer_1"} for row in rows]
        reviewer_2 = [{**row, "reviewer_id": "reviewer_2"} for row in rows]
        for row_1, row_2 in zip(reviewer_1, reviewer_2):
            self.assertEqual(
                {key: value for key, value in row_1.items() if key != "reviewer_id"},
                {key: value for key, value in row_2.items() if key != "reviewer_id"},
            )
            self.assertEqual(row_1["judgment"], "")
            self.assertEqual(row_2["judgment"], "")
        with tempfile.NamedTemporaryFile(suffix=".jpg") as image_file:
            for row in reviewer_1 + reviewer_2:
                row["query_image_path"] = image_file.name
                row["result_image_path"] = image_file.name
            queries = [
                {**query, "query_image_path": image_file.name}
                for query in manifest["selected_queries"]
            ]
            page_1 = _render_reviewer_html(
                "reviewer_1", reviewer_1, queries, "fixture"
            )
            page_2 = _render_reviewer_html(
                "reviewer_2", reviewer_2, queries, "fixture"
            )
        self.assertIn("reviewer_1", page_1)
        self.assertNotIn("reviewer_2", page_1)
        self.assertIn("reviewer_2", page_2)
        self.assertNotIn("reviewer_1", page_2)
        self.assertIn("Open all queries", page_1)
        self.assertIn("Download completed CSV", page_2)
        self.assertEqual(len(REVIEW_FIELDS), len(set(REVIEW_FIELDS)))

    def test_validation_rejects_missing_duplicate_wrong_reviewer_and_invalid_label(self) -> None:
        benchmark, audit = fixture_benchmark()
        manifest, rows, _ = _build_review_data(benchmark, audit, seed=42)
        expected = manifest["records"]
        valid = completed_rows(rows, "reviewer_1")
        self.assertTrue(validate_submission(expected, valid, "reviewer_1")["valid"])

        missing = valid[:-1]
        missing_result = validate_submission(expected, missing, "reviewer_1")
        self.assertFalse(missing_result["valid"])
        self.assertTrue(missing_result["errors"]["missing_rows"])

        duplicate = valid + [valid[0]]
        duplicate_result = validate_submission(expected, duplicate, "reviewer_1")
        self.assertTrue(duplicate_result["errors"]["duplicate_rows"])

        invalid = [dict(row) for row in valid]
        invalid[0]["judgment"] = "Irrelevant"
        self.assertTrue(
            validate_submission(expected, invalid, "reviewer_1")["errors"]["invalid_labels"]
        )

        wrong_reviewer = [dict(row) for row in valid]
        wrong_reviewer[0]["reviewer_id"] = "reviewer_2"
        self.assertTrue(
            validate_submission(expected, wrong_reviewer, "reviewer_1")["errors"]["wrong_reviewer_ids"]
        )

        tampered = [dict(row) for row in valid]
        tampered[0]["result_id"] = "unknown/result.jpg"
        self.assertTrue(
            validate_submission(expected, tampered, "reviewer_1")[
                "errors"
            ]["unknown_or_misassociated_rows"]
        )

    def test_metric_definitions_and_recall_omission(self) -> None:
        benchmark, audit = fixture_benchmark()
        manifest, rows, _ = _build_review_data(benchmark, audit, seed=42)
        query_id = manifest["selected_queries"][0]["query_id"]
        query_rows = [dict(row) for row in rows if row["query_id"] == query_id]
        for row in query_rows:
            row["judgment"] = (
                "Highly relevant"
                if json.loads(row["ranking_positions"]).get("cosine") == 1
                else "Not relevant"
            )
        metrics = query_metrics(query_rows)
        self.assertEqual(metrics["cosine"]["precision_at_5"], 0.2)
        self.assertEqual(metrics["cosine"]["mrr_at_5"], 1.0)
        self.assertGreater(metrics["cosine"]["ndcg_at_5"], 0)
        self.assertEqual(set(metrics), set(METHODS))
        self.assertEqual(set(JUDGMENT_LABELS), set((
            "Highly relevant", "Relevant", "Partially relevant", "Not relevant"
        )))

    def test_query_stratified_bootstrap_is_reproducible_and_recall_unavailable(self) -> None:
        benchmark, audit = fixture_benchmark()
        manifest, rows, _ = _build_review_data(benchmark, audit, seed=42)
        reviewer_rows = {
            "reviewer_1": completed_rows(rows, "reviewer_1"),
            "reviewer_2": completed_rows(rows, "reviewer_2", alternating=True),
        }
        metrics_a, comparisons_a = calculate_metrics(
            manifest, reviewer_rows, seed=7, replicates=100
        )
        metrics_b, comparisons_b = calculate_metrics(
            manifest, reviewer_rows, seed=7, replicates=100
        )
        self.assertEqual(metrics_a, metrics_b)
        self.assertEqual(comparisons_a, comparisons_b)
        for method in METHODS:
            self.assertIsNone(metrics_a["methods"][method]["recall_at_5"]["estimate"])
            self.assertEqual(
                set(metrics_a["methods"][method]["precision_at_5"]["ci95_query_stratified_bootstrap"]),
                {"low", "high"},
            )
        self.assertEqual(set(comparisons_a), {"deduplicated_cosine", "diversity_mmr"})


if __name__ == "__main__":
    unittest.main()
