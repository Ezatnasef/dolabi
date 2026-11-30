from __future__ import annotations

import argparse
import base64
import csv
import hashlib
import json
import logging
import math
import mimetypes
import os
import random
import time
import urllib.error
import urllib.request
from dataclasses import asdict, dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Callable

from config import PACKAGE_DIR, REPO_ROOT
from independent_review import METHODS, REVIEW_FIELDS
from score_independent_reviews import GAINS

LOGGER = logging.getLogger("fashionclip.ai_evaluation")
PROMPT_VERSION = "fashionclip-relevance-v1.0"
PROMPT_SEED = 42
LABELS = tuple(GAINS)
AI_OUTPUT_FIELDS = (
    "stable_judgment_id",
    "task",
    "query_id",
    "query_text",
    "query_image_path",
    "result_id",
    "result_image_path",
    "result_category",
    "ranking_positions",
    "reviewer_id",
    "provider",
    "model",
    "model_version",
    "prompt_version",
    "timestamp_utc",
    "status",
    "judgment",
    "confidence",
    "explanation",
    "uncertain",
    "attempt_count",
    "error",
)
AGREEMENT_FIELDS = (
    "task",
    "query_id",
    "query_text",
    "query_image_path",
    "result_id",
    "result_image_path",
    "result_category",
    "ranking_positions",
    "reviewer_1_judgment",
    "reviewer_2_judgment",
    "reviewer_1_confidence",
    "reviewer_2_confidence",
    "reviewer_1_explanation",
    "reviewer_2_explanation",
)
HUMAN_SAMPLE_FIELDS = AGREEMENT_FIELDS + ("human_judgment", "human_comment")
METRIC_NAMES = (
    "precision_at_1",
    "precision_at_3",
    "precision_at_5",
    "mrr_at_10",
    "ndcg_at_5",
    "ndcg_at_10",
)

SYSTEM_PROMPT = f"""You are an independent evaluator of fashion image retrieval relevance.
Evaluate the actual garment shown and the stated retrieval intent. Do not treat
category agreement alone as relevance, and do not infer outfit compatibility.
For text-to-image, compare the visible garment with the requested garment type,
color, fit, and style; weigh only attributes that are visible. For image-to-image,
compare garment identity and visible characteristics such as type, silhouette,
color, pattern, material, and style. Be conservative where an attribute cannot
be seen. Candidate category is metadata only, never a substitute for inspection.

Return exactly one JSON object with:
{{"judgment": one of {json.dumps(LABELS)}, "confidence": number from 0 to 1,
  "explanation": short evidence-based explanation, "uncertain": boolean}}.
Confidence is your certainty in the assessment, not a relevance probability,
similarity score, or model confidence. Mark uncertain true when evidence is
ambiguous or important attributes are not visible. Do not add Markdown."""

JUDGMENT_GUIDE = """- Highly relevant: clear match for the requested garment or visual identity.
- Relevant: good overall match; minor visible differences do not change the main intent.
- Partially relevant: some meaningful match, but one or more important visible attributes differ or are unclear.
- Not relevant: no meaningful match to the requested garment or query image.
"""
USER_PROMPT_TEMPLATE = """Task: {task}
{query}
Candidate category metadata (context only): {category}
{image_instruction}
Use these label definitions:
{label_guide}
Judge only retrieval relevance. Do not use any ranking or similarity score."""

_REVIEWER_ENV = {
    "openai": "OPENAI_API_KEY",
    "anthropic": "ANTHROPIC_API_KEY",
    "gemini": "GEMINI_API_KEY",
    "openrouter": "OPENROUTER_API_KEY",
}
_PROVIDERS = tuple(_REVIEWER_ENV)
GEMINI_MODEL_ENV = "GEMINI_MODEL"
OPENROUTER_MODEL_ENV = "OPENROUTER_MODEL"
GEMINI_FREE_TIER_CONFIRMATION_ENV = "GEMINI_FREE_TIER_CONFIRMATION"
DEFAULT_GEMINI_MODEL = "gemini-3.8-flash"
DEFAULT_OPENROUTER_MODEL = "nvidia/nemotron-3.5-super-vl:free"
GEMINI_FREE_MODELS = frozenset({
    "gemini-3.8-flash",
    "gemini-3.6-flash",
})
PILOT_PAIRS_PER_TASK = 3
PILOT_REQUESTS_PER_REVIEWER = PILOT_PAIRS_PER_TASK * 2
PILOT_TOTAL_REQUEST_CAP = PILOT_REQUESTS_PER_REVIEWER * 2
FREE_PROVIDER_MIN_RATE_LIMIT_SECONDS = 15.0
FREE_PROVIDER_MAX_RETRIES = 0


def _load_local_env() -> None:
    env_path = PACKAGE_DIR / ".env"
    if not env_path.is_file():
        return
    allowed = {
        *_REVIEWER_ENV.values(),
        GEMINI_MODEL_ENV,
        OPENROUTER_MODEL_ENV,
        GEMINI_FREE_TIER_CONFIRMATION_ENV,
    }
    for line_number, line in enumerate(env_path.read_text(encoding="utf-8-sig").splitlines(), 1):
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        if "=" not in stripped:
            raise ValueError(f"Invalid .env entry on line {line_number}; expected KEY=VALUE.")
        name, value = (part.strip() for part in stripped.split("=", 1))
        if name not in allowed:
            continue
        if len(value) >= 2 and value[0] == value[-1] and value[0] in {"'", '"'}:
            value = value[1:-1]
        if value:
            os.environ.setdefault(name, value)


@dataclass(frozen=True)
class ReviewerConfig:
    reviewer_id: str
    provider: str
    model: str

    @property
    def api_key_env(self) -> str | None:
        return _REVIEWER_ENV.get(self.provider)


class ProviderError(RuntimeError):
    def __init__(
        self,
        message: str,
        *,
        retryable: bool = False,
        retry_after_seconds: float | None = None,
    ) -> None:
        super().__init__(message)
        self.retryable = retryable
        self.retry_after_seconds = retry_after_seconds


class ProviderLimitError(ProviderError):
    pass


def _utc_now() -> str:
    return datetime.now(timezone.utc).isoformat()


def _unique_evaluation_id() -> str:
    return datetime.now(timezone.utc).strftime("ai-assisted-%Y%m%dT%H%M%SZ")


def _inside_package(path: Path, label: str) -> Path:
    resolved = path.resolve()
    try:
        resolved.relative_to(PACKAGE_DIR.resolve())
    except ValueError as error:
        raise ValueError(f"{label} must remain inside {PACKAGE_DIR}") from error
    return resolved


