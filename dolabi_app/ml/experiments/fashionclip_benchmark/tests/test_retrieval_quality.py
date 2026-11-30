from __future__ import annotations

import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from human_evaluation import build_review_rows, evaluate_review_rows, render_review_html
from retrieval import rank_gallery_variants


class RetrievalQualityTests(unittest.TestCase):
    def test_rankings_exclude_query_and_filter_exact_and_near_duplicates(self) -> None:
        gallery = [
            {"id": "copy", "label": "tops", "sha256": "same", "duplicate_group": "dupe"},
            {"id": "near", "label": "tops", "sha256": "near", "duplicate_group": "dupe"},
            {"id": "shoe", "label": "shoes", "sha256": "shoe", "duplicate_group": "shoe"},
            {"id": "query", "label": "tops", "sha256": "query", "duplicate_group": "query"},
        ]
        result = rank_gallery_variants(
            np.array([1.0, 0.0]),
            np.array([
                [1.0, 0.0],
                [0.98, 0.2],
                [0.7, 0.7],
                [0.99, 0.01],
            ]),
            gallery,
            query_record=gallery[-1],
            top_k=5,
        )
        self.assertNotIn("query", [item["id"] for item in result["cosine"]])
        self.assertEqual([item["id"] for item in result["deduplicated_cosine"]], ["copy", "shoe"])

    def test_mmr_can_trade_similarity_for_embedding_diversity(self) -> None:
        result = rank_gallery_variants(
            np.array([1.0, 0.0]),
            np.array([
                [1.0, 0.0],
                [0.995, 0.1],
                [0.7, 0.7141428],
            ]),
            [
                {"id": "best", "label": "tops"},
                {"id": "similar", "label": "tops"},
                {"id": "diverse", "label": "shoes"},
            ],
            top_k=3,
            diversity_lambda=0.4,
        )
        self.assertEqual(result["cosine"][1]["id"], "similar")
        self.assertEqual(result["diversity_mmr"][1]["id"], "diverse")
        self.assertAlmostEqual(result["diversity_mmr"][0]["score"], 1.0)
        self.assertIn("ranking_score", result["diversity_mmr"][0])

    def test_human_metrics_use_grades_and_withhold_recall_without_total(self) -> None:
        rows = [
            {
                "query_kind": "image",
                "query_id": "q",
                "query_category": "tops",
                "result_id": "a",
                "result_category": "tops",
                "sha256": "a",
                "duplicate_group": "a",
                "query_sha256": "q",
                "query_duplicate_group": "qgroup",
                "ranking_positions": '{"cosine": 1, "deduplicated_cosine": 1}',
                "judgment": "Relevant",
                "relevant_total": "2",
            },
            {
                "query_kind": "image",
                "query_id": "q",
                "query_category": "tops",
                "result_id": "b",
                "result_category": "bottoms",
                "sha256": "b",
                "duplicate_group": "b",
                "query_sha256": "q",
                "query_duplicate_group": "qgroup",
                "ranking_positions": '{"cosine": 2, "deduplicated_cosine": 2}',
                "judgment": "Irrelevant",
                "relevant_total": "2",
            },
        ]
        result = evaluate_review_rows(rows)
        cosine = result["image_to_image"]["methods"]["cosine"]
        self.assertEqual(result["status"], "partially_scored")
        self.assertAlmostEqual(cosine["precision_at_5"], 0.2)
        self.assertAlmostEqual(cosine["ndcg_at_5"], 1.0)
        self.assertAlmostEqual(cosine["mrr"], 1.0)
        self.assertAlmostEqual(cosine["recall_at_5"], 0.5)
        self.assertAlmostEqual(cosine["category_mismatch_rate"], 0.5)
        self.assertAlmostEqual(cosine["duplicate_retrieval_rate"], 0.0)

    def test_recall_is_unavailable_without_independent_relevant_total(self) -> None:
        result = evaluate_review_rows([{
            "query_kind": "text",
            "query_id": "prompt",
            "query_category": "tops",
            "result_id": "a",
            "result_category": "tops",
            "ranking_positions": '{"cosine": 1}',
            "judgment": "Highly relevant",
            "relevant_total": "",
        }])
        self.assertIsNone(result["text_to_image"]["methods"]["cosine"]["recall_at_5"])
        self.assertEqual(
            result["text_to_image"]["methods"]["cosine"]["recall_queries_with_valid_ground_truth"],
            0,
        )

    def test_review_template_deduplicates_result_judgments_across_methods(self) -> None:
        query = {"id": "query", "path": "query.jpg", "label": "tops", "sha256": "q", "duplicate_group": "q"}
        item = {"id": "result", "label": "tops", "score": 0.9}
        records = {
            "query": query,
            "result": {
                "id": "result",
                "path": "result.jpg",
                "label": "tops",
                "sha256": "r",
                "duplicate_group": "r",
            },
        }
        rows = build_review_rows(
            [{
                "query_id": "query",
                "rankings": {
                    "cosine": [item],
                    "deduplicated_cosine": [item],
                    "diversity_mmr": [item],
                },
            }],
            [],
            records,
            {},
        )
        self.assertEqual(len(rows), 1)
        self.assertEqual(
            rows[0]["ranking_positions"],
            '{"cosine": 1, "deduplicated_cosine": 1, "diversity_mmr": 1}',
        )
        self.assertEqual(rows[0]["judgment"], "")

    def test_visual_review_page_shows_images_and_judgment_choices(self) -> None:
        with tempfile.TemporaryDirectory(dir=ROOT) as temporary:
            root = Path(temporary)
            query_path = root / "query.png"
            result_path = root / "result.png"
            Image.new("RGB", (4, 4), "blue").save(query_path)
            Image.new("RGB", (4, 4), "red").save(result_path)
            rows = [{
                "query_kind": "image",
                "query_id": "q",
                "query_prompt": "q",
                "query_image_path": str(query_path),
                "query_category": "tops",
                "result_id": "r",
                "result_image_path": str(result_path),
                "result_category": "tops",
                "cosine_similarity": "0.91",
                "ranking_positions": '{"cosine": 1}',
                "sha256": "r",
                "duplicate_group": "r",
                "query_sha256": "q",
                "query_duplicate_group": "q",
                "judgment": "",
                "relevant_total": "",
            }]
            output = root / "review.html"
            render_review_html(rows, output)
            page = output.read_text(encoding="utf-8")
            self.assertIn("Download completed CSV", page)
            self.assertIn("Highly relevant", page)
            self.assertIn('option value="" selected', page)
            self.assertIn("Cosine similarity", page)
            self.assertIn(query_path.as_uri(), page)
            self.assertIn(result_path.as_uri(), page)


if __name__ == "__main__":
    unittest.main()
