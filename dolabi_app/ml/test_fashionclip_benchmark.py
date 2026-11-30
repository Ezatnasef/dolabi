import json
import tempfile
import unittest
from pathlib import Path

from fashionclip_benchmark import (
    aggregate_retrieval,
    compatibility_accuracy,
    load_manifest,
    precision_recall_ndcg,
)


class FashionClipBenchmarkTests(unittest.TestCase):
    def test_retrieval_metrics_use_top_three(self):
        metrics = precision_recall_ndcg(
            ["a", "wrong", "b", "c"],
            frozenset({"a", "b"}),
        )
        self.assertAlmostEqual(metrics["precision_at_3"], 2 / 3)
        self.assertAlmostEqual(metrics["recall_at_3"], 1.0)
        self.assertGreater(metrics["ndcg_at_3"], 0)

    def test_compatibility_requires_labels(self):
        result = compatibility_accuracy([0.9, 0.1], [True, False])
        self.assertEqual(result["pairs"], 2)
        self.assertEqual(result["accuracy"], 1.0)

    def test_manifest_rejects_duplicate_image_ids(self):
        data = {
            "images": [{"id": "same", "path": "a.jpg"}, {"id": "same", "path": "b.jpg"}],
            "queries": [],
            "pairs": [],
        }
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "manifest.json"
            path.write_text(json.dumps(data), encoding="utf-8")
            with self.assertRaises(ValueError):
                load_manifest(path)

    def test_aggregate_retrieval_reports_empty_without_queries(self):
        self.assertEqual(
            aggregate_retrieval({}, []),
            {"queries": 0, "precision_at_3": None, "recall_at_3": None, "ndcg_at_3": None},
        )


if __name__ == "__main__":
    unittest.main()