def _write_json(path: Path, value: Any) -> None:
    temporary = path.with_suffix(path.suffix + ".tmp")
    temporary.write_text(
        json.dumps(value, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
    )
    temporary.replace(path)


def _write_csv(path: Path, rows: list[dict[str, Any]], fields: tuple[str, ...]) -> None:
    temporary = path.with_suffix(path.suffix + ".tmp")
    with temporary.open("w", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(fields), extrasaction="ignore")
        writer.writeheader()
        writer.writerows(rows)
    temporary.replace(path)


def _read_csv(path: Path) -> tuple[list[dict[str, str]], list[str]]:
    with path.open(newline="", encoding="utf-8-sig") as stream:
        reader = csv.DictReader(stream)
        if reader.fieldnames is None:
            return [], ["CSV has no header"]
        errors: list[str] = []
        if len(reader.fieldnames) != len(set(reader.fieldnames)):
            errors.append("CSV has duplicate columns")
        missing = sorted(set(REVIEW_FIELDS) - set(reader.fieldnames))
        extra = sorted(set(reader.fieldnames) - set(REVIEW_FIELDS))
        if missing:
            errors.append(f"Missing columns: {', '.join(missing)}")
        if extra:
            errors.append(f"Unexpected columns: {', '.join(extra)}")
        rows = [
            {field: (row.get(field) or "").strip() for field in REVIEW_FIELDS}
            for row in reader
        ]
    return rows, errors


def _resolve_image_path(image_path: str) -> tuple[Path, str]:
    path = Path(image_path).resolve()
    try:
        path.relative_to(REPO_ROOT.resolve())
    except ValueError as error:
        raise ValueError(f"Image path is outside the repository: {image_path}") from error
    mime_type = mimetypes.guess_type(path.name)[0]
    if mime_type not in {"image/jpeg", "image/png", "image/webp", "image/gif"}:
        raise ValueError(f"Unsupported image media type for {image_path}: {mime_type}")
    if not path.is_file():
        raise FileNotFoundError(f"Image not found: {image_path}")
    return path, mime_type


def load_review_inputs(review_package_dir: Path) -> tuple[list[dict[str, str]], dict[str, Any]]:
    review_package_dir = _inside_package(review_package_dir, "Review package directory")
    manifest_path = review_package_dir / "review_manifest.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    entries = manifest.get("records")
    if not isinstance(entries, list) or not entries:
        raise ValueError("Review manifest must contain a non-empty records array")
    seen: set[tuple[str, str, str]] = set()
    for row in entries:
        if not all(row.get(field) for field in ("task", "query_id", "result_id", "result_image_path")):
            raise ValueError("Manifest entry is missing task/query/result identity or result image path")
        if row["task"] not in {"image_to_image", "text_to_image"}:
            raise ValueError(f"Unknown task in review manifest: {row['task']}")
        if row["task"] == "image_to_image" and not row.get("query_image_path"):
            raise ValueError(f"Image query has no query image: {row['query_id']}")
        key = (row["task"], row["query_id"], row["result_id"])
        if key in seen:
            raise ValueError(f"Duplicate query/result key in manifest: {key}")
        seen.add(key)

    image_paths = {
        str(row.get(field) or "")
        for row in entries
        for field in ("query_image_path", "result_image_path")
        if row.get(field)
    }
    for image_path in image_paths:
        _resolve_image_path(image_path)

    for reviewer_id in ("reviewer_1", "reviewer_2"):
        reviewer_csv = review_package_dir / reviewer_id / f"{reviewer_id}.csv"
        rows, errors = _read_csv(reviewer_csv)
        if errors:
            raise ValueError(f"{reviewer_csv.name} schema invalid: {'; '.join(errors)}")
        keys = [(row["task"], row["query_id"], row["result_id"]) for row in rows]
        if len(keys) != len(set(keys)) or set(keys) != seen:
            raise ValueError(f"{reviewer_csv.name} does not match the manifest result pool")
        if any(row["reviewer_id"] not in {"", reviewer_id} for row in rows):
            raise ValueError(f"{reviewer_csv.name} contains a mismatched reviewer ID")
        if any(row["judgment"] and row["judgment"] not in GAINS for row in rows):
            raise ValueError(f"{reviewer_csv.name} contains an unsupported human judgment")
    return entries, manifest


def _safe_image_bytes(image_path: str) -> tuple[str, str]:
    path, mime_type = _resolve_image_path(image_path)
    return mime_type, base64.b64encode(path.read_bytes()).decode("ascii")


def _category_hint(row: dict[str, Any]) -> str:
    category = str(row.get("result_category") or "")
    return category or "not provided"


def build_user_prompt(row: dict[str, Any]) -> str:
    task = row["task"]
    if task == "text_to_image":
        query = f"Exact text query: {row.get('query_text', '')}"
        image_instruction = "The candidate image follows the text."
    else:
        query = "The original query image is shown first."
        image_instruction = "The candidate result image follows the original query image."
    return USER_PROMPT_TEMPLATE.format(
        task=task,
        query=query,
        category=_category_hint(row),
        image_instruction=image_instruction,
        label_guide=JUDGMENT_GUIDE,
    )


def _openai_content(prompt: str, row: dict[str, Any]) -> list[dict[str, Any]]:
    content: list[dict[str, Any]] = [{"type": "text", "text": prompt}]
    if row["task"] == "image_to_image":
        paths = (row["query_image_path"], row["result_image_path"])
        labels = ("Original query image", "Candidate result image")
    else:
        paths = (row["result_image_path"],)
        labels = ("Candidate result image",)
    for path, label in zip(paths, labels):
        mime_type, encoded = _safe_image_bytes(path)
        content.append({"type": "text", "text": label})
        content.append({
            "type": "image_url",
            "image_url": {"url": f"data:{mime_type};base64,{encoded}", "detail": "high"},
        })
    return content


def _anthropic_content(prompt: str, row: dict[str, Any]) -> list[dict[str, Any]]:
    content: list[dict[str, Any]] = [{"type": "text", "text": prompt}]
    if row["task"] == "image_to_image":
        paths = (row["query_image_path"], row["result_image_path"])
        labels = ("Original query image", "Candidate result image")
    else:
        paths = (row["result_image_path"],)
        labels = ("Candidate result image",)
    for path, label in zip(paths, labels):
        mime_type, encoded = _safe_image_bytes(path)
        content.extend([
            {"type": "text", "text": label},
            {
                "type": "image",
                "source": {"type": "base64", "media_type": mime_type, "data": encoded},
            },
        ])
    return content


def _image_paths(row: dict[str, Any]) -> tuple[tuple[str, str], ...]:
    if row["task"] == "image_to_image":
        return (
            (row["query_image_path"], "Original query image"),
            (row["result_image_path"], "Candidate result image"),
        )
    return ((row["result_image_path"], "Candidate result image"),)


def _gemini_parts(prompt: str, row: dict[str, Any]) -> list[dict[str, Any]]:
    parts: list[dict[str, Any]] = [{"text": prompt}]
    for path, label in _image_paths(row):
        mime_type, encoded = _safe_image_bytes(path)
        parts.extend([
            {"text": label},
            {"inlineData": {"mimeType": mime_type, "data": encoded}},
        ])
    return parts


def build_provider_payload(
    config: ReviewerConfig,
    row: dict[str, Any],
) -> tuple[str, dict[str, Any]]:
    prompt = build_user_prompt(row)
    if config.provider == "openai":
        payload = {
            "model": config.model,
            "messages": [
                {"role": "system", "content": SYSTEM_PROMPT},
                {"role": "user", "content": _openai_content(prompt, row)},
            ],
            "response_format": {"type": "json_object"},
            "max_tokens": 300,
        }
        url = "https://api.openai.com/v1/chat/completions"
    elif config.provider == "anthropic":
        payload = {
            "model": config.model,
            "system": SYSTEM_PROMPT,
            "messages": [{"role": "user", "content": _anthropic_content(prompt, row)}],
            "max_tokens": 300,
        }
        url = "https://api.anthropic.com/v1/messages"
    elif config.provider == "gemini":
        payload = {
            "model": config.model,
            "systemInstruction": {"parts": [{"text": SYSTEM_PROMPT}]},
            "contents": [{
                "role": "user",
                "parts": _gemini_parts(prompt, row),
            }],
            "generationConfig": {
                "temperature": 0,
                "maxOutputTokens": 300,
                "responseMimeType": "application/json",
            },
        }
        url = (
            "https://generativelanguage.googleapis.com/v1beta/models/"
            f"{config.model}:generateContent"
        )
    elif config.provider == "openrouter":
        payload = {
            "model": config.model,
            "messages": [
                {"role": "system", "content": SYSTEM_PROMPT},
                {"role": "user", "content": _openai_content(prompt, row)},
            ],
            "response_format": {"type": "json_object"},
            "max_tokens": 300,
            "temperature": 0,
            "provider": {
                "allow_fallbacks": False,
            },
        }
        url = "https://openrouter.ai/api/v1/chat/completions"
    else:
        raise ValueError(f"Unsupported provider: {config.provider}")
    return url, payload


def build_provider_request(
    config: ReviewerConfig,
    row: dict[str, Any],
    api_key: str | None,
) -> urllib.request.Request:
    url, payload = build_provider_payload(config, row)
    headers = {"Content-Type": "application/json"}
    if config.provider in {"openai", "openrouter"}:
        if not api_key:
            raise ValueError(f"{_REVIEWER_ENV[config.provider]} is required for requests")
        headers["Authorization"] = "Bearer " + api_key
    elif config.provider == "anthropic":
        if not api_key:
            raise ValueError("ANTHROPIC_API_KEY is required for Anthropic requests")
        headers["x-api-key"] = api_key
        headers["anthropic-version"] = "2023-06-01"
    elif config.provider == "gemini":
        if not api_key:
            raise ValueError("GEMINI_API_KEY is required for Gemini requests")
        headers["x-goog-api-key"] = api_key
    else:
        raise ValueError(f"Unsupported provider: {config.provider}")
    return urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers=headers,
        method="POST",
    )

def _retry_after_seconds(headers: Any) -> float | None:
    value = headers.get("Retry-After") if headers is not None else None
    if value is None:
        return None
    try:
        return max(0.0, float(value))
    except (TypeError, ValueError):
        return None


def _post_json(request: urllib.request.Request, timeout: float) -> dict[str, Any]:
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            payload = json.loads(response.read().decode("utf-8"))
    except urllib.error.HTTPError as error:
        status = int(error.code)
        if status in {401, 402, 403, 429}:
            raise ProviderLimitError(
                f"Provider quota, access, or rate limit reached (HTTP {status}); "
                "requests stopped without retry or fallback."
            ) from None
        raise ProviderError(
            f"Provider returned HTTP {status}",
            retryable=status >= 500,
            retry_after_seconds=_retry_after_seconds(error.headers),
        ) from None
    except (urllib.error.URLError, TimeoutError, OSError) as error:
        raise ProviderError(
            f"Provider transport failed ({type(error).__name__})",
            retryable=True,
        ) from None
    except (UnicodeDecodeError, json.JSONDecodeError) as error:
        raise ProviderError(
            f"Provider returned invalid JSON ({type(error).__name__})"
        ) from None
    if not isinstance(payload, dict):
        raise ProviderError("Provider response must be a JSON object")
    return payload


def _check_provider_error(provider: str, response: dict[str, Any]) -> None:
    error = response.get("error")
    if not isinstance(error, dict):
        return
    status = str(error.get("status", "")).upper()
    code = error.get("code")
    try:
        numeric_code = int(code)
    except (TypeError, ValueError):
        numeric_code = None
    if status in {"RESOURCE_EXHAUSTED", "RATE_LIMIT_EXCEEDED"} or numeric_code in {
        401, 402, 403, 429,
    }:
        raise ProviderLimitError(
            f"{provider} quota or rate limit reached; requests stopped without retry or fallback."
        )
    raise ProviderError(f"{provider} rejected the request; error details omitted from logs")


def _response_text(provider: str, response: dict[str, Any]) -> tuple[str, str]:
    if provider == "openai":
        try:
            text = response["choices"][0]["message"]["content"]
            model_version = str(response.get("model") or "")
        except (KeyError, IndexError, TypeError) as error:
            raise ProviderError(f"OpenAI response missing content ({type(error).__name__})") from None
    elif provider == "anthropic":
        try:
            blocks = response["content"]
            text = "\n".join(
                str(block["text"]) for block in blocks
                if isinstance(block, dict) and block.get("type") == "text"
            )
            model_version = str(response.get("model") or "")
        except (KeyError, TypeError) as error:
            raise ProviderError(f"Anthropic response missing content ({type(error).__name__})") from None
    elif provider == "gemini":
        try:
            candidates = response["candidates"]
            parts = candidates[0]["content"]["parts"]
            text = "\n".join(
                str(part["text"])
                for part in parts
                if isinstance(part, dict) and isinstance(part.get("text"), str)
            )
            model_version = str(response.get("modelVersion") or "")
        except (KeyError, IndexError, TypeError) as error:
            raise ProviderError(f"Gemini response missing content ({type(error).__name__})") from None
    elif provider == "openrouter":
        try:
            text = response["choices"][0]["message"]["content"]
            model_version = str(response.get("model") or "")
        except (KeyError, IndexError, TypeError) as error:
            raise ProviderError(
                f"OpenRouter response missing content ({type(error).__name__})"
            ) from None
    else:
        raise ValueError(f"Unsupported provider: {provider}")
    if not isinstance(text, str) or not text.strip():
        raise ProviderError("Provider returned empty judgment content")
    return text, model_version


def parse_judgment(text: str) -> dict[str, Any]:
    try:
        parsed = json.loads(text)
    except json.JSONDecodeError as error:
        raise ProviderError(f"Judgment was not valid JSON (line {error.lineno})") from None
    if not isinstance(parsed, dict):
        raise ProviderError("Judgment JSON must be an object")
    judgment = parsed.get("judgment")
    confidence = parsed.get("confidence")
    explanation = parsed.get("explanation")
    uncertain = parsed.get("uncertain")
    if judgment not in LABELS:
        raise ProviderError("Judgment label is not one of the permitted labels")
    if isinstance(confidence, bool) or not isinstance(confidence, (int, float)):
        raise ProviderError("Judgment confidence must be a number from 0 to 1")
    if not math.isfinite(float(confidence)) or not 0 <= float(confidence) <= 1:
        raise ProviderError("Judgment confidence must be a finite number from 0 to 1")
    if not isinstance(explanation, str) or not explanation.strip() or len(explanation) > 500:
        raise ProviderError("Judgment explanation must be 1 to 500 characters")
    if not isinstance(uncertain, bool):
        raise ProviderError("Judgment uncertain flag must be boolean")
    return {
        "judgment": judgment,
        "confidence": float(confidence),
        "explanation": explanation.strip(),
        "uncertain": uncertain,
    }


