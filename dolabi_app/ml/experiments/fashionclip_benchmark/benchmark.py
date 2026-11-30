from __future__ import annotations

import argparse
import csv
import json
import os
import platform
import sys
import threading
import time
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import numpy as np
import psutil

from config import (
    DEFAULT_BATCH_SIZE,
    DEFAULT_DATASET_ROOT,
    DEFAULT_QUERY_FRACTION,
    DEFAULT_SEED,
    MODEL_ID,
    MODEL_REVISION,
    REPORTS_DIR,
    RESULTS_DIR,
    TEXT_QUERIES,
)

# Set this before importing Transformers/Hugging Face Hub so weights stay local
# to this isolated benchmark even when the user has a global cache configured.
os.environ["HF_HOME"] = str(
    Path(__file__).resolve().parent / ".cache" / "huggingface"
)

from dataset_audit import audit_dataset
from embedding_generator import generate_or_load_embeddings
from evaluation import evaluate_image_retrieval, evaluate_text_retrieval
from model_loader import load_encoder
from visualize_results import (
    write_class_metrics_svg,
    write_retrieval_contact_sheet,
    write_text_contact_sheet,
    write_tsne_visualization,
)


class _PeakRssMonitor:
    def __init__(self) -> None:
        self.process = psutil.Process()
        self.base_rss = self.process.memory_info().rss
        self.peak_rss = self.base_rss
        self.stop_event = threading.Event()
        self.thread = threading.Thread(target=self._sample, daemon=True)

    def _sample(self) -> None:
        while not self.stop_event.wait(0.05):
            try:
                self.peak_rss = max(self.peak_rss, self.process.memory_info().rss)
            except psutil.Error:
                return

    def __enter__(self) -> "_PeakRssMonitor":
        self.thread.start()
        return self

    def __exit__(self, *_: Any) -> None:
        self.stop_event.set()
        self.thread.join()
        self.peak_rss = max(self.peak_rss, self.process.memory_info().rss)


def _new_run_dir(path: Path | None) -> Path:
    target = path or RESULTS_DIR / datetime.now(timezone.utc).strftime("run-%Y%m%dT%H%M%SZ")
    if target.exists():
        raise FileExistsError(f"Refusing to overwrite benchmark output directory: {target}")
    target.mkdir(parents=True)
    return target


