from __future__ import annotations

import argparse
import csv
import json
import os
import platform
import sys
import time
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import numpy as np

from config import (
    MODEL_ID,
    MODEL_REVISION,
    PACKAGE_DIR,
    RESULTS_DIR,
    TEXT_QUERIES,
    TEXT_QUERY_CATEGORIES,
)
from embedding_generator import _read_cache
from evaluation import ranking_metrics
from human_evaluation import (
    REVIEW_FIELDS,
    RANKING_METHODS,
    build_review_rows,
    evaluate_review_rows,
    render_review_html,
)
from model_loader import load_encoder
from retrieval import rank_gallery_variants
from visualize_results import write_image_ranking_sheet, write_text_ranking_sheet

DEFAULT_SOURCE_RUN = RESULTS_DIR / "run_after_smoke_20261107_003813"
DIVERSITY_LAMBDA = 0.75


def _write_json_exclusive(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", encoding="utf-8") as stream:
        json.dump(payload, stream, indent=2, ensure_ascii=False)
        stream.write("\n")


def _require_isolated_path(path: Path, description: str) -> Path:
    resolved = path.resolve()
    try:
        resolved.relative_to(PACKAGE_DIR.resolve())
    except ValueError as error:
        raise ValueError(f"{description} must remain inside {PACKAGE_DIR}") from error
    return resolved


def _load_source(source_run: Path) -> tuple[dict[str, Any], list[dict[str, Any]], np.ndarray, Path]:
    source_run = _require_isolated_path(source_run, "Source run")
    benchmark_path = source_run / "benchmark.json"
    audit_path = source_run / "dataset_audit.json"
    if not benchmark_path.is_file() or not audit_path.is_file():
        raise FileNotFoundError(
            f"Source run must contain benchmark.json and dataset_audit.json: {source_run}"
        )
    benchmark = json.loads(benchmark_path.read_text(encoding="utf-8"))
    if benchmark.get("model", {}).get("id") != MODEL_ID:
        raise ValueError(f"Unexpected model in source run: {benchmark.get('model', {}).get('id')}")
    if benchmark.get("model", {}).get("revision") != MODEL_REVISION:
        raise ValueError("Source run uses a different FashionCLIP revision")
    if not benchmark.get("model", {}).get("loaded"):
        raise ValueError("Source run does not contain a successfully loaded model evaluation")
    audit = json.loads(audit_path.read_text(encoding="utf-8"))
    records = audit.get("records")
    if not isinstance(records, list) or not records:
        raise ValueError("Source dataset audit has no image records")

    cache_dir = RESULTS_DIR / "cache"
    expected_ids = [record["id"] for record in records]
    matches: list[tuple[Path, np.ndarray]] = []
    for metadata_path in sorted(cache_dir.glob("embeddings-*.json")):
        metadata = json.loads(metadata_path.read_text(encoding="utf-8"))
        key = metadata.get("cache_key")
        if not isinstance(key, str):
            continue
        array_path = metadata_path.with_suffix(".npz")
        if not array_path.is_file():
            continue
        vectors, record_ids, _ = _read_cache(array_path, key)
        if record_ids == expected_ids:
            matches.append((array_path, vectors))
    if len(matches) != 1:
        raise ValueError(
            f"Expected exactly one cached image embedding matrix matching the source split; "
            f"found {len(matches)}"
        )
    cache_path, embeddings = matches[0]
    if len(records) != len(embeddings) or embeddings.ndim != 2:
        raise ValueError("Cached image embeddings do not align with the audited records")
    return benchmark, records, embeddings, cache_path


def _duplicate_rate(
    results: list[dict[str, Any]],
    query_record: dict[str, Any] | None = None,
) -> tuple[int, int]:
    seen_hashes: set[str] = set()
    seen_groups: set[str] = set()
    if query_record:
        if query_record.get("sha256"):
            seen_hashes.add(query_record["sha256"])
        if query_record.get("duplicate_group"):
            seen_groups.add(query_record["duplicate_group"])
    duplicates = 0
    for result in results[:5]:
        sha = result.get("sha256")
        group = result.get("duplicate_group")
        duplicate = (
            bool(sha and sha in seen_hashes)
            or bool(group and group in seen_groups)
        )
        duplicates += int(duplicate)
        if sha:
            seen_hashes.add(sha)
        if group:
            seen_groups.add(group)
    return duplicates, min(5, len(results))


def _image_rankings(
    records: list[dict[str, Any]],
    embeddings: np.ndarray,
    diversity_lambda: float,
) -> tuple[list[dict[str, Any]], dict[str, Any]]:
    query_indices = [i for i, record in enumerate(records) if record["partition"] == "query"]
    gallery_indices = [i for i, record in enumerate(records) if record["partition"] == "gallery"]
    if not query_indices or not gallery_indices:
        raise ValueError("Image evaluation requires non-empty query and gallery partitions")
    query_groups = {records[i]["duplicate_group"] for i in query_indices}
    gallery_groups = {records[i]["duplicate_group"] for i in gallery_indices}
    if query_groups & gallery_groups:
        raise ValueError("Near-duplicate groups overlap between query and gallery")

    gallery_records = [records[index] for index in gallery_indices]
    gallery_embeddings = embeddings[gallery_indices]
    per_class: dict[str, dict[str, dict[str, list[float]]]] = {
        method: defaultdict(lambda: defaultdict(list)) for method in RANKING_METHODS
    }
    method_summary: dict[str, dict[str, Any]] = {
        method: {
            "duplicate_items": 0,
            "returned_items": 0,
            "category_mismatches": 0,
            "categorized_items": 0,
            "identical_top5_to_cosine": 0,
            "overlap_at_5": [],
        }
        for method in RANKING_METHODS
    }
    examples: list[dict[str, Any]] = []

    for query_index in query_indices:
        query = records[query_index]
        rankings = rank_gallery_variants(
            embeddings[query_index],
            gallery_embeddings,
            gallery_records,
            query_record=query,
            top_k=5,
            diversity_lambda=diversity_lambda,
        )
        relevant_total = sum(record["label"] == query["label"] for record in gallery_records)
        query_data = {
            "query_id": query["id"],
            "query_label": query["label"],
            "query_sha256": query.get("sha256"),
            "query_duplicate_group": query.get("duplicate_group"),
            "rankings": rankings,
            "category_metrics": {},
        }
        cosine_ids = [item["id"] for item in rankings["cosine"]]
        for method in RANKING_METHODS:
            results = rankings[method]
            metrics = ranking_metrics(
                [item["label"] for item in results],
                query["label"],
                relevant_total,
            )
            query_data["category_metrics"][method] = metrics
            for name in ("precision_at_5", "recall_at_5", "mrr"):
                value = metrics.get(name)
                if value is not None:
                    per_class[method][query["label"]][name].append(float(value))
            summary = method_summary[method]
            duplicate_items, returned_items = _duplicate_rate(results, query)
            summary["duplicate_items"] += duplicate_items
            summary["returned_items"] += returned_items
            summary["categorized_items"] += len(results)
            summary["category_mismatches"] += sum(
                item["label"] != query["label"] for item in results
            )
            result_ids = [item["id"] for item in results]
            summary["identical_top5_to_cosine"] += int(result_ids == cosine_ids)
            summary["overlap_at_5"].append(len(set(result_ids) & set(cosine_ids)) / 5)
        examples.append(query_data)

    comparison: dict[str, Any] = {}
    for method in RANKING_METHODS:
        class_values = per_class[method]
        class_macro = {
            metric: float(np.mean([
                np.mean(class_values[label][metric])
                for label in sorted(class_values)
                if class_values[label][metric]
            ]))
            for metric in ("precision_at_5", "recall_at_5", "mrr")
        }
        summary = method_summary[method]
        comparison[method] = {
            "queries": len(query_indices),
            "class_macro_category_precision_at_5": class_macro["precision_at_5"],
            "class_macro_category_recall_at_5": class_macro["recall_at_5"],
            "class_macro_category_mrr": class_macro["mrr"],
            "duplicate_retrieval_rate": (
                summary["duplicate_items"] / summary["returned_items"]
                if summary["returned_items"] else None
            ),
            "category_mismatch_rate": (
                summary["category_mismatches"] / summary["categorized_items"]
                if summary["categorized_items"] else None
            ),
            "identical_top5_to_cosine_queries": summary["identical_top5_to_cosine"],
            "mean_top5_overlap_with_cosine": float(np.mean(summary["overlap_at_5"])),
            "per_class": {
                label: {
                    metric: float(np.mean(values))
                    for metric, values in metrics.items()
                }
                for label, metrics in class_values.items()
            },
        }
    return examples, comparison


def _text_rankings(
    texts: list[str],
    text_embeddings: np.ndarray,
    records: list[dict[str, Any]],
    image_embeddings: np.ndarray,
    diversity_lambda: float,
) -> tuple[list[dict[str, Any]], dict[str, Any]]:
    if len(texts) != len(text_embeddings):
        raise ValueError("Text strings and embeddings do not align")
    results: list[dict[str, Any]] = []
    statistics: dict[str, dict[str, Any]] = {
        method: {
            "category_mismatches": 0,
            "categorized_items": 0,
            "identical_top5_to_cosine": 0,
            "overlap_at_5": [],
            "duplicate_items": 0,
            "returned_items": 0,
        }
        for method in RANKING_METHODS
    }
    for query, vector in zip(texts, text_embeddings):
        rankings = rank_gallery_variants(
            vector,
            image_embeddings,
            records,
            top_k=10,
            diversity_lambda=diversity_lambda,
        )
        expected_category = TEXT_QUERY_CATEGORIES.get(query, "")
        baseline_ids = [item["id"] for item in rankings["cosine"][:5]]
        for method in RANKING_METHODS:
            top5 = rankings[method][:5]
            summary = statistics[method]
            if expected_category:
                summary["categorized_items"] += len(top5)
                summary["category_mismatches"] += sum(
                    item["label"] != expected_category for item in top5
                )
            summary["identical_top5_to_cosine"] += int(
                [item["id"] for item in top5] == baseline_ids
            )
            summary["overlap_at_5"].append(
                len(set(item["id"] for item in top5) & set(baseline_ids)) / 5
            )
            duplicates, returned = _duplicate_rate(top5)
            summary["duplicate_items"] += duplicates
            summary["returned_items"] += returned
        results.append({
            "query": query,
            "expected_category": expected_category or None,
            "ground_truth_available": False,
            "rankings": rankings,
            "top_results": rankings["cosine"],
        })

    comparison: dict[str, Any] = {}
    for method, summary in statistics.items():
        comparison[method] = {
            "queries": len(texts),
            "expected_category_mismatch_rate": (
                summary["category_mismatches"] / summary["categorized_items"]
                if summary["categorized_items"] else None
            ),
            "duplicate_retrieval_rate": (
                summary["duplicate_items"] / summary["returned_items"]
                if summary["returned_items"] else None
            ),
            "identical_top5_to_cosine_queries": summary["identical_top5_to_cosine"],
            "mean_top5_overlap_with_cosine": float(np.mean(summary["overlap_at_5"])),
        }
    return results, comparison


def _review_guide() -> str:
    return """# FashionCLIP human-review guide

Open `human_review_template.csv` in a spreadsheet application. Each row is a
unique query/result pair; `ranking_positions` records that result's rank in
each method, so the same result is judged only once when methods overlap.
Alternatively, open `human_review.html` in a browser to view each query and
retrieved image and select labels in a visual review form.

For image queries, use `query_image_path` to view the query. For text queries,
read `query_prompt`. Open `result_image_path` and select exactly one value in
`judgment`:

- `Highly relevant`
- `Relevant`
- `Partially relevant`
- `Irrelevant`

Do not infer outfit compatibility from similarity. Relevance means how well
the result satisfies the image/text retrieval query. Keep `relevant_total`
blank unless the reviewer has independently established the total number of
relevant gallery images for that query; Recall@5 is withheld otherwise.
Precision@5 and MRR treat `Relevant` and `Highly relevant` as relevant;
`Partially relevant` contributes only graded gain to NDCG@5.
NDCG@5 and MRR use the judged pool (the union of the compared methods' Top-5
results), not unshown images in the full gallery.

When all desired judgments are collected, score a copy of the CSV without
overwriting existing outputs. Keep the completed CSV and output path inside
this benchmark directory:

```powershell
python ml\\experiments\\fashionclip_benchmark\\human_evaluation.py `
  --input <completed-review.csv> `
  --output <new-results-folder>\\human_eval_metrics.json `
  --html-output <new-results-folder>\\human_review.html
```
"""


def _image_report(
    report: dict[str, Any],
    output_dir: Path,
) -> str:
    lines = [
        "# Image-to-image retrieval quality",
        "",
        f"- Source run: `{report['source_run']}`",
        f"- Query images: {report['image_to_image']['query_count']}",
        f"- Gallery images: {report['image_to_image']['gallery_count']}",
        f"- Duplicate-safe split: {report['dataset']['duplicate_safe_split']}",
        f"- Exact duplicates removed from the source corpus: {report['dataset']['exact_duplicates_removed']}",
        f"- Near-duplicate images removed from the source corpus: {report['dataset']['near_duplicates_removed']}",
        "",
        "Relevance proxy below is same six-way category, not human-rated visual similarity.",
        "The original cosine baseline excludes the query ID but otherwise preserves cosine order.",
        "The duplicate-filtered method also excludes query-identical SHA/near-duplicate groups and repeated result hashes/groups.",
        "Diversity MMR uses lambda="
        f"{report['diversity_lambda']:.2f} on embeddings; displayed similarity remains raw cosine.",
        "",
        "| Ranking | Macro category Precision@5 | Macro category Recall@5 | Macro category MRR | Duplicate rate | Category mismatch | Same Top-5 as cosine queries | Mean Top-5 overlap |",
        "|---|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for method in RANKING_METHODS:
        values = report["image_to_image"]["methods"][method]
        lines.append(
            f"| {method} | {values['class_macro_category_precision_at_5']:.4f} "
            f"| {values['class_macro_category_recall_at_5']:.4f} "
            f"| {values['class_macro_category_mrr']:.4f} "
            f"| {values['duplicate_retrieval_rate']:.4f} "
            f"| {values['category_mismatch_rate']:.4f} "
            f"| {values['identical_top5_to_cosine_queries']}/{values['queries']} "
            f"| {values['mean_top5_overlap_with_cosine']:.4f} |"
        )
    lines.extend(["", "## High-resolution contact sheets", ""])
    for method in RANKING_METHODS:
        lines.append(f"- `{output_dir.name}/image_to_image_{method}_top5.png` (up to 18 query examples)")
    lines.extend([
        "",
        "Contact sheets are sampled visual inspection aids, not quality evidence. Full rankings and query/result paths are in `benchmark.json` and `human_review_template.csv`.",
        "",
        "## Human judgments",
        "",
        "No human labels are generated by this run. The review CSV is a blank template; judged Precision@5/NDCG@5/MRR/Recall@5 remain unavailable until independent reviewers complete it.",
        "",
    ])
    return "\n".join(lines)


def _text_report(report: dict[str, Any], output_dir: Path) -> str:
    lines = [
        "# Text-to-image retrieval quality",
        "",
        "Cosine similarity is an uncalibrated ranking score, not a probability or confidence percentage.",
        "Text-to-image relevance judgments are unavailable until a reviewer annotates the review CSV.",
        "",
        "| Text query | Expected category (prompt metadata) |",
        "|---|---|",
    ]
    for result in report["text_to_image"]["queries"]:
        lines.append(
            f"| {result['query']} | {result['expected_category'] or 'not specified'} |"
        )
    lines.extend([
        "",
        "Expected categories are declared metadata for reporting category mismatch only; they are not human relevance labels.",
        "",
        "| Ranking | Expected-category mismatch rate | Duplicate rate | Same Top-5 as cosine queries | Mean Top-5 overlap |",
        "|---|---:|---:|---:|---:|",
    ])
    for method in RANKING_METHODS:
        values = report["text_to_image"]["methods"][method]
        mismatch = values["expected_category_mismatch_rate"]
        lines.append(
            f"| {method} | {'not available' if mismatch is None else f'{mismatch:.4f}'} "
            f"| {values['duplicate_retrieval_rate']:.4f} "
            f"| {values['identical_top5_to_cosine_queries']}/{values['queries']} "
            f"| {values['mean_top5_overlap_with_cosine']:.4f} |"
        )
    for result in report["text_to_image"]["queries"]:
        lines.extend(["", f"## {result['query']}", ""])
        for method in RANKING_METHODS:
            top10 = result["rankings"][method]
            lines.append(f"### {method} (Top 10)")
            lines.append("")
            lines.append("| Rank | Image | Category | Cosine similarity |")
            lines.append("|---:|---|---|---:|")
            lines.extend(
                f"| {rank} | `{item['id']}` | {item['label']} | {item['score']:.4f} |"
                for rank, item in enumerate(top10, start=1)
            )
            lines.append("")
    lines.extend([
        "## High-resolution contact sheets",
        "",
    ])
    for method in RANKING_METHODS:
        lines.append(f"- `{output_dir.name}/text_to_image_{method}_top5.png`")
    lines.append("")
    return "\n".join(lines)


def run(args: argparse.Namespace) -> dict[str, Any]:
    source_run = _require_isolated_path(args.source_run, "Source run")
    output_dir = _require_isolated_path(args.output_dir, "Output directory")
    if Path(args.report_stem).name != args.report_stem:
        raise ValueError("Report stem must be a filename stem without path separators")
    reports_dir = PACKAGE_DIR / "reports"
    image_report_path = reports_dir / f"{args.report_stem}_IMAGE_TO_IMAGE.md"
    text_report_path = reports_dir / f"{args.report_stem}_TEXT_TO_IMAGE.md"
    main_report_path = reports_dir / f"{args.report_stem}.md"
    for path in (image_report_path, text_report_path, main_report_path):
        if path.exists():
            raise FileExistsError(f"Refusing to overwrite retrieval quality report: {path}")
    if output_dir.exists():
        raise FileExistsError(f"Refusing to overwrite retrieval quality output: {output_dir}")
    output_dir.mkdir(parents=True)
    benchmark, records, image_embeddings, cache_path = _load_source(source_run)
    os.environ["HF_HOME"] = str(PACKAGE_DIR / ".cache" / "huggingface")
    os.environ["HF_HUB_OFFLINE"] = "1"
    os.environ["TRANSFORMERS_OFFLINE"] = "1"
    encoder, model_info = load_encoder(args.device)
    queries: list[str] = [str(query) for query in (args.text_query or TEXT_QUERIES)]
    text_started = time.perf_counter()
    text_embeddings = np.asarray(encoder.encode_texts(queries), dtype=np.float32)
    text_seconds = time.perf_counter() - text_started
    if text_embeddings.ndim != 2 or len(text_embeddings) != len(queries):
        raise ValueError("Text model returned an invalid embedding array")

    image_examples, image_comparison = _image_rankings(
        records, image_embeddings, args.diversity_lambda
    )
    text_queries, text_comparison = _text_rankings(
        queries, text_embeddings, records, image_embeddings, args.diversity_lambda
    )
    records_by_id = {record["id"]: record for record in records}
    review_rows = build_review_rows(
        image_examples,
        text_queries,
        records_by_id,
        TEXT_QUERY_CATEGORIES,
    )
    with (output_dir / "human_review_template.csv").open(
        "x", newline="", encoding="utf-8"
    ) as stream:
        writer = csv.DictWriter(stream, fieldnames=list(REVIEW_FIELDS))
        writer.writeheader()
        writer.writerows(review_rows)
    (output_dir / "human_review_guide.md").write_text(
        _review_guide(), encoding="utf-8"
    )
    render_review_html(review_rows, output_dir / "human_review.html")

    report: dict[str, Any] = {
        "status": "completed_retrieval_quality_review_pending",
        "created_utc": datetime.now(timezone.utc).isoformat(),
        "source_run": str(source_run),
        "model": {
            "id": MODEL_ID,
            "revision": MODEL_REVISION,
            "device": model_info["device"],
            "load_seconds": model_info["load_seconds"],
            "weights_downloaded_this_run": False,
            "image_embedding_cache": str(cache_path),
            "image_embedding_cache_reused": True,
            "image_embeddings_recomputed": False,
            "text_embedding_seconds": text_seconds,
            "text_embedding_dimension": int(text_embeddings.shape[1]),
        },
        "environment": {
            "python": sys.version,
            "platform": platform.platform(),
            "numpy": np.__version__,
        },
        "dataset": {
            "image_count": len(records),
            "query_count": sum(record["partition"] == "query" for record in records),
            "gallery_count": sum(record["partition"] == "gallery" for record in records),
            "exact_duplicates_removed": benchmark["dataset_audit"].get("exact_duplicates_removed", 0),
            "near_duplicates_removed": benchmark["dataset_audit"].get("near_duplicates_removed", 0),
            "duplicate_safe_split": not benchmark["dataset_audit"].get("duplicate_group_leakage", True),
            "identity_metadata_available": False,
        },
        "diversity_lambda": args.diversity_lambda,
        "ranking_methods": {
            "cosine": "Original cosine-similarity order; query image ID is excluded.",
            "deduplicated_cosine": "Cosine order after excluding query-identical SHA/duplicate groups and repeated SHA/duplicate groups.",
            "diversity_mmr": "Duplicate-filtered greedy MMR over image embeddings; displayed score remains raw query cosine.",
        },
        "image_to_image": {
            "query_count": len(image_examples),
            "gallery_count": sum(record["partition"] == "gallery" for record in records),
            "relevance_proxy": "same existing six-way category label; not human-reviewed similarity",
            "methods": image_comparison,
            "examples": image_examples,
        },
        "text_to_image": {
            "query_count": len(text_queries),
            "ground_truth_available": False,
            "methods": text_comparison,
            "queries": text_queries,
        },
        "human_evaluation": {
            **evaluate_review_rows(review_rows),
            "review_csv": str(output_dir / "human_review_template.csv"),
            "review_html": str(output_dir / "human_review.html"),
            "review_guide": str(output_dir / "human_review_guide.md"),
        },
        "visualizations": {},
    }
    report["reports"] = {
        "main": str(main_report_path),
        "image_to_image": str(image_report_path),
        "text_to_image": str(text_report_path),
    }

    for method in RANKING_METHODS:
        image_path = output_dir / f"image_to_image_{method}_top5.png"
        text_path = output_dir / f"text_to_image_{method}_top5.png"
        write_image_ranking_sheet(
            image_examples,
            records_by_id,
            image_path,
            method=method,
        )
        write_text_ranking_sheet(
            text_queries,
            records_by_id,
            text_path,
            method=method,
        )
        report["visualizations"][method] = {
            "image_to_image": str(image_path),
            "text_to_image": str(text_path),
            "image_sheet_query_limit": min(18, len(image_examples)),
            "resolution_dpi": 300,
        }

    _write_json_exclusive(output_dir / "benchmark.json", report)
    reports_dir.mkdir(parents=True, exist_ok=True)
    image_report_path.write_text(_image_report(report, output_dir), encoding="utf-8")
    text_report_path.write_text(_text_report(report, output_dir), encoding="utf-8")
    main_report_path.write_text(
        f"""# FashionCLIP retrieval quality improvement

## Summary

- Source benchmark run: `{source_run.name}`; all prior reports and artifacts are preserved.
- Model revision: `{MODEL_REVISION}`. Image embeddings reused from the isolated cache; image embeddings were not recalculated and no weights were downloaded.
- Dataset: {len(records)} deduplicated images; query image is excluded from image-to-image results.
- Exact duplicate files removed before split: {report['dataset']['exact_duplicates_removed']}; near-duplicate files removed: {report['dataset']['near_duplicates_removed']}.
- Ranking methods compared: cosine baseline, duplicate-filtered cosine, and MMR diversity reranking (lambda={args.diversity_lambda:.2f}).
- Text prompts: {len(queries)} detailed queries, with Top-10 rankings retained for each method.
- Human-reviewed relevance data: not collected. The CSV output is an unlabelled review template; no human labels or text-relevance ground truth were fabricated.
- No production Flutter code, shipped classifier, or recommendation logic was changed.

## Reports and artifacts

- Image-to-image: `{image_report_path.name}`
- Text-to-image: `{text_report_path.name}`
- Machine-readable results and all method rankings: `{output_dir.name}/benchmark.json`
- Human-review template: `{output_dir.name}/human_review_template.csv`
- Visual human-review workflow: `{output_dir.name}/human_review.html`
- Human-review instructions: `{output_dir.name}/human_review_guide.md`

## Interpretation and limitations

Duplicate detection and filtering run before embedding generation in the source dataset audit. Therefore, exact/near duplicate removal during this run may have no effect on ranking order; compare measured Top-5 overlaps rather than assuming improvement. The baseline uses the same duplicate-audited gallery, and category metrics are only a broad label proxy. MMR's diversity is embedding-space dissimilarity, not style/occasion/outfit compatibility. No reranker is recommended as superior without completed human ratings.

The previous inspected 341-image classifier validation/test set was not used. Text-to-image Precision@5, NDCG@5, MRR and Recall@5 are unavailable until independent human review, and Recall@5 additionally requires a known total count of relevant gallery images per query.

## Human evaluation status

Status: `{report['human_evaluation']['status']}`. Fill the permitted judgment values in the CSV, then score a separate copy:

```powershell
python ml\\experiments\\fashionclip_benchmark\\human_evaluation.py `
  --input <completed-review.csv> `
  --output <new-results-folder>\\human_eval_metrics.json
```

""",
        encoding="utf-8",
    )
    return report


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Compare FashionCLIP retrieval ranking quality without recomputing image embeddings"
    )
    parser.add_argument("--source-run", type=Path, default=DEFAULT_SOURCE_RUN)
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=RESULTS_DIR / datetime.now(timezone.utc).strftime("retrieval-quality-%Y%m%dT%H%M%SZ"),
    )
    parser.add_argument(
        "--report-stem",
        default=datetime.now(timezone.utc).strftime("FASHIONCLIP_RETRIEVAL_QUALITY_%Y%m%d_%H%M%S"),
    )
    parser.add_argument("--device", choices=("auto", "cpu", "cuda"), default="auto")
    parser.add_argument("--diversity-lambda", type=float, default=DIVERSITY_LAMBDA)
    parser.add_argument("--text-query", action="append")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    result = run(args)
    print(json.dumps({
        "status": result["status"],
        "output_dir": str(args.output_dir),
        "reports": result["reports"],
        "image_queries": result["image_to_image"]["query_count"],
        "text_queries": result["text_to_image"]["query_count"],
        "human_evaluation_status": result["human_evaluation"]["status"],
    }, indent=2))


if __name__ == "__main__":
    main()