def request_judgment(
    config: ReviewerConfig,
    row: dict[str, Any],
    api_key: str | None,
    timeout: float,
) -> tuple[dict[str, Any], str]:
    request = build_provider_request(config, row, api_key)
    response = _post_json(request, timeout)
    _check_provider_error(config.provider, response)
    text, model_version = _response_text(config.provider, response)
    return parse_judgment(text), model_version or config.model


def stable_judgment_id(row: dict[str, Any], config: ReviewerConfig) -> str:
    identity = {
        "task": row["task"],
        "query_id": row["query_id"],
        "result_id": row["result_id"],
        "reviewer_id": config.reviewer_id,
        "provider": config.provider,
        "model": config.model,
        "prompt_version": PROMPT_VERSION,
    }
    stable = json.dumps(identity, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(stable.encode("utf-8")).hexdigest()


def _read_jsonl(path: Path) -> list[dict[str, Any]]:
    if not path.is_file():
        return []
    records: list[dict[str, Any]] = []
    with path.open(encoding="utf-8") as stream:
        for line_number, line in enumerate(stream, start=1):
            if line.strip():
                value = json.loads(line)
                if not isinstance(value, dict):
                    raise ValueError(f"Invalid record in {path.name} line {line_number}")
                records.append(value)
    return records


def _append_jsonl(path: Path, record: dict[str, Any]) -> None:
    with path.open("a", encoding="utf-8") as stream:
        stream.write(json.dumps(record, ensure_ascii=False) + "\n")
        stream.flush()
        os.fsync(stream.fileno())


def _record_from_result(
    source: dict[str, Any],
    config: ReviewerConfig,
    stable_id: str,
    status: str,
    attempts: int,
    *,
    judgment: dict[str, Any] | None = None,
    model_version: str = "",
    error: str = "",
) -> dict[str, Any]:
    record = {
        "stable_judgment_id": stable_id,
        "task": source["task"],
        "query_id": source["query_id"],
        "query_text": source.get("query_text", ""),
        "query_image_path": source.get("query_image_path", ""),
        "result_id": source["result_id"],
        "result_image_path": source["result_image_path"],
        "result_category": source.get("result_category", ""),
        "ranking_positions": source["ranking_positions"],
        "reviewer_id": config.reviewer_id,
        "provider": config.provider,
        "model": config.model,
        "model_version": model_version,
        "prompt_version": PROMPT_VERSION,
        "timestamp_utc": _utc_now(),
        "status": status,
        "judgment": judgment["judgment"] if judgment else "",
        "confidence": judgment["confidence"] if judgment else "",
        "explanation": judgment["explanation"] if judgment else "",
        "uncertain": judgment["uncertain"] if judgment else "",
        "attempt_count": attempts,
        "error": error,
    }
    return record


def _latest_by_id(records: list[dict[str, Any]]) -> dict[str, dict[str, Any]]:
    latest: dict[str, dict[str, Any]] = {}
    for record in records:
        stable_id = str(record.get("stable_judgment_id") or "")
        if not stable_id:
            raise ValueError("AI result log record has no stable_judgment_id")
        latest[stable_id] = record
    return latest


def _write_reviewer_csv(
    evaluation_dir: Path,
    reviewer_id: str,
    entries: list[dict[str, Any]],
    latest: dict[str, dict[str, Any]],
    config: ReviewerConfig,
) -> None:
    rows = []
    for entry in entries:
        record = latest.get(stable_judgment_id(entry, config))
        if record:
            rows.append(record)
    _write_csv(evaluation_dir / f"{reviewer_id}.csv", rows, AI_OUTPUT_FIELDS)


def _provider_configurations(
    reviewer_1_provider: str,
    reviewer_1_model: str,
    reviewer_2_provider: str,
    reviewer_2_model: str,
) -> tuple[ReviewerConfig, ReviewerConfig]:
    if reviewer_1_provider not in _PROVIDERS or reviewer_2_provider not in _PROVIDERS:
        raise ValueError(f"Providers must be among: {', '.join(_PROVIDERS)}")
    if not reviewer_1_model.strip() or not reviewer_2_model.strip():
        raise ValueError("Both model names must be configured")
    if reviewer_1_provider == reviewer_2_provider:
        raise ValueError(
            "Reviewers must use different providers to keep their judgments independent."
        )
    for provider, model in (
        (reviewer_1_provider, reviewer_1_model.strip()),
        (reviewer_2_provider, reviewer_2_model.strip()),
    ):
        if provider == "gemini" and model not in GEMINI_FREE_MODELS:
            raise ValueError(
                f"Gemini model must be in the verified free-tier allowlist: "
                f"{', '.join(sorted(GEMINI_FREE_MODELS))}"
            )
        if provider == "openrouter" and not model.endswith(":free"):
            raise ValueError(
                "OpenRouter model must use a :free model ID; paid models are rejected."
            )
    return (
        ReviewerConfig("ai_reviewer_1", reviewer_1_provider, reviewer_1_model.strip()),
        ReviewerConfig("ai_reviewer_2", reviewer_2_provider, reviewer_2_model.strip()),
    )


def _prompt_document() -> str:
    return (
        f"# Prompt {PROMPT_VERSION}\n\n## System prompt\n\n{SYSTEM_PROMPT}\n\n"
        f"## User-message template\n\n{USER_PROMPT_TEMPLATE}\n\n"
        f"## Judgment definitions\n\n{JUDGMENT_GUIDE}"
    )


def create_evaluation(
    review_package_dir: Path,
    output_dir: Path | None = None,
) -> Path:
    entries, source_manifest = load_review_inputs(review_package_dir)
    if output_dir is None:
        output_dir = PACKAGE_DIR / "results" / _unique_evaluation_id()
    output_dir = _inside_package(output_dir, "AI evaluation output directory")
    output_dir.mkdir(parents=True, exist_ok=False)
    _write_json(output_dir / "input_manifest.json", source_manifest)
    prompt_path = output_dir / "prompt.md"
    prompt_path.write_text(_prompt_document(), encoding="utf-8")
    metadata = {
        "status": "awaiting_provider_configuration",
        "created_utc": _utc_now(),
        "evaluation_id": output_dir.name,
        "source_review_package_id": review_package_dir.name,
        "benchmark_run_id": source_manifest.get("benchmark_run_id"),
        "source_benchmark_run_id": source_manifest.get("source_benchmark_run_id"),
        "source_manifest": str(
            (_inside_package(review_package_dir, "Review package directory") / "review_manifest.json")
        ),
        "model_id": source_manifest.get("model_id"),
        "model_revision": source_manifest.get("model_revision"),
        "expected_records": len(entries),
        "request_count_estimate_without_retries": len(entries) * 2,
        "minimum_serial_rate_limit_seconds": FREE_PROVIDER_MIN_RATE_LIMIT_SECONDS,
        "cost_estimate": None,
        "task_coverage": {
            task: {
                "query_count": len({row["query_id"] for row in entries if row["task"] == task}),
                "result_pairs": sum(row["task"] == task for row in entries),
            }
            for task in ("image_to_image", "text_to_image")
        },
        "reviewer_configs": {},
        "prompt_version": PROMPT_VERSION,
        "prompt_sha256": hashlib.sha256(prompt_path.read_bytes()).hexdigest(),
        "label_mapping": GAINS,
        "review_fields": list(REVIEW_FIELDS),
        "source_guide_label_note": (
            "The older benchmark human_review_guide.md says 'Irrelevant'; "
            "this pipeline follows the current independent-review schema's exact label 'Not relevant'."
        ),
        "providers_supported": {
            **{
                provider: {"credential_environment_variable": key_env}
                for provider, key_env in _REVIEWER_ENV.items()
            },
        },
        "pilot_required_before_full_evaluation": True,
        "pilot_pairs_per_task_per_reviewer": PILOT_PAIRS_PER_TASK,
        "pilot_total_request_cap": PILOT_TOTAL_REQUEST_CAP,
        "provider_min_rate_limit_seconds": FREE_PROVIDER_MIN_RATE_LIMIT_SECONDS,
        "quota_or_rate_limit_policy": "stop immediately without retry or model fallback",
        "provider_credentials_present_at_prepare": {
            key_env: bool(os.environ.get(key_env))
            for key_env in _REVIEWER_ENV.values()
        },
        "judgment_attempts": 0,
        "image_embeddings_modified": False,
        "benchmark_artifacts_modified": False,
    }
    _write_json(output_dir / "run_metadata.json", metadata)
    _write_json(output_dir / "ai_metrics.json", {
        "status": "awaiting_ai_reviews",
        "metrics_calculated": False,
        "reason": "AI reviewers have not been run.",
        "image_to_image": None,
        "text_to_image": None,
    })
    _write_json(output_dir / "pilot_validation.json", {
        "status": "awaiting_pilot",
        "expected_pairs_per_task_per_reviewer": PILOT_PAIRS_PER_TASK,
        "expected_requests_total": PILOT_TOTAL_REQUEST_CAP,
        "full_run_allowed": False,
    })
    _write_json(output_dir / "reviewer_agreement.json", {
        "status": "awaiting_ai_reviews",
        "by_task": None,
    })
    (output_dir / "reviewer_agreement.md").write_text(
        "# AI reviewer agreement\n\nStatus: awaiting_ai_reviews.\n\n"
        "No AI outputs are available. AI judgments are experimental estimates, "
        "not human ground truth.\n",
        encoding="utf-8",
    )
    (output_dir / "disagreements.csv").write_text(
        ",".join(AGREEMENT_FIELDS) + "\n", encoding="utf-8"
    )
    (output_dir / "low_confidence.csv").write_text(
        ",".join(AI_OUTPUT_FIELDS) + "\n", encoding="utf-8"
    )
    (output_dir / "human_verification_sample.csv").write_text(
        ",".join(HUMAN_SAMPLE_FIELDS) + "\n",
        encoding="utf-8",
    )
    for reviewer_id in ("ai_reviewer_1", "ai_reviewer_2"):
        _write_csv(output_dir / f"{reviewer_id}.csv", [], AI_OUTPUT_FIELDS)
    write_evaluation_report(output_dir, metadata, None)
    return output_dir


def _load_metadata(evaluation_dir: Path) -> dict[str, Any]:
    evaluation_dir = _inside_package(evaluation_dir, "AI evaluation directory")
    metadata_path = evaluation_dir / "run_metadata.json"
    if not metadata_path.is_file():
        raise FileNotFoundError(f"AI evaluation metadata is missing: {metadata_path}")
    return json.loads(metadata_path.read_text(encoding="utf-8"))


def _ensure_configs(
    metadata: dict[str, Any],
    configs: tuple[ReviewerConfig, ReviewerConfig],
) -> None:
    expected = {config.reviewer_id: asdict(config) for config in configs}
    existing = metadata.get("reviewer_configs") or {}
    if existing and existing != expected:
        raise ValueError(
            "Reviewer provider/model configuration differs from this evaluation. "
            "Use the same values to resume or prepare a new timestamped evaluation."
        )
    metadata["reviewer_configs"] = expected
    metadata["status"] = "running"


def _select_pilot_entries(entries: list[dict[str, Any]]) -> list[dict[str, Any]]:
    selected: list[dict[str, Any]] = []
    for task in ("text_to_image", "image_to_image"):
        seen_queries: set[str] = set()
        task_entries = [entry for entry in entries if entry.get("task") == task]
        for entry in task_entries:
            query_id = str(entry["query_id"])
            if query_id in seen_queries:
                continue
            selected.append(entry)
            seen_queries.add(query_id)
            if len(seen_queries) == PILOT_PAIRS_PER_TASK:
                break
        if len(seen_queries) != PILOT_PAIRS_PER_TASK:
            raise ValueError(
                f"Pilot requires {PILOT_PAIRS_PER_TASK} distinct queries for {task}; "
                f"found {len(seen_queries)}."
            )
    return selected


def _run_reviewer(
    evaluation_dir: Path,
    entries: list[dict[str, Any]],
    config: ReviewerConfig,
    api_key: str | None,
    *,
    rate_limit_seconds: float,
    timeout: float,
    max_retries: int,
    batch_size: int,
    retry_failed: bool,
    limit: int | None,
    request_limit: int | None = None,
    request_fn: Callable[
        [ReviewerConfig, dict[str, Any], str | None, float],
        tuple[dict[str, Any], str],
    ] = request_judgment,
) -> tuple[int, int, int, int]:
    log_path = evaluation_dir / f"{config.reviewer_id}.jsonl"
    history = _read_jsonl(log_path)
    latest = _latest_by_id(history)
    selected_entries = entries[:limit] if limit is not None else entries
    succeeded = sum(
        latest.get(stable_judgment_id(entry, config), {}).get("status") == "completed"
        for entry in selected_entries
    )
    failed = 0
    skipped_failed = 0
    requests_attempted = 0
    last_request_at = 0.0
    pending_count = 0
    quota_error: ProviderLimitError | None = None
    for index, entry in enumerate(selected_entries):
        if request_limit is not None and requests_attempted >= request_limit:
            break
        stable_id = stable_judgment_id(entry, config)
        previous = latest.get(stable_id)
        if previous and previous.get("status") == "completed":
            continue
        if previous and previous.get("status") == "failed" and not retry_failed:
            skipped_failed += 1
            continue
        attempt_start = int(previous.get("attempt_count", 0)) if previous else 0
        if previous and previous.get("status") == "failed":
            LOGGER.warning(
                "%s: preserving prior failed attempt for %s; explicit retry requested",
                config.reviewer_id,
                stable_id[:12],
            )
        result: dict[str, Any] | None = None
        model_version = ""
        error_message = ""
        attempts = 0
        for retry_index in range(max_retries + 1):
            if request_limit is not None and requests_attempted >= request_limit:
                break
            attempts = attempt_start + retry_index + 1
            wait = rate_limit_seconds - (time.monotonic() - last_request_at)
            if last_request_at and wait > 0:
                time.sleep(wait)
            try:
                requests_attempted += 1
                result, model_version = request_fn(config, entry, api_key, timeout)
                last_request_at = time.monotonic()
                error_message = ""
                break
            except ProviderLimitError as error:
                last_request_at = time.monotonic()
                error_message = str(error)
                quota_error = error
                break
            except ProviderError as error:
                last_request_at = time.monotonic()
                error_message = str(error)
                if not error.retryable or retry_index >= max_retries:
                    break
                delay = error.retry_after_seconds
                if delay is None:
                    delay = min(60.0, 2.0 ** retry_index)
                LOGGER.warning(
                    "%s request failed (%s); retrying after %.1f seconds",
                    config.reviewer_id,
                    error_message,
                    delay,
                )
                time.sleep(delay)
            except (OSError, ValueError) as error:
                error_message = f"Input validation failed ({type(error).__name__}): {error}"
                break
        status = "completed" if result is not None else "failed"
        record = _record_from_result(
            entry,
            config,
            stable_id,
            status,
            attempts,
            judgment=result,
            model_version=model_version,
            error=error_message,
        )
        _append_jsonl(log_path, record)
        latest[stable_id] = record
        if status == "completed":
            succeeded += 1
        else:
            failed += 1
            LOGGER.error(
                "%s judgment failed for %s; error recorded, no label substituted",
                config.reviewer_id,
                stable_id[:12],
            )
        pending_count += 1
        if pending_count % batch_size == 0:
            _write_reviewer_csv(evaluation_dir, config.reviewer_id, selected_entries, latest, config)
            LOGGER.info(
                "%s progress: %d/%d succeeded, %d failed, %d prior failures not retried",
                config.reviewer_id,
                succeeded,
                len(selected_entries),
                failed,
                skipped_failed,
            )
        if (index + 1) % batch_size == 0:
            LOGGER.info("%s processed manifest batch ending at %d", config.reviewer_id, index + 1)
        if quota_error is not None:
            break
    _write_reviewer_csv(evaluation_dir, config.reviewer_id, selected_entries, latest, config)
    if quota_error is not None:
        raise quota_error
    return succeeded, failed, skipped_failed, requests_attempted


def run_evaluation(
    evaluation_dir: Path,
    *,
    reviewer_1_provider: str,
    reviewer_1_model: str,
    reviewer_2_provider: str,
    reviewer_2_model: str,
    execute: bool,
    rate_limit_seconds: float = FREE_PROVIDER_MIN_RATE_LIMIT_SECONDS,
    timeout: float = 90.0,
    max_retries: int = FREE_PROVIDER_MAX_RETRIES,
    batch_size: int = 25,
    retry_failed: bool = False,
    limit: int | None = None,
    task: str | None = None,
    pilot: bool = False,
    confirm_full: bool = False,
) -> dict[str, Any]:
    if not execute:
        raise ValueError(
            "No provider request was sent. Re-run with --execute after reviewing "
            "hosted image-sharing and billing implications."
        )
    if rate_limit_seconds < 0 or timeout <= 0 or max_retries < 0 or batch_size < 1:
        raise ValueError("Rate, timeout, retry, and batch settings are outside valid ranges")
    if pilot == confirm_full:
        raise ValueError("Select exactly one execution mode: pilot or explicit full evaluation.")
    configs = _provider_configurations(
        reviewer_1_provider, reviewer_1_model, reviewer_2_provider, reviewer_2_model
    )
    if pilot:
        if (
            configs[0].provider != "gemini"
            or configs[1].provider != "openrouter"
        ):
            raise ValueError(
                "The pilot requires Reviewer 1=Gemini and Reviewer 2=OpenRouter."
            )
        if task is not None or limit is not None:
            raise ValueError("The fixed pilot selects both tasks; do not use --task or --limit.")
        if retry_failed or max_retries != FREE_PROVIDER_MAX_RETRIES:
            raise ValueError("The pilot uses zero retries and does not retry failed judgments.")
        if rate_limit_seconds < FREE_PROVIDER_MIN_RATE_LIMIT_SECONDS:
            raise ValueError(
                f"Free-provider runs require --rate-limit-seconds >= "
                f"{FREE_PROVIDER_MIN_RATE_LIMIT_SECONDS:g}."
            )
    elif (
        task is not None
        or limit is not None
        or rate_limit_seconds < FREE_PROVIDER_MIN_RATE_LIMIT_SECONDS
    ):
        raise ValueError(
            "The explicit full evaluation must cover the complete pool and use a "
            f"rate limit of at least {FREE_PROVIDER_MIN_RATE_LIMIT_SECONDS:g} seconds."
        )
    if os.environ.get(GEMINI_FREE_TIER_CONFIRMATION_ENV) != "I_AM_USING_FREE_TIER_ONLY":
        raise ValueError(
            f"Before uploading images, set {GEMINI_FREE_TIER_CONFIRMATION_ENV}="
            "I_AM_USING_FREE_TIER_ONLY after confirming the Gemini project is "
            "using only the free tier and has no billing enabled."
        )
    keys: dict[str, str | None] = {}
    for config in configs:
        if config.api_key_env is None:
            keys[config.reviewer_id] = None
            continue
        key = os.environ.get(config.api_key_env, "")
        if not key:
            raise ValueError(
                f"Missing {config.api_key_env}; set it in the benchmark-local .env "
                "or process environment. "
                "The evaluator never reads credentials from source code or writes "
                "them to evaluation outputs."
            )
        keys[config.reviewer_id] = key
    evaluation_dir = _inside_package(evaluation_dir, "AI evaluation directory")
    metadata = _load_metadata(evaluation_dir)
    manifest = json.loads((evaluation_dir / "input_manifest.json").read_text(encoding="utf-8"))
    all_entries = manifest.get("records")
    if not isinstance(all_entries, list) or not all_entries:
        raise ValueError("AI input manifest has no records")
    if pilot:
        entries = _select_pilot_entries(all_entries)
    else:
        pilot_path = evaluation_dir / "pilot_validation.json"
        if not pilot_path.is_file():
            raise ValueError("A successful pilot is required before full evaluation.")
        pilot_validation = json.loads(pilot_path.read_text(encoding="utf-8"))
        if pilot_validation.get("status") != "passed" or not pilot_validation.get("full_run_allowed"):
            raise ValueError("The pilot has not passed validation; full evaluation is blocked.")
        entries = all_entries
    if not entries:
        raise ValueError("No manifest entries match the requested task")
    _ensure_configs(metadata, configs)
    metadata["execution_settings"] = {
        "rate_limit_seconds": rate_limit_seconds,
        "timeout_seconds": timeout,
        "max_retries": FREE_PROVIDER_MAX_RETRIES if pilot else max_retries,
        "batch_size": batch_size,
        "retry_failed_requires_explicit_flag": True,
        "selected_task": "pilot_both_tasks" if pilot else "all",
        "limit_per_reviewer": None if pilot else len(all_entries),
        "mode": "pilot" if pilot else "full",
        "request_cap": PILOT_TOTAL_REQUEST_CAP if pilot else len(all_entries) * 2,
        "last_started_utc": _utc_now(),
    }
    metadata["provider_requests_authorized_by_execution_flag"] = True
    metadata["external_data_transfer_approved_by_execution_flag"] = True
    metadata["gemini_free_tier_confirmation_present"] = bool(
        os.environ.get(GEMINI_FREE_TIER_CONFIRMATION_ENV)
    )
    _write_json(evaluation_dir / "run_metadata.json", metadata)
    outcomes: dict[str, Any] = {}
    request_cap = PILOT_TOTAL_REQUEST_CAP if pilot else len(all_entries) * 2
    requests_already_made = sum(
        int(record.get("attempt_count", 0))
        for config in configs
        for record in _latest_by_id(
            _read_jsonl(evaluation_dir / f"{config.reviewer_id}.jsonl")
        ).values()
    )
    if requests_already_made > request_cap:
        raise ValueError("Recorded provider requests already exceed this evaluation's hard cap.")
    remaining_request_budget = request_cap - requests_already_made
    try:
        for config in configs:
            reviewer_outcome = dict(zip(
                ("completed", "failed", "previous_failures_not_retried", "requests_attempted"),
                _run_reviewer(
                    evaluation_dir,
                    entries,
                    config,
                    keys[config.reviewer_id],
                    rate_limit_seconds=rate_limit_seconds,
                    timeout=timeout,
                    max_retries=FREE_PROVIDER_MAX_RETRIES if pilot else max_retries,
                    batch_size=batch_size,
                    retry_failed=retry_failed,
                    limit=None,
                    request_limit=remaining_request_budget,
                ),
            ))
            outcomes[config.reviewer_id] = reviewer_outcome
            remaining_request_budget -= reviewer_outcome["requests_attempted"]
            _write_json(evaluation_dir / "run_metadata.json", metadata)
    except ProviderLimitError as error:
        metadata["status"] = "stopped_on_provider_limit"
        metadata["last_finished_utc"] = _utc_now()
        metadata["provider_stop_reason"] = str(error)
        metadata["judgment_attempts"] = sum(
            int(record.get("attempt_count", 0))
            for config in configs
            for record in _latest_by_id(
                _read_jsonl(evaluation_dir / f"{config.reviewer_id}.jsonl")
            ).values()
        )
        metadata["request_budget_remaining"] = max(
            0, request_cap - metadata["judgment_attempts"]
        )
        if pilot:
            pilot_validation = {
                "status": "blocked",
                "full_run_allowed": False,
                "expected_pairs_per_task_per_reviewer": PILOT_PAIRS_PER_TASK,
                "expected_requests_total": PILOT_TOTAL_REQUEST_CAP,
                "stop_reason": str(error),
            }
            _write_json(evaluation_dir / "pilot_validation.json", pilot_validation)
        _write_json(evaluation_dir / "run_metadata.json", metadata)
        write_evaluation_report(evaluation_dir, metadata, None)
        raise
    latest, problems = _collect_completed(evaluation_dir, entries, configs)
    del latest
    if pilot:
        completed: dict[str, int] = {}
        _, pilot_problems = _collect_completed(evaluation_dir, entries, configs)
        for config in configs:
            rows = _latest_by_id(_read_jsonl(evaluation_dir / f"{config.reviewer_id}.jsonl"))
            expected_ids = {stable_judgment_id(entry, config) for entry in entries}
            completed[config.reviewer_id] = sum(
                rows.get(stable_id, {}).get("status") == "completed"
                for stable_id in expected_ids
            )
        request_count = sum(
            int(record.get("attempt_count", 0))
            for config in configs
            for record in _latest_by_id(
                _read_jsonl(evaluation_dir / f"{config.reviewer_id}.jsonl")
            ).values()
        )
        passed = (
            not pilot_problems
            and all(count == PILOT_REQUESTS_PER_REVIEWER for count in completed.values())
            and request_count <= PILOT_TOTAL_REQUEST_CAP
        )
        pilot_validation = {
            "status": "passed" if passed else "failed_validation",
            "full_run_allowed": passed,
            "expected_pairs_per_task_per_reviewer": PILOT_PAIRS_PER_TASK,
            "expected_requests_total": PILOT_TOTAL_REQUEST_CAP,
            "requests_attempted": request_count,
            "completed_judgments_per_reviewer": completed,
            "missing_or_invalid_judgments": pilot_problems,
            "reviewer_configs": metadata["reviewer_configs"],
            "validated_utc": _utc_now(),
        }
        _write_json(evaluation_dir / "pilot_validation.json", pilot_validation)
        metadata["status"] = "pilot_passed" if passed else "pilot_failed_validation"
        metadata["full_run_allowed"] = passed
    else:
        metadata["status"] = "completed" if not problems else "partial_or_failed"
        metadata["full_evaluation_completed"] = not problems
    metadata["last_finished_utc"] = _utc_now()
    latest_call_events = [
        _latest_by_id(_read_jsonl(evaluation_dir / f"{config.reviewer_id}.jsonl"))
        for config in configs
    ]
    metadata["judgment_attempts"] = sum(
        int(record.get("attempt_count", 0))
        for latest in latest_call_events
        for record in latest.values()
    )
    metadata["request_budget_remaining"] = max(
        0, request_cap - metadata["judgment_attempts"]
    )
    _write_json(evaluation_dir / "run_metadata.json", metadata)
    if pilot:
        write_evaluation_report(evaluation_dir, metadata, None)
    LOGGER.info("AI evaluation run finished: %s", outcomes)
    if pilot:
        return {"pilot_validation": pilot_validation, "reviewers": outcomes}
    return outcomes


def _weighted_kappa(first: list[int], second: list[int], categories: int) -> float | None:
    if len(first) != len(second) or not first:
        return None
    observed = [[0] * categories for _ in range(categories)]
    for left, right in zip(first, second):
        observed[left][right] += 1
    total = len(first)
    expected_counts = [[0.0] * categories for _ in range(categories)]
    row_totals = [sum(row) for row in observed]
    column_totals = [
        sum(observed[i][j] for i in range(categories)) for j in range(categories)
    ]
    for i in range(categories):
        for j in range(categories):
            expected_counts[i][j] = row_totals[i] * column_totals[j] / total
    denominator = float((categories - 1) ** 2)
    observed_disagreement = sum(
        ((i - j) ** 2 / denominator) * observed[i][j]
        for i in range(categories) for j in range(categories)
    ) / total
    expected_disagreement = sum(
        ((i - j) ** 2 / denominator) * expected_counts[i][j]
        for i in range(categories) for j in range(categories)
    ) / total
    if expected_disagreement == 0:
        return None
    return 1.0 - observed_disagreement / expected_disagreement


def _binary_kappa(first: list[int], second: list[int]) -> float | None:
    if len(first) != len(second) or not first:
        return None
    n = len(first)
    observed = sum(left == right for left, right in zip(first, second)) / n
    first_positive = sum(first)
    second_positive = sum(second)
    expected = (
        first_positive * second_positive
        + (n - first_positive) * (n - second_positive)
    ) / (n * n)
    if expected == 1:
        return None
    return (observed - expected) / (1 - expected)


def _agreement(
    entries: list[dict[str, Any]],
    first_records: dict[str, dict[str, Any]],
    second_records: dict[str, dict[str, Any]],
) -> dict[str, Any]:
    results: dict[str, Any] = {}
    label_to_grade = {label: index for index, label in enumerate(LABELS)}
    first_by_pair = _records_by_pair(first_records)
    second_by_pair = _records_by_pair(second_records)
    for task in ("image_to_image", "text_to_image"):
        paired = [
            entry for entry in entries
            if entry["task"] == task
            and _entry_pair(entry) in first_by_pair
            and _entry_pair(entry) in second_by_pair
        ]
        left_labels = [
            first_by_pair[_entry_pair(entry)]["judgment"]
            for entry in paired
        ]
        right_labels = [
            second_by_pair[_entry_pair(entry)]["judgment"]
            for entry in paired
        ]
        left_grades = [label_to_grade[label] for label in left_labels]
        right_grades = [label_to_grade[label] for label in right_labels]
        raw = (
            sum(left == right for left, right in zip(left_labels, right_labels)) / len(paired)
            if paired else None
        )
        left_binary = [int(label in {"Highly relevant", "Relevant"}) for label in left_labels]
        right_binary = [int(label in {"Highly relevant", "Relevant"}) for label in right_labels]
        results[task] = {
            "paired_judgments": len(paired),
            "raw_agreement": raw,
            "raw_agreement_percent": raw * 100 if raw is not None else None,
            "binary_relevance_cohen_kappa": _binary_kappa(left_binary, right_binary),
            "quadratic_weighted_ordinal_cohen_kappa": _weighted_kappa(
                left_grades, right_grades, len(LABELS)
            ),
            "different_label_count": sum(
                left != right for left, right in zip(left_labels, right_labels)
            ),
        }
    return results


def _entry_pair(entry: dict[str, Any]) -> tuple[str, str, str]:
    return (entry["task"], entry["query_id"], entry["result_id"])


def _records_by_pair(
    records: dict[str, dict[str, Any]],
) -> dict[tuple[str, str, str], dict[str, Any]]:
    return {
        _entry_pair(record): record
        for record in records.values()
        if record.get("status") == "completed" and record.get("judgment") in GAINS
    }


def _ndcg(grades: list[int], cutoff: int, ideal_grades: list[int]) -> float:
    gains = [2 ** grade - 1 for grade in grades[:cutoff]]
    dcg = sum(gain / math.log2(index + 2) for index, gain in enumerate(gains))
    ideal = sorted(ideal_grades, reverse=True)[:cutoff]
    idcg = sum((2 ** grade - 1) / math.log2(index + 2) for index, grade in enumerate(ideal))
    return dcg / idcg if idcg else 0.0


def _query_metrics(
    entry_rows: list[dict[str, Any]],
    method: str,
    judgements: dict[str, str],
) -> dict[str, float]:
    ranked = []
    for row in entry_rows:
        positions = json.loads(row["ranking_positions"])
        if method in positions:
            ranked.append((int(positions[method]), row["result_id"], GAINS[judgements[row["result_id"]]]))
    ranked.sort()
    grades = [grade for _, _, grade in ranked]
    binary = [int(grade >= GAINS["Relevant"]) for grade in grades]
    ideal_grades = [GAINS[label] for label in judgements.values()]
    return {
        "precision_at_1": sum(binary[:1]) / 1 if binary else 0.0,
        "precision_at_3": sum(binary[:3]) / 3,
        "precision_at_5": sum(binary[:5]) / 5,
        "mrr_at_10": next((1.0 / (index + 1) for index, value in enumerate(binary[:10]) if value), 0.0),
        "ndcg_at_5": _ndcg(grades, 5, ideal_grades),
        "ndcg_at_10": _ndcg(grades, 10, ideal_grades),
    }


def _calculate_metrics(
    entries: list[dict[str, Any]],
    reviewer_records: dict[str, dict[str, dict[str, Any]]],
) -> dict[str, Any]:
    tasks: dict[str, Any] = {}
    for task in ("image_to_image", "text_to_image"):
        task_entries = [entry for entry in entries if entry["task"] == task]
        query_groups: dict[str, list[dict[str, Any]]] = {}
        for entry in task_entries:
            query_groups.setdefault(entry["query_id"], []).append(entry)
        task_metrics: dict[str, Any] = {}
        for method in METHODS:
            reviewer_metrics: dict[str, dict[str, float]] = {}
            for reviewer_id, records in reviewer_records.items():
                labels_by_pair = {
                    pair: str(record["judgment"])
                    for pair, record in _records_by_pair(records).items()
                    if record.get("reviewer_id") == reviewer_id
                }
                query_values: list[dict[str, float]] = []
                for rows in query_groups.values():
                    labels_by_result = {
                        row["result_id"]: labels_by_pair[_entry_pair(row)]
                        for row in rows
                    }
                    query_values.append(_query_metrics(rows, method, labels_by_result))
                reviewer_metrics[reviewer_id] = {
                    metric: sum(query[metric] for query in query_values) / len(query_values)
                    for metric in METRIC_NAMES
                } if query_values else {}
            combined = {
                metric: (
                    sum(values[metric] for values in reviewer_metrics.values() if metric in values)
                    / sum(metric in values for values in reviewer_metrics.values())
                    if any(metric in values for values in reviewer_metrics.values())
                    else None
                )
                for metric in METRIC_NAMES
            } if reviewer_metrics else {}
            task_metrics[method] = {
                "query_count": len(query_groups),
                "reviewer_metrics": reviewer_metrics,
                "equal_weight_reviewer_macro_average": combined,
                "recall_at_5": {
                    "value": None,
                    "status": "unavailable",
                    "reason": "Total relevant gallery items are unknown; Top-10 judgments are not a valid denominator.",
                },
                "ndcg_pool": "Human labels are not available; IDCG uses the AI-judged union pool for each query.",
            }
        tasks[task] = {"query_count": len(query_groups), "methods": task_metrics}
    return tasks


def _collect_completed(
    evaluation_dir: Path,
    entries: list[dict[str, Any]],
    configs: tuple[ReviewerConfig, ReviewerConfig],
) -> tuple[dict[str, dict[str, dict[str, Any]]], list[str]]:
    reviewer_records: dict[str, dict[str, dict[str, Any]]] = {}
    problems: list[str] = []
    for config in configs:
        history = _read_jsonl(evaluation_dir / f"{config.reviewer_id}.jsonl")
        latest = _latest_by_id(history)
        reviewer_records[config.reviewer_id] = latest
        expected_by_id = {
            stable_judgment_id(entry, config): entry
            for entry in entries
        }
        for stable_id, record in latest.items():
            if stable_id not in expected_by_id:
                problems.append(f"{config.reviewer_id}: unknown result ID {stable_id[:12]}")
                continue
            expected = expected_by_id[stable_id]
            expected_fields = {
                "task": expected["task"],
                "query_id": expected["query_id"],
                "query_text": expected.get("query_text", ""),
                "query_image_path": expected.get("query_image_path", ""),
                "result_id": expected["result_id"],
                "result_image_path": expected["result_image_path"],
                "result_category": expected.get("result_category", ""),
                "ranking_positions": expected["ranking_positions"],
                "reviewer_id": config.reviewer_id,
                "provider": config.provider,
                "model": config.model,
                "prompt_version": PROMPT_VERSION,
            }
            for field, value in expected_fields.items():
                if str(record.get(field, "")) != str(value):
                    problems.append(
                        f"{config.reviewer_id}: immutable {field} mismatch for {stable_id[:12]}"
                    )
        for entry in entries:
            stable_id = stable_judgment_id(entry, config)
            record = latest.get(stable_id)
            if record is None:
                problems.append(f"{config.reviewer_id}: missing {entry['task']}:{entry['query_id']}:{entry['result_id']}")
            elif record.get("status") == "failed":
                if not record.get("error"):
                    problems.append(f"{config.reviewer_id}: failure has no recorded error {stable_id[:12]}")
                else:
                    problems.append(f"{config.reviewer_id}: failed judgment {stable_id[:12]}")
            elif record.get("status") != "completed" or record.get("judgment") not in GAINS:
                problems.append(f"{config.reviewer_id}: non-completed judgment {stable_id[:12]}")
            elif record.get("model") != config.model or record.get("provider") != config.provider:
                problems.append(f"{config.reviewer_id}: model/provider mismatch {stable_id[:12]}")
            elif (
                isinstance(record.get("confidence"), bool)
                or not isinstance(record.get("confidence"), (int, float))
                or not math.isfinite(float(record["confidence"]))
                or not 0 <= float(record["confidence"]) <= 1
                or not isinstance(record.get("explanation"), str)
                or not record["explanation"].strip()
                or not isinstance(record.get("uncertain"), bool)
                or not record.get("model_version")
                or not isinstance(record.get("attempt_count"), int)
                or record["attempt_count"] < 1
                or not record.get("timestamp_utc")
            ):
                problems.append(f"{config.reviewer_id}: invalid judgment metadata {stable_id[:12]}")
            else:
                try:
                    datetime.fromisoformat(str(record["timestamp_utc"]))
                except ValueError:
                    problems.append(f"{config.reviewer_id}: invalid judgment timestamp {stable_id[:12]}")
    return reviewer_records, problems


def _write_agreement_outputs(
    evaluation_dir: Path,
    entries: list[dict[str, Any]],
    configs: tuple[ReviewerConfig, ReviewerConfig],
    reviewer_records: dict[str, dict[str, dict[str, Any]]],
) -> dict[str, Any]:
    first_config, second_config = configs
    first = reviewer_records[first_config.reviewer_id]
    second = reviewer_records[second_config.reviewer_id]
    first_by_pair = _records_by_pair(first)
    second_by_pair = _records_by_pair(second)
    grouped = _agreement(entries, first, second)
    _write_json(evaluation_dir / "reviewer_agreement.json", {
        "status": "completed_ai_agreement",
        "by_task": grouped,
    })
    disagreements: list[dict[str, Any]] = []
    low_confidence: list[dict[str, Any]] = []
    for entry in entries:
        pair = _entry_pair(entry)
        left = first_by_pair.get(pair, {})
        right = second_by_pair.get(pair, {})
        if left and right and left.get("judgment") != right.get("judgment"):
            disagreements.append({
                "task": entry["task"],
                "query_id": entry["query_id"],
                "query_text": entry.get("query_text", ""),
                "query_image_path": entry.get("query_image_path", ""),
                "result_id": entry["result_id"],
                "result_image_path": entry.get("result_image_path", ""),
                "result_category": entry.get("result_category", ""),
                "ranking_positions": entry["ranking_positions"],
                "reviewer_1_judgment": left.get("judgment", ""),
                "reviewer_2_judgment": right.get("judgment", ""),
                "reviewer_1_confidence": left.get("confidence", ""),
                "reviewer_2_confidence": right.get("confidence", ""),
                "reviewer_1_explanation": left.get("explanation", ""),
                "reviewer_2_explanation": right.get("explanation", ""),
            })
        for record in (left, right):
            if record and (
                record.get("uncertain") is True
                or float(record.get("confidence") or 0) < 0.6
            ):
                low_confidence.append(record)
    _write_csv(evaluation_dir / "disagreements.csv", disagreements, AGREEMENT_FIELDS)
    _write_csv(evaluation_dir / "low_confidence.csv", low_confidence, AI_OUTPUT_FIELDS)
    (evaluation_dir / "reviewer_agreement.md").write_text(
        _agreement_markdown(grouped, first_config, second_config),
        encoding="utf-8",
    )
    return {
        "by_task": grouped,
        "disagreement_count": len(disagreements),
        "low_confidence_judgment_count": len(low_confidence),
    }


def _agreement_markdown(
    agreement: dict[str, Any],
    first: ReviewerConfig,
    second: ReviewerConfig,
) -> str:
    lines = [
        "# AI reviewer agreement",
        "",
        "AI-to-AI agreement is not human ground truth or evidence of external validity.",
        "",
        f"- AI Reviewer 1: `{first.provider}` / `{first.model}`",
        f"- AI Reviewer 2: `{second.provider}` / `{second.model}`",
        "",
        "| Task | Paired judgments | Raw agreement | Binary Cohen's Kappa | Quadratic weighted ordinal Kappa | Disagreements |",
        "|---|---:|---:|---:|---:|---:|",
    ]
    for task, result in agreement.items():
        raw = result["raw_agreement_percent"]
        raw_text = f"{raw:.1f}%" if raw is not None else "Unavailable"
        binary = result["binary_relevance_cohen_kappa"]
        weighted = result["quadratic_weighted_ordinal_cohen_kappa"]
        lines.append(
            f"| {task} | {result['paired_judgments']} | {raw_text} "
            f"| {binary:.4f} | {weighted:.4f} | {result['different_label_count']} |"
            if binary is not None and weighted is not None
            else f"| {task} | {result['paired_judgments']} | {raw_text} | "
            f"{binary if binary is not None else 'Unavailable'} | "
            f"{weighted if weighted is not None else 'Unavailable'} | "
            f"{result['different_label_count']} |"
        )
    lines.extend(["", "AI judgments must be verified by independent human reviewers."])
    return "\n".join(lines) + "\n"


def _verification_sample(
    entries: list[dict[str, Any]],
    first_records: dict[str, dict[str, Any]],
    second_records: dict[str, dict[str, Any]],
    seed: int = PROMPT_SEED,
) -> list[dict[str, Any]]:
    randomizer = random.Random(seed)
    sample: list[dict[str, Any]] = []
    per_task = {"image_to_image": 50, "text_to_image": 10}
    first_by_pair = _records_by_pair(first_records)
    second_by_pair = _records_by_pair(second_records)
    for task in ("image_to_image", "text_to_image"):
        candidates = [entry for entry in entries if entry["task"] == task]
        chosen = randomizer.sample(candidates, min(per_task[task], len(candidates)))
        for entry in chosen:
            left = first_by_pair[_entry_pair(entry)]
            right = second_by_pair[_entry_pair(entry)]
            sample.append({
                **{
                    field: entry.get(field, "")
                    for field in (
                        "task", "query_id", "query_text", "query_image_path",
                        "result_id", "result_image_path", "result_category",
                        "ranking_positions",
                    )
                },
                "reviewer_1_judgment": left.get("judgment", ""),
                "reviewer_2_judgment": right.get("judgment", ""),
                "reviewer_1_confidence": left.get("confidence", ""),
                "reviewer_2_confidence": right.get("confidence", ""),
                "reviewer_1_explanation": left.get("explanation", ""),
                "reviewer_2_explanation": right.get("explanation", ""),
                "human_judgment": "",
                "human_comment": "",
            })
    return sample


def _write_ai_metrics(
    evaluation_dir: Path,
    entries: list[dict[str, Any]],
    configs: tuple[ReviewerConfig, ReviewerConfig],
    reviewer_records: dict[str, dict[str, dict[str, Any]]],
    problems: list[str],
) -> dict[str, Any]:
    metrics: dict[str, Any] = {
        "evaluation_type": "AI-generated exploratory estimates, not human metrics",
        "judgment_scale": GAINS,
        "binary_relevance_threshold": ["Highly relevant", "Relevant"],
        "confidence_semantics": "certainty in judgment, not relevance probability",
        "coverage": {
            "expected_pairs_per_reviewer": len(entries),
            "completed_pairs": {},
            "missing_or_failed_count": len(problems),
        },
        "metrics_calculated": not problems,
        "image_to_image": None,
        "text_to_image": None,
        "limitations": [
            "No human ground truth is implied by AI reviewer agreement.",
            "Category metadata is shown only as context and does not define relevance.",
            "Recall@5 is unavailable because full-gallery relevant counts are unknown.",
            "NDCG ideal rankings use only the AI-judged union pool of method Top-10 results.",
        ],
    }
    for config in configs:
        completed = sum(
            record.get("status") == "completed"
            for record in reviewer_records[config.reviewer_id].values()
        )
        metrics["coverage"]["completed_pairs"][config.reviewer_id] = completed
    if problems:
        metrics["status"] = "incomplete_ai_judgments"
        metrics["reason"] = "At least one reviewer item is missing or failed; no ranking metrics are calculated."
        metrics["incomplete_examples"] = problems[:20]
    else:
        metrics["status"] = "completed_ai_exploratory_scoring"
        metrics["image_to_image"] = _calculate_metrics(
            entries, {config.reviewer_id: reviewer_records[config.reviewer_id] for config in configs}
        )["image_to_image"]
        metrics["text_to_image"] = _calculate_metrics(
            entries, {config.reviewer_id: reviewer_records[config.reviewer_id] for config in configs}
        )["text_to_image"]
    _write_json(evaluation_dir / "ai_metrics.json", metrics)
    return metrics


def _format_metric(value: Any) -> str:
    return f"{value:.4f}" if isinstance(value, (int, float)) else "Unavailable"


def write_evaluation_report(
    evaluation_dir: Path,
    metadata: dict[str, Any],
    results: dict[str, Any] | None,
) -> Path:
    output = evaluation_dir / "AI_ASSISTED_FASHIONCLIP_EVALUATION.md"
    configs = metadata.get("reviewer_configs", {})
    lines = [
        "# AI-Assisted FashionCLIP Evaluation",
        "",
        f"**Status: {metadata.get('status', 'awaiting_provider_configuration')}**",
        "",
        "## Scope and source",
        "",
        f"- Evaluation directory: `{metadata.get('evaluation_id', evaluation_dir.name)}`",
        f"- Source human-review package: `{metadata.get('source_review_package_id', 'unknown')}`",
        f"- Retrieval-quality benchmark: `{metadata.get('benchmark_run_id', 'unknown')}`",
        f"- Source benchmark run: `{metadata.get('source_benchmark_run_id', 'unknown')}`",
        f"- Benchmark/model revision: `{metadata.get('model_revision', 'unknown')}`",
        f"- Candidate pairs: {metadata.get('expected_records', 0)}",
        f"- Planned provider requests (before retries): {metadata.get('request_count_estimate_without_retries', 'not estimated')}",
        f"- Cost estimate: {metadata.get('cost_estimate') or 'Unavailable; provider models and pricing are not configured.'}",
        "- Source human reviewer files are schema-checked only; their judgments are never sent to or used by AI reviewers.",
        "- Existing embeddings, production code, shipped classifier, recommendation behavior, and benchmark outputs are not modified.",
        f"- Label compatibility note: {metadata.get('source_guide_label_note', '')}",
        "",
        "## Models and prompts",
        "",
        f"- Prompt version: `{metadata.get('prompt_version', PROMPT_VERSION)}`",
        f"- Prompt SHA-256: `{metadata.get('prompt_sha256', 'not recorded')}`",
        f"- Full prompt: [prompt.md](./prompt.md)",
        "- Provider setup and data-use terms: [CLOUD_FREE_REVIEW_SETUP.md](../../CLOUD_FREE_REVIEW_SETUP.md)",
    ]
    if configs:
        for reviewer_id, config in configs.items():
            versions = metadata.get("resolved_model_versions", {}).get(reviewer_id, {})
            resolved = ", ".join(
                f"`{version}` ({count})" for version, count in sorted(versions.items())
            ) or "not run"
            lines.append(
                f"- {reviewer_id}: `{config['provider']}` / `{config['model']}` "
                f"(resolved API versions: {resolved})"
            )
    else:
        lines.append("- AI providers and model names are not configured.")
    lines.extend([
        "",
        "Each reviewer receives the exact query intent, query image when applicable, candidate image, and candidate category as context. They do not receive each other's outputs or the retrieval cosine score. Relevance is based on visible garment identity/type, color, fit, pattern, material, and style as applicable; category equality alone is insufficient. Neither reviewer evaluates outfit compatibility. Gemini and OpenRouter receive image bytes externally. Google's unpaid-service data-use terms allow submitted content to be used to improve services and may allow human review; OpenRouter routes requests to the selected model provider, whose data handling varies. Review both policies and remove sensitive images before running.",
        "",
        "## Execution coverage and results",
        "",
    ])
    if results is None:
        no_requests = not metadata.get("execution_settings")
        lines.extend([
            (
                "No AI requests have been sent. Provider credentials are loaded from the benchmark-local .env or process environment and are never copied to evaluation outputs. "
                "No outputs or scores are fabricated."
                if no_requests
                else "No complete evaluation or ranking metrics were produced. See reviewer-specific CSV/JSONL files and pilot_validation.json for recorded progress. Failed requests were not replaced with judgments."
            ),
            "",
            "| Task | Queries | Pairs per reviewer | Method | P@1 | P@3 | P@5 | MRR@10 | NDCG@5 | NDCG@10 | Recall@5 |",
            "|---|---:|---:|---|---:|---:|---:|---:|---:|---:|---|",
        ])
        for task in ("image_to_image", "text_to_image"):
            coverage = metadata.get("task_coverage", {}).get(task, {})
            for method in METHODS:
                lines.append(
                    f"| {task} | {coverage.get('query_count', 'unknown')} "
                    f"| {coverage.get('result_pairs', 'unknown')} | {method} "
                    "| Not calculated | Not calculated | Not calculated | Not calculated "
                    "| Not calculated | Not calculated | Unavailable |"
                )
        lines.extend([
            "",
            "Provider credentials present at package creation: "
            + ", ".join(
                f"`{key}`: {'yes' if present else 'no'}"
                for key, present in metadata.get("provider_credentials_present_at_prepare", {}).items()
            )
            + ".",
        ])
    else:
        metrics = results["metrics"]
        agreement = results["agreement"]["by_task"]
        for reviewer_id in ("ai_reviewer_1", "ai_reviewer_2"):
            lines.append(
                f"- {reviewer_id}: {results['completed'].get(reviewer_id, 0)} completed, "
                f"{results['failed'].get(reviewer_id, 0)} failed."
            )
        lines.extend([
            "",
            "| Task | Queries | Pairs per reviewer | Raw agreement | Binary Kappa | Weighted Kappa |",
            "|---|---:|---:|---:|---:|---:|",
        ])
        for task in ("image_to_image", "text_to_image"):
            data = agreement[task]
            raw = data["raw_agreement_percent"]
            task_query_count = metadata.get("task_coverage", {}).get(task, {}).get("query_count", "unknown")
            task_pair_count = metadata.get("task_coverage", {}).get(task, {}).get("result_pairs", "unknown")
            lines.append(
                f"| {task} | {task_query_count} "
                f"| {task_pair_count} pairs ({data['paired_judgments']} paired) | "
                f"{f'{raw:.1f}%' if raw is not None else 'Unavailable'} | "
                f"{_format_metric(data['binary_relevance_cohen_kappa'])} | "
                f"{_format_metric(data['quadratic_weighted_ordinal_cohen_kappa'])} |"
            )
        lines.extend([
            "",
            f"*Query counts are task-specific: image-to-image {metadata.get('task_coverage', {}).get('image_to_image', {}).get('query_count', 'unknown')}, "
            f"text-to-image {metadata.get('task_coverage', {}).get('text_to_image', {}).get('query_count', 'unknown')}.",
        ])
        if metrics["metrics_calculated"]:
            for task in ("image_to_image", "text_to_image"):
                task_data = metrics[task]
                lines.extend([
                    "",
                    f"### {task} ranking metrics (AI-only exploratory)",
                    "",
                    "| Method | P@1 | P@3 | P@5 | MRR@10 | NDCG@5 | NDCG@10 | Recall@5 |",
                    "|---|---:|---:|---:|---:|---:|---:|---|",
                ])
                for method, method_data in task_data["methods"].items():
                    aggregate = method_data["equal_weight_reviewer_macro_average"]
                    lines.append(
                        f"| {method} | " + " | ".join(
                            _format_metric(aggregate.get(metric)) for metric in METRIC_NAMES
                        ) + " | Unavailable |"
                    )
        else:
            lines.append("")
            lines.append("Ranking metrics are withheld because at least one reviewer judgment is missing or failed.")
        lines.extend([
            "",
            f"- Disagreements: {results['agreement']['disagreement_count']}",
            f"- Low-confidence or uncertain judgments: {results['agreement']['low_confidence_judgment_count']}",
        ])
    lines.extend([
        "",
        "## Agreement and review artifacts",
        "",
    ])
    if results is None:
        lines.extend([
            "- Agreement outputs and CSV schemas are prepared but contain no judgments yet.",
            "- After scoring, `disagreements.csv` will list differing labels; `low_confidence.csv` will include uncertain or confidence < 0.60 judgments.",
            "- After both reviewers complete, `human_verification_sample.csv` will contain a deterministic, task-stratified random sample (seed 42) with blank human judgment fields.",
        ])
    else:
        lines.extend([
            "- Agreement includes raw ordinal-label agreement, binary Cohen's Kappa, and quadratic-weighted ordinal Cohen's Kappa.",
            f"- `disagreements.csv`: {results['agreement']['disagreement_count']} disagreements.",
            f"- `low_confidence.csv`: {results['agreement']['low_confidence_judgment_count']} uncertain or confidence < 0.60 judgments.",
            "- `human_verification_sample.csv` contains the deterministic, task-stratified random sample (seed 42) with blank human judgment fields.",
        ])
    lines.extend([
        "- AI judgments and AI-only ranking metrics are kept separate from human-reviewed metrics.",
        "",
        "## Limitations and bias risks",
        "",
        "- AI reviewers can share training-data, vision, and language biases; agreement is not independent proof of correctness.",
        "- Confidence is self-reported certainty, not calibrated probability.",
        "- Text evaluation contains only seven prompts and is exploratory.",
        "- A full run requires one request per query/result pair per reviewer (12,146 requests for this package before retries); duration and cost depend on model, image billing, rate limits, and provider pricing.",
        "- Result categories and images may contain noisy or incomplete visual cues; reviewers cannot verify hidden product attributes.",
        "- Full-gallery relevance labels are unavailable, so Recall@5 is not reported.",
        "- NDCG uses the judged Top-10 union pool, not all gallery candidates.",
        "- Model versions, prompt versions, request timestamps, confidence, explanations, uncertainty, and failures are logged per judgment.",
        "",
        "## Human verification and recommendation",
        "",
        "AI estimates must not replace the two independent human reviewers. Review all disagreements and low-confidence cases, plus the supplied random sample. Do not make production or model-selection decisions from AI-derived metrics alone. The appropriate next experiment is human verification followed by the separate human scorer.",
        "",
        "## Run commands",
        "",
        "```powershell",
        "python ml\\experiments\\fashionclip_benchmark\\ai_assisted_evaluation.py prepare `",
        "  --review-package-dir ml\\experiments\\fashionclip_benchmark\\results\\human-evaluation-20261107T015125Z",
        "python ml\\experiments\\fashionclip_benchmark\\ai_assisted_evaluation.py run `",
        f"  --evaluation-dir ml\\experiments\\fashionclip_benchmark\\results\\{evaluation_dir.name} `",
        "  --pilot --execute",
        "# Optional: only after pilot_validation.json has status `passed`",
        "python ml\\experiments\\fashionclip_benchmark\\ai_assisted_evaluation.py run `",
        f"  --evaluation-dir ml\\experiments\\fashionclip_benchmark\\results\\{evaluation_dir.name} `",
        "  --confirm-full --execute",
        "python ml\\experiments\\fashionclip_benchmark\\ai_assisted_evaluation.py score `",
        f"  --evaluation-dir ml\\experiments\\fashionclip_benchmark\\results\\{evaluation_dir.name}",
        "```",
        "",
        "The pilot is a fixed six query/result pair sample per reviewer (three per retrieval task), with a hard cap of twelve requests, at least 15 seconds between requests per reviewer, and zero retries. Full evaluation requires a passing pilot and an explicit `--confirm-full` command. Quota, rate-limit, and access errors stop immediately. No paid model fallback is configured.",
    ])
    output.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return output


def score_evaluation(evaluation_dir: Path) -> dict[str, Any]:
    evaluation_dir = _inside_package(evaluation_dir, "AI evaluation directory")
    metadata = _load_metadata(evaluation_dir)
    if not metadata.get("full_evaluation_completed"):
        raise ValueError(
            "Scoring is allowed only after a complete, explicitly confirmed full evaluation."
        )
    configs_raw = metadata.get("reviewer_configs") or {}
    if set(configs_raw) != {"ai_reviewer_1", "ai_reviewer_2"}:
        raise ValueError("Both AI reviewer configurations must be recorded before scoring")
    configs = (
        ReviewerConfig(**configs_raw["ai_reviewer_1"]),
        ReviewerConfig(**configs_raw["ai_reviewer_2"]),
    )
    if configs[0].provider == configs[1].provider:
        raise ValueError(
            "AI reviewers must use different providers"
        )
    manifest = json.loads((evaluation_dir / "input_manifest.json").read_text(encoding="utf-8"))
    entries = manifest["records"]
    records, problems = _collect_completed(evaluation_dir, entries, configs)
    for config in configs:
        _write_reviewer_csv(
            evaluation_dir,
            config.reviewer_id,
            entries,
            records[config.reviewer_id],
            config,
        )
    agreement = _write_agreement_outputs(evaluation_dir, entries, configs, records)
    metrics = _write_ai_metrics(evaluation_dir, entries, configs, records, problems)
    if not problems:
        sample = _verification_sample(
            entries,
            records[configs[0].reviewer_id],
            records[configs[1].reviewer_id],
        )
        _write_csv(evaluation_dir / "human_verification_sample.csv", sample, HUMAN_SAMPLE_FIELDS)
    metadata["status"] = metrics["status"]
    metadata["scored_utc"] = _utc_now()
    metadata["completed_pairs_by_reviewer"] = metrics["coverage"]["completed_pairs"]
    metadata["failure_count"] = len(problems)
    metadata["resolved_model_versions"] = {}
    for config in configs:
        versions: dict[str, int] = {}
        for record in records[config.reviewer_id].values():
            if record.get("status") == "completed":
                version = str(record.get("model_version") or config.model)
                versions[version] = versions.get(version, 0) + 1
        metadata["resolved_model_versions"][config.reviewer_id] = versions
    _write_json(evaluation_dir / "run_metadata.json", metadata)
    result = {
        "metrics": metrics,
        "agreement": agreement,
        "completed": metrics["coverage"]["completed_pairs"],
        "failed": {
            config.reviewer_id: sum(
                row.get("status") == "failed"
                for row in records[config.reviewer_id].values()
            )
            for config in configs
        },
    }
    write_evaluation_report(evaluation_dir, metadata, result)
    return result


def _build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Isolated two-provider AI-assisted FashionCLIP retrieval evaluation"
    )
    commands = parser.add_subparsers(dest="command", required=True)
    prepare = commands.add_parser("prepare", help="Create a new timestamped AI evaluation package")
    prepare.add_argument("--review-package-dir", type=Path, required=True)
    prepare.add_argument("--output-dir", type=Path)

    run = commands.add_parser("run", help="Run the independent vision reviewers")
    run.add_argument("--evaluation-dir", type=Path, required=True)
    run.add_argument("--reviewer-1-provider", choices=_PROVIDERS, default="gemini")
    run.add_argument(
        "--reviewer-1-model",
        default=os.environ.get(GEMINI_MODEL_ENV, DEFAULT_GEMINI_MODEL),
    )
    run.add_argument("--reviewer-2-provider", choices=_PROVIDERS, default="openrouter")
    run.add_argument(
        "--reviewer-2-model",
        default=os.environ.get(OPENROUTER_MODEL_ENV, DEFAULT_OPENROUTER_MODEL),
    )
    execution_mode = run.add_mutually_exclusive_group(required=True)
    execution_mode.add_argument("--pilot", action="store_true")
    execution_mode.add_argument("--confirm-full", action="store_true")
    run.add_argument(
        "--execute",
        action="store_true",
        help="Explicitly allow external image upload and provider requests",
    )
    run.add_argument(
        "--rate-limit-seconds",
        type=float,
        default=FREE_PROVIDER_MIN_RATE_LIMIT_SECONDS,
    )
    run.add_argument("--timeout", type=float, default=90.0)
    run.add_argument("--max-retries", type=int, default=FREE_PROVIDER_MAX_RETRIES)
    run.add_argument("--batch-size", type=int, default=25)
    run.add_argument("--retry-failed", action="store_true")
    run.add_argument("--limit", type=int)
    run.add_argument("--task", choices=("image_to_image", "text_to_image"))

    score = commands.add_parser("score", help="Calculate AI-only exploratory metrics and agreement")
    score.add_argument("--evaluation-dir", type=Path, required=True)
    return parser


