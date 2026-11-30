from __future__ import annotations

import json
import os
import sys
import tempfile
import unittest
import urllib.error
import urllib.request
from pathlib import Path
from unittest.mock import patch
from typing import Any

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from ai_assisted_evaluation import (
    DEFAULT_GEMINI_MODEL,
    DEFAULT_OPENROUTER_MODEL,
    FREE_PROVIDER_MIN_RATE_LIMIT_SECONDS,
    LABELS,
    PROMPT_VERSION,
    ProviderError,
    ProviderLimitError,
    ReviewerConfig,
    _agreement,
    _append_jsonl,
    _binary_kappa,
    _calculate_metrics,
    _collect_completed,
    _ndcg,
    _provider_configurations,
    _query_metrics,
    _read_jsonl,
    _run_reviewer,
    _select_pilot_entries,
    _load_local_env,
    _post_json,
    _record_from_result,
    _response_text,
    run_evaluation,
    build_provider_payload,
    build_provider_request,
    build_user_prompt,
    parse_judgment,
    stable_judgment_id,
)


def fixture_entry(task: str, query_id: str, result_id: str, rank: int) -> dict[str, str]:
    return {
        "task": task,
        "query_id": query_id,
        "query_text": "Black oversized casual shirt" if task == "text_to_image" else "",
        "query_image_path": "query.png" if task == "image_to_image" else "",
        "result_id": result_id,
        "result_image_path": "result.png",
        "result_category": "tops",
        "ranking_positions": json.dumps({
            "cosine": rank,
            "deduplicated_cosine": rank,
            "diversity_mmr": rank,
        }),
    }


