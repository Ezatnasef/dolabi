from __future__ import annotations

import json
import sys
import tempfile
import types
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from dataset_audit import audit_dataset
from embedding_generator import generate_or_load_embeddings
from evaluation import evaluate_image_retrieval, evaluate_text_retrieval, ranking_metrics
from model_loader import FashionClipEncoder, load_encoder
from retrieval import cosine_similarity, normalize_embeddings, rank_gallery


class FashionClipBenchmarkTests(unittest.TestCase):
    def test_embeddings_are_normalized_and_cosine_is_correct(self) -> None:
        result = normalize_embeddings(np.array([[3.0, 4.0]], dtype=np.float32))
        np.testing.assert_allclose(result, [[0.6, 0.8]])
        similarities = cosine_similarity(
            np.array([[1.0, 0.0], [0.0, 1.0]]),
            np.array([[1.0, 0.0]]),
        )
        np.testing.assert_allclose(similarities, [[1.0], [0.0]])

    def test_invalid_embedding_values_fail_explicitly(self) -> None:
        with self.assertRaises(ValueError):
            normalize_embeddings(np.array([[0.0, 0.0]], dtype=np.float32))
        with self.assertRaises(ValueError):
            normalize_embeddings(np.array([[float("nan"), 1.0]], dtype=np.float32))

    def test_ranking_excludes_query_and_orders_by_cosine(self) -> None:
        result = rank_gallery(
            np.array([1.0, 0.0]),
            np.array([[1.0, 0.0], [0.0, 1.0], [0.8, 0.2]]),
            ["self", "other", "near"],
            query_id="self",
            top_k=2,
        )
        self.assertEqual([row["id"] for row in result], ["near", "other"])
        self.assertTrue(all(row["id"] != "self" for row in result))

    def test_retrieval_metrics_include_recall_mrr_map(self) -> None:
        metrics = ranking_metrics(["tops", "dresses", "tops", "bottoms"], "tops", 2)
        self.assertAlmostEqual(metrics["precision_at_3"], 2 / 3)
        self.assertAlmostEqual(metrics["recall_at_3"], 1.0)
        self.assertAlmostEqual(metrics["mrr"], 1.0)
        self.assertAlmostEqual(metrics["average_precision"], (1 + 2 / 3) / 2)
        self.assertIsNone(ranking_metrics([], "tops", 0)["recall_at_1"])

    def test_image_retrieval_checks_split_and_excludes_duplicate_groups(self) -> None:
        records = [
            {"id": "q", "label": "tops", "partition": "query", "duplicate_group": "q"},
            {"id": "g1", "label": "tops", "partition": "gallery", "duplicate_group": "g1"},
            {"id": "g2", "label": "bottoms", "partition": "gallery", "duplicate_group": "g2"},
        ]
        result = evaluate_image_retrieval(
            records,
            np.array([[1, 0], [0.99, 0.01], [0, 1]], dtype=np.float32),
        )
        self.assertEqual(result["per_class"]["tops"]["queries"], 1)
        self.assertEqual(result["examples"][0]["top5"][0]["id"], "g1")
        bad_records = [dict(record) for record in records]
        bad_records[0]["duplicate_group"] = "g1"
        with self.assertRaisesRegex(ValueError, "duplicate groups overlap"):
            evaluate_image_retrieval(
                bad_records,
                np.array([[1, 0], [0.99, 0.01], [0, 1]], dtype=np.float32),
            )

    def test_text_retrieval_does_not_claim_ground_truth(self) -> None:
        records = [
            {"id": "a", "label": "tops"},
            {"id": "b", "label": "bottoms"},
        ]
        result = evaluate_text_retrieval(
            ["shirt"],
            np.array([[1, 0]], dtype=np.float32),
            records,
            np.array([[1, 0], [0, 1]], dtype=np.float32),
        )
        self.assertEqual(result[0]["top_results"][0]["id"], "a")
        self.assertFalse(result[0]["ground_truth_available"])

    def test_dataset_audit_is_deterministic_and_drops_exact_duplicates(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            for class_index, label in enumerate(
                ("tops", "bottoms", "dresses", "outerwear", "shoes", "accessories")
            ):
                folder = root / label
                folder.mkdir()
                for image_index in range(3):
                    rng = np.random.default_rng(class_index * 100 + image_index)
                    pixels = rng.integers(0, 256, (32, 32, 3), dtype=np.uint8)
                    Image.fromarray(pixels).save(folder / f"{image_index}.png")
                (folder / "corrupt.png").write_bytes(b"not an image")
            (root / "tops" / "exact-copy.png").write_bytes((root / "tops" / "0.png").read_bytes())

            first = audit_dataset(root, seed=7, query_fraction=0.25, phash_distance=0)
            second = audit_dataset(root, seed=7, query_fraction=0.25, phash_distance=0)
            self.assertEqual(first["dataset_fingerprint"], second["dataset_fingerprint"])
            self.assertEqual(first["exact_duplicates_removed"], 1)
            self.assertEqual(len(first["invalid_images"]), 6)
            self.assertFalse(first["duplicate_group_leakage"])
            for counts in first["class_counts"].values():
                self.assertGreater(counts["query"], 0)
                self.assertGreater(counts["gallery"], 0)

    def test_embedding_cache_is_reused_and_not_overwritten(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            image_path = root / "item.png"
            Image.new("RGB", (8, 8), "red").save(image_path)
            record = {
                "id": "tops/item.png",
                "path": str(image_path),
                "label": "tops",
                "sha256": "abc",
                "partition": "query",
            }

            class Encoder:
                calls = 0

                def encode_images(self, images: list[Image.Image]) -> np.ndarray:
                    self.calls += 1
                    return np.tile(np.array([[3.0, 4.0]], dtype=np.float32), (len(images), 1))

            encoder = Encoder()
            cache_dir = root / "cache"
            rows, vectors, metadata = generate_or_load_embeddings(
                encoder, [record], cache_dir,
                model_id="model", revision="rev", batch_size=1,
            )
            cached_rows, cached_vectors, cached_metadata = generate_or_load_embeddings(
                Encoder(), [record], cache_dir,
                model_id="model", revision="rev", batch_size=1,
            )
            self.assertEqual(rows, cached_rows)
            np.testing.assert_allclose(vectors, [[0.6, 0.8]])
            np.testing.assert_allclose(vectors, cached_vectors)
            self.assertFalse(metadata["cache_hit"])
            self.assertTrue(cached_metadata["cache_hit"])
            self.assertEqual(encoder.calls, 1)

    def test_embedding_generator_skips_missing_or_corrupt_images(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            valid = root / "valid.png"
            Image.new("RGB", (8, 8), "blue").save(valid)
            corrupt = root / "corrupt.png"
            corrupt.write_bytes(b"not an image")
            missing = root / "missing.png"
            records = [
                {"id": "valid", "path": str(valid), "label": "tops", "sha256": "a", "partition": "query"},
                {"id": "corrupt", "path": str(corrupt), "label": "tops", "sha256": "b", "partition": "gallery"},
                {"id": "missing", "path": str(missing), "label": "tops", "sha256": "c", "partition": "gallery"},
            ]

            class Encoder:
                def encode_images(self, images: list[Image.Image]) -> np.ndarray:
                    return np.tile(np.array([[1.0, 0.0]], dtype=np.float32), (len(images), 1))

            rows, vectors, metadata = generate_or_load_embeddings(
                Encoder(), records, root / "cache",
                model_id="model", revision="rev", batch_size=3,
            )
            self.assertEqual([row["id"] for row in rows], ["valid"])
            self.assertEqual(vectors.shape, (1, 2))
            self.assertEqual({row["id"] for row in metadata["invalid_images"]}, {"corrupt", "missing"})

    def test_mock_model_loader_pins_revision_and_uses_local_snapshot_only(self) -> None:
        import torch

        with tempfile.TemporaryDirectory() as temporary:
            snapshot = Path(temporary)
            for name in (
                "model.safetensors", "config.json", "marqo_fashionCLIP.py",
                "preprocessor_config.json", "tokenizer_config.json", "tokenizer.json",
                "vocab.json", "merges.txt", "special_tokens_map.json",
            ):
                (snapshot / name).write_text("local", encoding="utf-8")
            (snapshot / "config.json").write_text(json.dumps({
                "model_type": "clip",
                "open_clip_model_name": "hf-hub:Marqo/marqo-fashionCLIP",
                "auto_map": {
                    "AutoConfig": "marqo_fashionCLIP.MarqoFashionCLIPConfig",
                    "AutoModel": "marqo_fashionCLIP.MarqoFashionCLIP",
                },
            }), encoding="utf-8")

            class FakeConfig:
                model_type = ""

                @classmethod
                def from_pretrained(cls, *_args: object, **kwargs: object) -> SimpleNamespace:
                    self = SimpleNamespace(
                        model_type=cls.model_type,
                        open_clip_model_name="hf-hub:Marqo/marqo-fashionCLIP",
                    )
                    self.local_files_only = kwargs.get("local_files_only")
                    return self

            class FakeModel(torch.nn.Module):
                def __init__(self, _config: object) -> None:
                    super().__init__()

                def get_image_features(self, pixel_values: torch.Tensor, normalize: bool) -> torch.Tensor:
                    return torch.tensor([[3.0, 4.0]])

                def get_text_features(self, input_ids: torch.Tensor, normalize: bool) -> torch.Tensor:
                    return torch.tensor([[4.0, 3.0]])

            class FakeModelClass:
                def __new__(cls, config: object) -> FakeModel:
                    cls.last_config = config
                    return FakeModel(config)

            class FakeProcessorClass:
                @staticmethod
                def from_pretrained(*_args: object, **kwargs: object) -> object:
                    FakeProcessorClass.kwargs = kwargs

                    def processor(**inputs: object) -> dict[str, torch.Tensor]:
                        if "images" in inputs:
                            return {"pixel_values": torch.zeros((1, 3, 224, 224))}
                        return {"input_ids": torch.ones((1, 77), dtype=torch.long)}
                    return processor

            def fake_get_class(reference: str, *_args: object, **kwargs: object) -> type:
                self.assertTrue(kwargs["local_files_only"])
                return FakeConfig if reference.endswith("MarqoFashionCLIPConfig") else FakeModelClass

            transformers_module = types.ModuleType("transformers")
            transformers_module.CLIPProcessor = FakeProcessorClass
            dynamic_module = types.ModuleType("transformers.dynamic_module_utils")
            dynamic_module.get_class_from_dynamic_module = fake_get_class
            with patch.dict(sys.modules, {
                "transformers": transformers_module,
                "transformers.dynamic_module_utils": dynamic_module,
            }), patch("safetensors.torch.load_file", return_value={}):
                encoder, details = load_encoder("cpu", snapshot)
                image_output = encoder.encode_images([object()])
                text_output = encoder.encode_texts(["shirt"])

            self.assertEqual(details["revision"], "44f4c655124ed71e90cbf528d82f508d69d8a81b")
            self.assertEqual(details["model_class"], "MarqoFashionCLIP")
            self.assertEqual(details["open_clip_architecture"], "ViT-B-16")
            self.assertFalse(details["weights_downloaded_this_run"])
            self.assertTrue(FakeProcessorClass.kwargs["local_files_only"])
            self.assertEqual(FakeModelClass.last_config.open_clip_model_name, "ViT-B-16")
            self.assertEqual(image_output.shape, (1, 2))
            self.assertEqual(text_output.shape, (1, 2))
            np.testing.assert_allclose(np.linalg.norm(image_output, axis=1), [1.0])
            np.testing.assert_allclose(np.linalg.norm(text_output, axis=1), [1.0])


if __name__ == "__main__":
    unittest.main()