def main(argv: list[str] | None = None) -> int:
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    try:
        _load_local_env()
        args = _build_parser().parse_args(argv)
        if args.command == "prepare":
            output = create_evaluation(args.review_package_dir, args.output_dir)
            print(json.dumps({"status": "awaiting_provider_configuration", "evaluation_dir": str(output)}))
        elif args.command == "run":
            result = run_evaluation(
                args.evaluation_dir,
                reviewer_1_provider=args.reviewer_1_provider,
                reviewer_1_model=args.reviewer_1_model,
                reviewer_2_provider=args.reviewer_2_provider,
                reviewer_2_model=args.reviewer_2_model,
                execute=args.execute,
                rate_limit_seconds=args.rate_limit_seconds,
                timeout=args.timeout,
                max_retries=args.max_retries,
                batch_size=args.batch_size,
                retry_failed=args.retry_failed,
                limit=args.limit,
                task=args.task,
                pilot=args.pilot,
                confirm_full=args.confirm_full,
            )
            print(json.dumps(result, indent=2, ensure_ascii=False))
        else:
            result = score_evaluation(args.evaluation_dir)
            print(json.dumps({
                "status": result["metrics"]["status"],
                "metrics_calculated": result["metrics"]["metrics_calculated"],
                "agreement": result["agreement"],
            }, indent=2, ensure_ascii=False))
    except (OSError, ValueError, KeyError, ProviderError, json.JSONDecodeError) as error:
        LOGGER.error("%s: %s", type(error).__name__, error)
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