class AiAssistedEvaluationTests(unittest.TestCase):
    def test_exact_judgment_labels_confidence_and_explanation_are_validated(self) -> None:
        for label in LABELS:
            parsed = parse_judgment(json.dumps({
                "judgment": label,
                "confidence": 0.75,
                "explanation": "The visible garment matches the requested item.",
                "uncertain": False,
            }))
            self.assertEqual(parsed["judgment"], label)
            self.assertEqual(parsed["confidence"], 0.75)
        with self.assertRaisesRegex(ProviderError, "permitted labels"):
            parse_judgment(json.dumps({
                "judgment": "Irrelevant",
                "confidence": 0.75,
                "explanation": "Not a permitted label.",
                "uncertain": False,
            }))
        with self.assertRaisesRegex(ProviderError, "number from 0 to 1"):
            parse_judgment(json.dumps({
                "judgment": "Relevant",
                "confidence": 2,
                "explanation": "Invalid confidence.",
                "uncertain": False,
            }))

    def test_prompt_checks_visual_attributes_and_excludes_compatibility_and_score_bias(self) -> None:
        entry = fixture_entry("text_to_image", "q", "r", 1)
        prompt = build_user_prompt(entry)
        self.assertIn("Black oversized casual shirt", prompt)
        self.assertIn("metadata (context only)", prompt)
        self.assertIn("Do not use any ranking or similarity score", prompt)
        self.assertNotIn("cosine_similarity", prompt)

    def test_provider_requests_are_distinct_and_never_put_keys_in_body(self) -> None:
        config_openai = ReviewerConfig("ai_reviewer_1", "openai", "vision-model-a")
        config_anthropic = ReviewerConfig("ai_reviewer_2", "anthropic", "vision-model-b")
        text_entry = fixture_entry("text_to_image", "q", "r", 1)
        with patch("ai_assisted_evaluation._safe_image_bytes", return_value=("image/jpeg", "ZmFrZQ==")):
            openai_request = build_provider_request(config_openai, text_entry, "unit-test-key")
            anthropic_request = build_provider_request(config_anthropic, text_entry, "unit-test-key")
            _, openai_payload = build_provider_payload(config_openai, text_entry)
            _, anthropic_payload = build_provider_payload(config_anthropic, text_entry)
        self.assertEqual(openai_request.full_url, "https://api.openai.com/v1/chat/completions")
        self.assertEqual(anthropic_request.full_url, "https://api.anthropic.com/v1/messages")
        self.assertNotIn("unit-test-key", json.dumps(openai_payload))
        self.assertNotIn("unit-test-key", json.dumps(anthropic_payload))
        openai_auth = openai_request.get_header("Authorization")
        self.assertIsNotNone(openai_auth)
        if openai_auth:
            self.assertEqual(openai_auth.split(" ", 1), ["Bearer", "unit-test-key"])
        self.assertEqual(anthropic_request.get_header("X-api-key"), "unit-test-key")

    def test_image_query_sends_original_and_candidate_separately(self) -> None:
        config = ReviewerConfig("ai_reviewer_1", "anthropic", "vision-model")
        entry = fixture_entry("image_to_image", "q", "r", 1)
        with patch("ai_assisted_evaluation._safe_image_bytes", return_value=("image/jpeg", "ZmFrZQ==")):
            _, body = build_provider_payload(config, entry)
        blocks = body["messages"][0]["content"]
        image_blocks = [block for block in blocks if block["type"] == "image"]
        self.assertEqual(len(image_blocks), 2)
        labels = [block["text"] for block in blocks if block["type"] == "text"]
        self.assertTrue(any("original query image" in text.lower() for text in labels))
        self.assertTrue(any("candidate result image" in text.lower() for text in labels))

    def test_provider_configs_must_be_distinct(self) -> None:
        with self.assertRaisesRegex(ValueError, "different providers"):
            _provider_configurations("openai", "model-a", "openai", "model-b")

    def test_local_env_loads_only_missing_process_variables(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            package = Path(temporary)
            (package / ".env").write_text(
                "GEMINI_API_KEY=file-gemini\n"
                "OPENROUTER_API_KEY=file-openrouter\n"
                "UNKNOWN_SECRET=ignored\n",
                encoding="utf-8",
            )
            with (
                patch("ai_assisted_evaluation.PACKAGE_DIR", package),
                patch.dict(os.environ, {"GEMINI_API_KEY": "process-gemini"}, clear=True),
            ):
                _load_local_env()
                self.assertEqual(os.environ["GEMINI_API_KEY"], "process-gemini")
                self.assertEqual(os.environ["OPENROUTER_API_KEY"], "file-openrouter")
                self.assertNotIn("UNKNOWN_SECRET", os.environ)

    def test_free_models_are_configurable_but_paid_models_are_rejected(self) -> None:
        configs = _provider_configurations(
            "gemini", DEFAULT_GEMINI_MODEL, "openrouter", DEFAULT_OPENROUTER_MODEL
        )
        self.assertEqual(configs[0].model, DEFAULT_GEMINI_MODEL)
        self.assertEqual(configs[1].model, DEFAULT_OPENROUTER_MODEL)
        with self.assertRaisesRegex(ValueError, "verified free-tier allowlist"):
            _provider_configurations(
                "gemini", "gemini-4-argon", "openrouter", DEFAULT_OPENROUTER_MODEL
            )
        with self.assertRaisesRegex(ValueError, "must use a :free model ID"):
            _provider_configurations(
                "gemini", DEFAULT_GEMINI_MODEL, "openrouter", "nvidia/nemotron-3.5-super-vl"
            )

    def test_openrouter_request_sends_both_images_and_disables_fallbacks(self) -> None:
        config = ReviewerConfig("ai_reviewer_2", "openrouter", DEFAULT_OPENROUTER_MODEL)
        entry = fixture_entry("image_to_image", "q", "r", 1)
        with patch("ai_assisted_evaluation._safe_image_bytes", side_effect=[
            ("image/jpeg", "query-image"),
            ("image/png", "candidate-image"),
        ]):
            request = build_provider_request(config, entry, "openrouter-unit-key")
        if not isinstance(request.data, bytes):
            self.fail("OpenRouter request must contain a byte-encoded JSON body")
        body = json.loads(request.data.decode("utf-8"))
        self.assertNotIn("openrouter-unit-key", request.data.decode("utf-8"))
        content = body["messages"][1]["content"]
        images = [part["image_url"]["url"] for part in content if part["type"] == "image_url"]
        self.assertEqual(images, [
            "data:image/jpeg;base64,query-image",
            "data:image/png;base64,candidate-image",
        ])
        self.assertFalse(body["provider"]["allow_fallbacks"])
        self.assertEqual(body["response_format"], {"type": "json_object"})
        self.assertEqual(request.full_url, "https://openrouter.ai/api/v1/chat/completions")
        authorization = request.get_header("Authorization")
        self.assertIsNotNone(authorization)
        if authorization:
            self.assertEqual(authorization.split(" ", 1), ["Bearer", "openrouter-unit-key"])

    def test_gemini_request_sends_images_inline_and_uses_json_mode(self) -> None:
        config = ReviewerConfig("ai_reviewer_1", "gemini", DEFAULT_GEMINI_MODEL)
        entry = fixture_entry("image_to_image", "q", "r", 1)
        with patch("ai_assisted_evaluation._safe_image_bytes", side_effect=[
            ("image/jpeg", "query-image"),
            ("image/png", "candidate-image"),
        ]):
            request = build_provider_request(config, entry, "gemini-secret")
        if not isinstance(request.data, bytes):
            self.fail("Gemini request must contain a byte-encoded JSON body")
        body = json.loads(request.data.decode("utf-8"))
        parts = body["contents"][0]["parts"]
        images = [part["inlineData"] for part in parts if "inlineData" in part]
        self.assertEqual(images, [
            {"mimeType": "image/jpeg", "data": "query-image"},
            {"mimeType": "image/png", "data": "candidate-image"},
        ])
        self.assertEqual(body["generationConfig"]["responseMimeType"], "application/json")
        self.assertEqual(
            request.full_url,
            f"https://generativelanguage.googleapis.com/v1beta/models/{DEFAULT_GEMINI_MODEL}:generateContent",
        )
        self.assertEqual(request.get_header("X-goog-api-key"), "gemini-secret")
        self.assertNotIn("gemini-secret", request.data.decode("utf-8"))

    def test_text_to_image_requests_send_exact_query_and_only_candidate_image(self) -> None:
        entry = fixture_entry("text_to_image", "q", "r", 1)
        with patch("ai_assisted_evaluation._safe_image_bytes", return_value=("image/jpeg", "candidate-image")):
            _, gemini_payload = build_provider_payload(
                ReviewerConfig("ai_reviewer_1", "gemini", DEFAULT_GEMINI_MODEL), entry
            )
            _, openrouter_payload = build_provider_payload(
                ReviewerConfig("ai_reviewer_2", "openrouter", DEFAULT_OPENROUTER_MODEL), entry
            )
        gemini_parts = gemini_payload["contents"][0]["parts"]
        self.assertTrue(any("Black oversized casual shirt" in part.get("text", "") for part in gemini_parts))
        self.assertEqual(
            [part["inlineData"]["data"] for part in gemini_parts if "inlineData" in part],
            ["candidate-image"],
        )
        openrouter_content = openrouter_payload["messages"][1]["content"]
        self.assertTrue(any("Black oversized casual shirt" in part.get("text", "") for part in openrouter_content))
        self.assertEqual(
            [part["image_url"]["url"] for part in openrouter_content if part["type"] == "image_url"],
            ["data:image/jpeg;base64,candidate-image"],
        )

    def test_api_responses_record_resolved_model_versions(self) -> None:
        openai_text, openai_version = _response_text("openai", {
            "model": "resolved-openai-version",
            "choices": [{"message": {"content": '{"judgment":"Relevant"}'}}],
        })
        anthropic_text, anthropic_version = _response_text("anthropic", {
            "model": "resolved-anthropic-version",
            "content": [{"type": "text", "text": '{"judgment":"Relevant"}'}],
        })
        gemini_text, gemini_version = _response_text("gemini", {
            "modelVersion": DEFAULT_GEMINI_MODEL,
            "candidates": [{"content": {"parts": [{"text": '{"judgment":"Relevant"}'}]}}],
        })
        openrouter_text, openrouter_version = _response_text("openrouter", {
            "model": DEFAULT_OPENROUTER_MODEL,
            "choices": [{"message": {"content": '{"judgment":"Relevant"}'}}],
        })
        self.assertIn("Relevant", openai_text)
        self.assertIn("Relevant", anthropic_text)
        self.assertIn("Relevant", gemini_text)
        self.assertIn("Relevant", openrouter_text)
        self.assertEqual(openai_version, "resolved-openai-version")
        self.assertEqual(anthropic_version, "resolved-anthropic-version")
        self.assertEqual(gemini_version, DEFAULT_GEMINI_MODEL)
        self.assertEqual(openrouter_version, DEFAULT_OPENROUTER_MODEL)

    def test_pilot_selects_three_distinct_queries_per_task(self) -> None:
        entries = [
            fixture_entry(task, f"{task}-{query}", f"result-{query}", 1)
            for task in ("text_to_image", "image_to_image")
            for query in range(5)
        ]
        selected = _select_pilot_entries(entries)
        self.assertEqual(len(selected), 6)
        for task in ("text_to_image", "image_to_image"):
            task_rows = [entry for entry in selected if entry["task"] == task]
            self.assertEqual(len(task_rows), 3)
            self.assertEqual(len({entry["query_id"] for entry in task_rows}), 3)
        self.assertEqual(FREE_PROVIDER_MIN_RATE_LIMIT_SECONDS, 15.0)

    def test_provider_limit_stops_without_retry_and_records_failure(self) -> None:
        entries = [fixture_entry("text_to_image", "q", f"r{index}", index + 1) for index in range(3)]
        config = ReviewerConfig("ai_reviewer_1", "gemini", DEFAULT_GEMINI_MODEL)
        calls = 0

        def rate_limited(*args: Any) -> tuple[dict[str, Any], str]:
            nonlocal calls
            calls += 1
            raise ProviderLimitError("quota stop")

        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            with self.assertRaisesRegex(ProviderLimitError, "quota stop"):
                _run_reviewer(
                    output,
                    entries,
                    config,
                    "not-a-real-key",
                    rate_limit_seconds=0,
                    timeout=1,
                    max_retries=5,
                    batch_size=25,
                    retry_failed=False,
                    limit=None,
                    request_fn=rate_limited,
                )
            self.assertEqual(calls, 1)
            records = _read_jsonl(output / "ai_reviewer_1.jsonl")
            self.assertEqual(len(records), 1)
            self.assertEqual(records[0]["status"], "failed")
            self.assertNotIn("not-a-real-key", json.dumps(records))

    def test_http_429_becomes_nonretryable_provider_limit(self) -> None:
        request = urllib.request.Request("https://provider.invalid/test")
        error = urllib.error.HTTPError(
            request.full_url, 429, "rate limited", {}, None
        )
        with patch("ai_assisted_evaluation.urllib.request.urlopen", side_effect=error):
            with self.assertRaises(ProviderLimitError) as caught:
                _post_json(request, timeout=1)
        self.assertFalse(caught.exception.retryable)
        self.assertNotIn("rate limited", str(caught.exception))

    def test_request_budget_leaves_unprocessed_pairs_pending(self) -> None:
        entries = [fixture_entry("text_to_image", "q", f"r{index}", index + 1) for index in range(3)]
        config = ReviewerConfig("ai_reviewer_1", "gemini", DEFAULT_GEMINI_MODEL)
        calls = 0

        def complete(*args: Any) -> tuple[dict[str, Any], str]:
            nonlocal calls
            calls += 1
            return ({
                "judgment": "Relevant",
                "confidence": 0.8,
                "explanation": "The visible item matches.",
                "uncertain": False,
            }, DEFAULT_GEMINI_MODEL)

        with tempfile.TemporaryDirectory() as temporary:
            result = _run_reviewer(
                Path(temporary),
                entries,
                config,
                None,
                rate_limit_seconds=0,
                timeout=1,
                max_retries=0,
                batch_size=25,
                retry_failed=False,
                limit=None,
                request_limit=1,
                request_fn=complete,
            )
            self.assertEqual(calls, 1)
            self.assertEqual(result[0], 1)
            self.assertEqual(result[3], 1)
            self.assertEqual(len(_read_jsonl(Path(temporary) / "ai_reviewer_1.jsonl")), 1)

    def test_network_run_requires_explicit_execute_flag(self) -> None:
        with self.assertRaisesRegex(ValueError, "No provider request was sent"):
            run_evaluation(
                Path("unused"),
                reviewer_1_provider="openai",
                reviewer_1_model="model-a",
                reviewer_2_provider="anthropic",
                reviewer_2_model="model-b",
                execute=False,
            )

    def test_full_evaluation_is_blocked_without_passed_pilot(self) -> None:
        with tempfile.TemporaryDirectory() as temporary:
            evaluation_dir = Path(temporary)
            (evaluation_dir / "run_metadata.json").write_text("{}", encoding="utf-8")
            (evaluation_dir / "input_manifest.json").write_text(
                json.dumps({"records": [fixture_entry("text_to_image", "q", "r", 1)]}),
                encoding="utf-8",
            )
            with (
                patch("ai_assisted_evaluation._inside_package", side_effect=lambda path, label: path),
                patch.dict(os.environ, {
                    "GEMINI_API_KEY": "gemini-unit-key",
                    "OPENROUTER_API_KEY": "openrouter-unit-key",
                    "GEMINI_FREE_TIER_CONFIRMATION": "I_AM_USING_FREE_TIER_ONLY",
                }),
            ):
                with self.assertRaisesRegex(ValueError, "successful pilot is required"):
                    run_evaluation(
                        evaluation_dir,
                        reviewer_1_provider="gemini",
                        reviewer_1_model=DEFAULT_GEMINI_MODEL,
                        reviewer_2_provider="openrouter",
                        reviewer_2_model=DEFAULT_OPENROUTER_MODEL,
                        execute=True,
                        confirm_full=True,
                    )

    def test_stable_cache_key_changes_with_model_and_prompt_version(self) -> None:
        entry = fixture_entry("text_to_image", "query", "item", 1)
        first = ReviewerConfig("ai_reviewer_1", "openai", "model-a")
        second = ReviewerConfig("ai_reviewer_1", "openai", "model-b")
        self.assertEqual(stable_judgment_id(entry, first), stable_judgment_id(entry, first))
        self.assertNotEqual(stable_judgment_id(entry, first), stable_judgment_id(entry, second))
        self.assertTrue(PROMPT_VERSION.startswith("fashionclip-relevance-"))

    def test_ordinal_and_binary_agreement(self) -> None:
        first = [0, 1, 2, 3]
        second = [0, 1, 3, 3]
        binary_kappa = _binary_kappa(first, second)
        self.assertIsNotNone(binary_kappa)
        if binary_kappa is not None:
            self.assertGreater(binary_kappa, 0.0)
        self.assertGreater(_ndcg([3, 2], 2, [3, 2]), 0.99)

    def test_agreement_reports_raw_and_ordinal_kappa(self) -> None:
        entry = fixture_entry("image_to_image", "q", "r", 1)
        config_1 = ReviewerConfig("ai_reviewer_1", "openai", "model-a")
        config_2 = ReviewerConfig("ai_reviewer_2", "anthropic", "model-b")
        first_id = stable_judgment_id(entry, config_1)
        second_id = stable_judgment_id(entry, config_2)
        first: dict[str, dict[str, Any]] = {
            first_id: {
                **entry,
                "stable_judgment_id": first_id,
                "reviewer_id": "ai_reviewer_1",
                "status": "completed",
                "judgment": "Relevant",
            }
        }
        second: dict[str, dict[str, Any]] = {
            second_id: {
                **entry,
                "stable_judgment_id": second_id,
                "reviewer_id": "ai_reviewer_2",
                "status": "completed",
                "judgment": "Not relevant",
            }
        }
        result = _agreement([entry], first, second)["image_to_image"]
        self.assertEqual(result["paired_judgments"], 1)
        self.assertEqual(result["raw_agreement"], 0.0)
        self.assertEqual(result["different_label_count"], 1)

    def test_ranking_metrics_are_ai_estimates_by_task_and_method(self) -> None:
        entries = [
            fixture_entry("text_to_image", "q", f"r{rank}", rank)
            for rank in range(1, 11)
        ]
        config = ReviewerConfig("ai_reviewer_1", "openai", "model-a")
        config2 = ReviewerConfig("ai_reviewer_2", "anthropic", "model-b")
        record_maps: dict[str, dict[str, dict[str, Any]]] = {}
        for reviewer, reviewer_config in (
            ("ai_reviewer_1", config),
            ("ai_reviewer_2", config2),
        ):
            record_maps[reviewer] = {}
            for index, entry in enumerate(entries):
                stable_id = stable_judgment_id(entry, reviewer_config)
                record_maps[reviewer][stable_id] = {
                    "stable_judgment_id": stable_id,
                    "reviewer_id": reviewer,
                    "task": entry["task"],
                    "query_id": entry["query_id"],
                    "result_id": entry["result_id"],
                    "status": "completed",
                    "judgment": "Relevant" if index == 0 else "Not relevant",
                    "confidence": 0.8,
                    "uncertain": False,
                }
        result = _calculate_metrics(entries, record_maps)
        metrics = result["text_to_image"]["methods"]["cosine"]
        self.assertEqual(metrics["query_count"], 1)
        self.assertEqual(metrics["reviewer_metrics"]["ai_reviewer_1"]["precision_at_1"], 1.0)
        self.assertIsNone(metrics["recall_at_5"]["value"])
        self.assertIn("unavailable", metrics["recall_at_5"]["status"])
        query_metrics = _query_metrics(
            entries,
            "cosine",
            {entry["result_id"]: "Relevant" if index == 0 else "Not relevant"
             for index, entry in enumerate(entries)},
        )
        self.assertEqual(query_metrics["precision_at_1"], 1.0)
        self.assertEqual(query_metrics["precision_at_5"], 0.2)

    def test_resume_skips_completed_and_preserves_failed_attempts(self) -> None:
        entry = fixture_entry("text_to_image", "q", "r", 1)
        config = ReviewerConfig("ai_reviewer_1", "openai", "vision-model")
        calls = 0

        def fail_once(
            reviewer_config: ReviewerConfig,
            item: dict[str, Any],
            key: str | None,
            request_timeout: float,
        ) -> tuple[dict[str, Any], str]:
            nonlocal calls
            self.assertEqual(reviewer_config.reviewer_id, "ai_reviewer_1")
            self.assertEqual(item["result_id"], "r")
            self.assertEqual(key, "not-a-real-key")
            self.assertEqual(request_timeout, 1)
            calls += 1
            if calls == 1:
                raise ProviderError("temporary", retryable=False)
            return ({
                "judgment": "Relevant",
                "confidence": 0.8,
                "explanation": "Visual match.",
                "uncertain": False,
            }, "resolved-model-version")

        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            first = _run_reviewer(
                output, [entry], config, "not-a-real-key",
                rate_limit_seconds=0, timeout=1, max_retries=0,
                batch_size=1, retry_failed=False, limit=None,
                request_fn=fail_once,
            )
            self.assertEqual(first[:3], (0, 1, 0))
            second = _run_reviewer(
                output, [entry], config, "not-a-real-key",
                rate_limit_seconds=0, timeout=1, max_retries=0,
                batch_size=1, retry_failed=False, limit=None,
                request_fn=fail_once,
            )
            self.assertEqual(second[:3], (0, 0, 1))
            self.assertEqual(calls, 1)
            third = _run_reviewer(
                output, [entry], config, "not-a-real-key",
                rate_limit_seconds=0, timeout=1, max_retries=0,
                batch_size=1, retry_failed=True, limit=None,
                request_fn=fail_once,
            )
            self.assertEqual(third[:3], (1, 0, 0))
            history = _read_jsonl(output / "ai_reviewer_1.jsonl")
            self.assertEqual([row["status"] for row in history], ["failed", "completed"])
            self.assertEqual(history[0]["error"], "temporary")
            self.assertEqual(history[1]["judgment"], "Relevant")
            self.assertEqual(history[1]["model_version"], "resolved-model-version")

    def test_transient_provider_error_retries_with_recorded_attempt_count(self) -> None:
        entry = fixture_entry("text_to_image", "q", "r", 1)
        config = ReviewerConfig("ai_reviewer_1", "openai", "vision-model")
        calls = 0

        def transient_then_success(
            reviewer_config: ReviewerConfig,
            item: dict[str, Any],
            key: str | None,
            request_timeout: float,
        ) -> tuple[dict[str, Any], str]:
            nonlocal calls
            self.assertEqual(reviewer_config.reviewer_id, "ai_reviewer_1")
            self.assertEqual(item["result_id"], "r")
            self.assertEqual(key, "not-a-real-key")
            self.assertEqual(request_timeout, 1)
            calls += 1
            if calls == 1:
                raise ProviderError("rate-limited", retryable=True, retry_after_seconds=0)
            return ({
                "judgment": "Relevant",
                "confidence": 0.8,
                "explanation": "Visual match.",
                "uncertain": False,
            }, "resolved-version")

        with tempfile.TemporaryDirectory() as temporary:
            with patch("ai_assisted_evaluation.time.sleep"):
                result = _run_reviewer(
                    Path(temporary), [entry], config, "not-a-real-key",
                    rate_limit_seconds=0, timeout=1, max_retries=1,
                    batch_size=1, retry_failed=False, limit=None,
                    request_fn=transient_then_success,
                )
            history = _read_jsonl(Path(temporary) / "ai_reviewer_1.jsonl")
        self.assertEqual(result[0], 1)
        self.assertEqual(result[3], 2)
        self.assertEqual(calls, 2)
        self.assertEqual(history[0]["attempt_count"], 2)
        self.assertEqual(history[0]["status"], "completed")

    def test_scoring_detects_tampered_ai_result_association(self) -> None:
        entry = fixture_entry("text_to_image", "q", "r", 1)
        first = ReviewerConfig("ai_reviewer_1", "openai", "model-a")
        second = ReviewerConfig("ai_reviewer_2", "anthropic", "model-b")
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            for config in (first, second):
                result = _record_from_result(
                    entry,
                    config,
                    stable_judgment_id(entry, config),
                    "completed",
                    1,
                    judgment={
                        "judgment": "Relevant",
                        "confidence": 0.8,
                        "explanation": "Visual match.",
                        "uncertain": False,
                    },
                    model_version=config.model,
                )
                if config.reviewer_id == "ai_reviewer_2":
                    result["result_image_path"] = "changed.jpg"
                _append_jsonl(output / f"{config.reviewer_id}.jsonl", result)
            _, problems = _collect_completed(output, [entry], (first, second))
        self.assertTrue(any("immutable result_image_path mismatch" in item for item in problems))


if __name__ == "__main__":
    unittest.main()