def _write_json_exclusive(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", encoding="utf-8") as stream:
        json.dump(payload, stream, indent=2, ensure_ascii=False)
        stream.write("\n")


def _write_csv_exclusive(path: Path, fieldnames: list[str], rows: list[dict[str, Any]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", newline="", encoding="utf-8") as stream:
        writer = csv.DictWriter(stream, fieldnames=fieldnames)
        writer.writeheader()
        writer.writerows(rows)


def _environment() -> dict[str, Any]:
    result: dict[str, Any] = {
        "python": sys.version,
        "platform": platform.platform(),
        "processor": platform.processor(),
        "logical_cpu_count": os.cpu_count(),
        "psutil_version": psutil.__version__,
        "numpy_version": np.__version__,
    }
    try:
        import torch

        result.update({
            "torch_version": torch.__version__,
            "cuda_available": torch.cuda.is_available(),
            "cuda_device": torch.cuda.get_device_name(0) if torch.cuda.is_available() else None,
        })
    except ImportError:
        result.update({"torch_version": None, "cuda_available": False, "cuda_device": None})
    try:
        import transformers

        result["transformers_version"] = transformers.__version__
    except ImportError:
        result["transformers_version"] = None
    return result


def _markdown_report(report: dict[str, Any]) -> str:
    dataset = report["dataset"]
    audit = report["dataset_audit"]
    retrieval = report.get("image_to_image", {})
    runtime = report.get("runtime", {})
    class_metrics = retrieval.get("per_class", {})
    class_rows = []
    for label, metrics in class_metrics.items():
        class_rows.append(
            f"| {label} | {metrics.get('queries', 0)} | "
            f"{metrics.get('recall_at_1', 0):.3f} | {metrics.get('recall_at_3', 0):.3f} | "
            f"{metrics.get('recall_at_5', 0):.3f} | {metrics.get('mrr', 0):.3f} | "
            f"{metrics.get('average_precision', 0):.3f} |"
        )
    macro = retrieval.get("class_macro", {})
    metrics_available = bool(retrieval.get("per_class"))
    text_rows = []
    for result in report.get("text_to_image", []):
        top = result.get("top_results", [])
        text_rows.append(
            f"| {result['query']} | " + "; ".join(
                f"{item['id']} ({item['label']}, {item['score']:.3f})" for item in top
            ) + " | No human relevance labels |"
        )
    examples = retrieval.get("examples", [])
    best = max(examples, key=lambda row: row["metrics"].get("recall_at_5", -1), default=None)
    worst = min(examples, key=lambda row: row["metrics"].get("recall_at_5", 2), default=None)
    best_text = (
        f"`{best['query_id']}` ({best['query_label']}), category Recall@5 "
        f"{best['metrics']['recall_at_5']:.3f}"
        if best else "Not available"
    )
    worst_text = (
        f"`{worst['query_id']}` ({worst['query_label']}), category Recall@5 "
        f"{worst['metrics']['recall_at_5']:.3f}"
        if worst else "Not available"
    )
    model_state = report.get("model", {})
    model_load_seconds = runtime.get("model_load_seconds")
    model_load_display = (
        f"{model_load_seconds:.2f}"
        if isinstance(model_load_seconds, (int, float))
        else "Not measured; load blocked"
    )
    model_status = report.get(
        "status",
        "completed" if model_state.get("loaded") else "not run",
    )
    tsne = report.get("visualizations", {}).get("tsne", "Not run")
    class_table = (
        f"""| Category | Queries | Recall@1 | Recall@3 | Recall@5 | MRR | mAP |
|---|---:|---:|---:|---:|---:|---:|
{chr(10).join(class_rows)}
| Macro average | — | {macro.get('recall_at_1', 0):.3f} | {macro.get('recall_at_3', 0):.3f} | {macro.get('recall_at_5', 0):.3f} | {macro.get('mrr', 0):.3f} | {macro.get('average_precision', 0):.3f} |"""
        if metrics_available else
        "Not measured: no model was loaded or evaluated."
    )
    text_table = (
        f"""| Text query | Top-5 results (image id, category, cosine score) | Ground truth |
|---|---|---|
{chr(10).join(text_rows)}"""
        if text_rows else
        "Not measured: no model was loaded or evaluated."
    )
    visual_paths = (
        f"""- Image query/top-5 contact sheet: `results/{report.get('run_id', '')}/image_retrieval_examples.png`
- Text query/top-5 contact sheet: `results/{report.get('run_id', '')}/text_query_top5.png`
- Class retrieval chart: `results/{report.get('run_id', '')}/class_retrieval.svg`
- t-SNE: {tsne}"""
        if metrics_available else
        "No retrieval visualizations were generated because the model was not evaluated."
    )
    return f"""# FashionCLIP Benchmark Report

## Executive summary

- Status: {model_status}; this is a research-only semantic retrieval benchmark.
- Model load error: {model_state.get('load_error', 'None')}.
- Model: `{model_state.get('id', MODEL_ID)}` at revision `{model_state.get('revision', MODEL_REVISION)}`.
- No production classifier, Flutter code, recommendation logic, API, or schema was changed.
- The benchmark uses only the existing classifier training partition. The already inspected 341-image validation/test set was not used.
- Same-category retrieval metrics below use existing category labels as a proxy. They do not prove fine-grained visual similarity or outfit compatibility.
- Text retrieval outputs are exploratory: there are no human-reviewed relevant-image labels, so text-query Recall@K/MRR/mAP are not reported.

## Model, software, and hardware

| Property | Value |
|---|---|
| Hugging Face model | `{model_state.get('id', MODEL_ID)}` |
| Pinned revision | `{model_state.get('revision', MODEL_REVISION)}` |
| Model loading | {model_load_display} seconds ({'download/cache effects may be included' if model_state.get('weights_downloaded_this_run') else 'local checkpoint; no weights downloaded this run'}) |
| Device | {runtime.get('device', 'Not measured')} |
| Embedding dimension | {runtime.get('embedding_dimension', 'Not measured')} |
| Weights downloaded during this run | {model_state.get('weights_downloaded_this_run', 'Not measured')} |
| Pinned snapshot cached size | {model_state.get('pinned_snapshot_bytes', 'Not measured')} bytes |
| Memory | peak process RSS {runtime.get('peak_process_rss_mib', 'Not measured')} MiB; increase over start {runtime.get('peak_rss_delta_mib', 'Not measured')} MiB |
| Inference latency | mean {runtime.get('latency_ms_mean', 'Not measured')} ms/item; median {runtime.get('latency_ms_median', 'Not measured')} ms/item; p95 {runtime.get('latency_ms_p95', 'Not measured')} ms/item |
| Throughput | {runtime.get('throughput_images_per_second', 'Not measured')} images/second |

Model load time is a single-run measurement and is not a repeated warm-start estimate. CPU/GPU memory includes framework/runtime overhead.

## Dataset provenance, license, and leakage

- Source: `{dataset.get('source_url')}`
- License evidence: `{dataset.get('license_file')}` contains CC0 1.0; the repository dataset documentation states that the source permits commercial use. This benchmark uses the repository's existing prepared training partition only.
- Commercial use: source declares CC0; verify upstream provenance/attribution obligations before redistributing images or benchmark artifacts.
- Training-partition images discovered: {audit.get('valid_images', 0)} valid of {sum(audit.get('observed_counts', {}).values())} image files.
- Unique representatives evaluated after duplicate filtering: {audit.get('unique_images_after_duplicate_audit', 0)}.
- Exact duplicate files removed: {audit.get('exact_duplicates_removed', 0)}; perceptual duplicate files removed: {audit.get('near_duplicates_removed', 0)}; cross-label duplicate components excluded: {audit.get('cross_label_duplicate_groups_excluded', 0)}.
- Images excluded for cross-label duplicate ambiguity: {audit.get('cross_label_images_excluded', 'Not recorded')}.
- Corrupted/unreadable files excluded: {len(audit.get('invalid_images', []))}.
- Query/gallery partition: {audit.get('query_fraction', 0):.0%} query groups, remaining items in gallery; duplicate groups were kept in one partition and the script asserts zero overlap.
- Product/listing/person identity metadata is not present. Perceptual hashes mitigate exact/near-copy leakage but cannot guarantee identity-level independence.

### Category distribution

| Category | Total | Query | Gallery |
|---|---:|---:|---:|
{chr(10).join(f"| {label} | {counts['total']} | {counts['query']} | {counts['gallery']} |" for label, counts in audit.get('class_counts', {}).items())}

## Image-to-image category retrieval

Relevance is defined as “same existing six-way category label.” This evaluates broad category-neighbor structure only. It is not a human-rated visual similarity test.

{class_table}

Precision@1/3/5 class-macro: {f"{macro.get('precision_at_1', 0):.3f} / {macro.get('precision_at_3', 0):.3f} / {macro.get('precision_at_5', 0):.3f}" if metrics_available else "Not measured"}.

Mean cosine similarity for same-category pairs: {retrieval.get('mean_cosine_similarity', {}).get('relevant_category_pairs', 'Not measured')}; different-category pairs: {retrieval.get('mean_cosine_similarity', {}).get('irrelevant_category_pairs', 'Not measured')}.

Nearest-neighbor label confusion and Top-5 neighbor-label distribution are saved in `results/{report.get('run_id', '')}/benchmark.json`. Example category-consistent retrieval: {best_text}. Category-mismatched example: {worst_text}. These are label-proxy examples, not human-judged wins/failures.

{"![Class retrieval chart](../results/" + report.get("run_id", "") + "/class_retrieval.svg)" if metrics_available else ""}

## Text-to-image retrieval

These queries produce ranked images and raw cosine scores only. Similarity scores are not calibrated probabilities and do not indicate outfit compatibility.

{text_table}

{"![Text query retrieval examples](../results/" + report.get("run_id", "") + "/text_query_top5.png)" if metrics_available else ""}

## Visualizations

{visual_paths}

## Comparison with current Dolabi capability

Dolabi's production classifier is a local TFLite six-category classifier; it returns a garment category but does not produce a shared image/text embedding or semantic nearest-neighbor ranking. FashionCLIP {'was loaded and evaluated for image/text embeddings and category-proxy retrieval' if model_state.get('loaded') else 'could not be loaded, so no model-level embedding/retrieval capability was measured'}. The existing classifier's reported 84.75% on its previously inspected 341-image set is not directly comparable to the category-retrieval metrics above, and that set was excluded here.

## Missing evidence and limitations

1. No human-reviewed image similarity judgments; same-category labels are a coarse proxy.
2. No positive-ID annotations for text queries; text Recall@K, MRR, and mAP cannot be calculated.
3. No human-reviewed outfit compatibility dataset; no compatibility claim or score is produced.
4. No product/person/source identifiers; the data is split by exact and dHash duplicate groups, not identity metadata.
5. Existing dataset class labels do not establish color, pattern, style, occasion, or seasonal ground truth.
6. Results use a small CC0 pilot source and one pinned model revision; they do not establish broad-domain or production quality.
7. t-SNE is exploratory only and cannot establish retrieval quality.

## Recommendation

**Continue research; do not integrate into production.** The pipeline can measure broad category retrieval and expose semantic text-ranking examples, but production value is not established without a separately human-reviewed relevance set, identity-level split metadata, and a comparison using the same retrieval task. Do not interpret FashionCLIP similarity as outfit compatibility.
"""


def run(args: argparse.Namespace) -> dict[str, Any]:
    report_path = args.report or REPORTS_DIR / "FASHIONCLIP_BENCHMARK_REPORT.md"
    if report_path.exists():
        raise FileExistsError(f"Refusing to overwrite benchmark report: {report_path}")
    output_dir = _new_run_dir(args.output_dir)
    dataset = audit_dataset(
        args.dataset_root,
        seed=args.seed,
        query_fraction=args.query_fraction,
        phash_distance=args.phash_distance,
    )
    _write_json_exclusive(output_dir / "dataset_audit.json", dataset)
    records = dataset["records"]

    report: dict[str, Any] = {
        "run_id": output_dir.name,
        "created_utc": datetime.now(timezone.utc).isoformat(),
        "dataset": {
            "root": dataset["root"],
            "source_url": "https://github.com/alexeygrigorev/clothing-dataset-small",
            "license_file": str(
                Path(__file__).resolve().parents[2] / "source" / "clothing-dataset-small" / "LICENSE"
            ),
            "license": "CC0 1.0 Universal, as documented by ml/DATASET.md",
            "commercial_use": "permitted by upstream CC0 declaration; provenance still requires review",
            "partition_used": dataset["source_partition"],
            "image_count": dataset["unique_images_after_duplicate_audit"],
            "query_count": dataset["class_counts"],
        },
        "dataset_audit": {
            key: value for key, value in dataset.items() if key != "records"
        },
        "model": {
            "id": MODEL_ID,
            "revision": MODEL_REVISION,
            "license": "Apache-2.0 (Hugging Face model-card metadata)",
            "loaded": False,
            "weights_downloaded_this_run": False,
        },
        "environment": _environment(),
    }
    if args.audit_only:
        report["status"] = "audit_only_model_not_loaded"
        _write_json_exclusive(output_dir / "benchmark.json", report)
        report_path.parent.mkdir(parents=True, exist_ok=True)
        with report_path.open("x", encoding="utf-8") as stream:
            stream.write(_markdown_report(report))
        return report

    with _PeakRssMonitor() as memory_monitor:
        model_load_started = time.perf_counter()
        try:
            encoder, model_info = load_encoder(args.device)
        except RuntimeError as error:
            report["status"] = "model_load_blocked"
            report["model"]["load_error"] = str(error)
            report["model"]["weights_downloaded_this_run"] = False
            snapshot = (
                Path(os.environ["HF_HOME"])
                / "hub"
                / "models--Marqo--marqo-fashionCLIP"
                / "snapshots"
                / MODEL_REVISION
            )
            cache_root = (
                Path(os.environ["HF_HOME"])
                / "hub"
                / "models--Marqo--marqo-fashionCLIP"
            )
            report["model"]["pinned_snapshot_cached_bytes"] = (
                sum(path.stat().st_size for path in snapshot.rglob("*") if path.is_file())
                if snapshot.is_dir() else 0
            )
            report["model"]["incomplete_download_bytes"] = sum(
                path.stat().st_size
                for path in cache_root.rglob("*.incomplete")
                if path.is_file()
            ) if cache_root.is_dir() else 0
            report["runtime"] = {
                "model_load_attempt_seconds": time.perf_counter() - model_load_started,
                "inference": "Not measured because the pinned model could not be loaded",
            }
            _write_json_exclusive(output_dir / "benchmark.json", report)
            report_path.parent.mkdir(parents=True, exist_ok=True)
            with report_path.open("x", encoding="utf-8") as stream:
                stream.write(_markdown_report(report))
            return report
        report["model"].update({"loaded": True, **model_info})
        report["model"]["license"] = "Apache-2.0 (Hugging Face model-card metadata)"
        records, embeddings, embedding_info = generate_or_load_embeddings(
            encoder,
            records,
            output_dir.parent / "cache",
            model_id=MODEL_ID,
            revision=MODEL_REVISION,
            batch_size=args.batch_size,
        )
        text_started = time.perf_counter()
        text_vectors = encoder.encode_texts(list(args.text_query or TEXT_QUERIES))
        text_elapsed = time.perf_counter() - text_started
        report["runtime"] = {
            "device": model_info["device"],
            "model_load_seconds": model_info["load_seconds"],
            "embedding_dimension": int(embeddings.shape[1]),
            "image_count": len(records),
            "image_embedding_cache_hit": embedding_info["cache_hit"],
            "embedding_storage_bytes": embedding_info["embedding_storage_bytes"],
            "embedding_generation_seconds": embedding_info["generated_seconds"],
            "throughput_images_per_second": embedding_info["throughput_images_per_second"],
            "latency_ms_mean": embedding_info["latency_ms_mean"],
            "latency_ms_median": embedding_info["latency_ms_median"],
            "latency_ms_p95": embedding_info["latency_ms_p95"],
            "invalid_images_during_embedding": embedding_info["invalid_images"],
            "text_query_count": len(args.text_query or TEXT_QUERIES),
            "text_embedding_seconds": text_elapsed,
        }
        report["runtime"]["peak_process_rss_mib"] = memory_monitor.peak_rss / (1024 * 1024)
        report["runtime"]["peak_rss_delta_mib"] = (
            memory_monitor.peak_rss - memory_monitor.base_rss
        ) / (1024 * 1024)
        report["runtime"]["starting_process_rss_mib"] = memory_monitor.base_rss / (1024 * 1024)
        if model_info["device"] == "cuda":
            report["runtime"]["peak_cuda_allocated_mib"] = (
                encoder.torch.cuda.max_memory_allocated() / (1024 * 1024)
            )

    retrieval = evaluate_image_retrieval(records, embeddings)
    text_results = evaluate_text_retrieval(
        list(args.text_query or TEXT_QUERIES),
        text_vectors,
        records,
        embeddings,
    )
    report["image_to_image"] = retrieval
    report["text_to_image"] = text_results
    report["visualizations"] = {}
    records_by_id = {record["id"]: record for record in records}
    write_retrieval_contact_sheet(
        retrieval["examples"],
        records_by_id,
        output_dir / "image_retrieval_examples.png",
    )
    write_text_contact_sheet(
        text_results,
        records_by_id,
        output_dir / "text_query_top5.png",
    )
    write_class_metrics_svg(retrieval["per_class"], output_dir / "class_retrieval.svg")
    report["visualizations"]["tsne"] = write_tsne_visualization(
        records,
        embeddings,
        output_dir / "embedding_tsne.png",
        seed=args.seed,
    )
    _write_json_exclusive(output_dir / "benchmark.json", report)

    _write_csv_exclusive(
        output_dir / "class_metrics.csv",
        ["class", "queries", "precision_at_1", "precision_at_3", "precision_at_5",
         "recall_at_1", "recall_at_3", "recall_at_5", "mrr", "average_precision"],
        [
            {"class": label, **metrics}
            for label, metrics in retrieval["per_class"].items()
        ],
    )
    _write_csv_exclusive(
        output_dir / "text_retrieval.csv",
        ["query", "rank", "image_id", "label", "cosine_similarity", "ground_truth_available"],
        [
            {
                "query": result["query"],
                "rank": rank,
                "image_id": item["id"],
                "label": item["label"],
                "cosine_similarity": item["score"],
                "ground_truth_available": False,
            }
            for result in text_results
            for rank, item in enumerate(result["top_results"], start=1)
        ],
    )
    report_path.parent.mkdir(parents=True, exist_ok=True)
    with report_path.open("x", encoding="utf-8") as stream:
        stream.write(_markdown_report(report))
    return report


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Isolated FashionCLIP embedding and retrieval benchmark")
    parser.add_argument("--dataset-root", type=Path, default=DEFAULT_DATASET_ROOT)
    parser.add_argument("--output-dir", type=Path)
    parser.add_argument("--report", type=Path)
    parser.add_argument("--batch-size", type=int, default=DEFAULT_BATCH_SIZE)
    parser.add_argument("--seed", type=int, default=DEFAULT_SEED)
    parser.add_argument("--query-fraction", type=float, default=DEFAULT_QUERY_FRACTION)
    parser.add_argument("--phash-distance", type=int, default=4)
    parser.add_argument("--device", choices=("auto", "cpu", "cuda"), default="auto")
    parser.add_argument("--text-query", action="append", help="Repeat to replace the default exploratory text queries")
    parser.add_argument("--audit-only", action="store_true", help="Audit data and emit a limitation report without loading FashionCLIP")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    report = run(args)
    print(json.dumps({
        "status": report.get("status", "completed"),
        "run_id": report["run_id"],
        "model_loaded": report["model"]["loaded"],
        "report": str(args.report or REPORTS_DIR / "FASHIONCLIP_BENCHMARK_REPORT.md"),
        "output_dir": str(args.output_dir or RESULTS_DIR / report["run_id"]),
    }, indent=2))


if __name__ == "__main__":
    main()
