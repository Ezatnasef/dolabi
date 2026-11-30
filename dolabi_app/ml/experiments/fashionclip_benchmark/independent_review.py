from __future__ import annotations

import argparse
import csv
import html
import json
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import numpy as np

from config import MODEL_ID, MODEL_REVISION, PACKAGE_DIR, RESULTS_DIR
from embedding_generator import _read_cache
from retrieval import rank_gallery_variants

DEFAULT_BENCHMARK = RESULTS_DIR / "retrieval-quality-20261107T013800Z"
METHODS = ("cosine", "deduplicated_cosine", "diversity_mmr")
REVIEW_FIELDS = (
    "task",
    "query_id",
    "query_text",
    "query_image_path",
    "result_id",
    "result_image_path",
    "result_category",
    "ranking_positions",
    "cosine_similarity",
    "reviewer_id",
    "judgment",
    "reviewer_comment",
    "relevant_gallery_total",
)


def _inside_benchmark(path: Path, label: str) -> Path:
    resolved = path.resolve()
    try:
        resolved.relative_to(PACKAGE_DIR.resolve())
    except ValueError as error:
        raise ValueError(f"{label} must remain inside {PACKAGE_DIR}") from error
    return resolved


def _exclusive_json(path: Path, value: Any) -> None:
    with path.open("x", encoding="utf-8") as stream:
        json.dump(value, stream, indent=2, ensure_ascii=False)
        stream.write("\n")


def _load_image_embeddings(
    records: list[dict[str, Any]],
) -> tuple[np.ndarray, Path]:
    expected_ids = [record["id"] for record in records]
    matches: list[tuple[np.ndarray, Path]] = []
    for metadata_path in sorted((RESULTS_DIR / "cache").glob("embeddings-*.json")):
        metadata = json.loads(metadata_path.read_text(encoding="utf-8"))
        key = metadata.get("cache_key")
        if not isinstance(key, str):
            continue
        cache_path = metadata_path.with_suffix(".npz")
        if not cache_path.is_file():
            continue
        embeddings, record_ids, _ = _read_cache(cache_path, key)
        if record_ids == expected_ids:
            matches.append((embeddings, cache_path))
    if len(matches) != 1:
        raise ValueError(
            "Expected one existing cached image-embedding matrix matching the "
            f"review split; found {len(matches)}"
        )
    return matches[0]


def _merge_rankings(
    query: dict[str, Any],
    rankings: dict[str, list[dict[str, Any]]],
    records_by_id: dict[str, dict[str, Any]],
) -> list[dict[str, Any]]:
    if set(rankings) != set(METHODS):
        raise ValueError(f"Expected rankings for exactly these methods: {METHODS}")
    merged: dict[str, dict[str, Any]] = {}
    for method in METHODS:
        results = rankings.get(method)
        if not isinstance(results, list) or len(results) != 10:
            raise ValueError(f"{method} must provide exactly Top-10 results")
        method_result_ids = [str(result["id"]) for result in results]
        if len(set(method_result_ids)) != 10:
            raise ValueError(f"{method} Top-10 contains duplicate result ids")
        for rank, result in enumerate(results, start=1):
            result_id = str(result["id"])
            if result_id == query["query_id"]:
                raise ValueError(f"Query image appears in its own results: {result_id}")
            record = records_by_id.get(result_id)
            if record is None:
                raise ValueError(f"Unknown result id in benchmark rankings: {result_id}")
            entry = merged.setdefault(result_id, {
                "task": query["task"],
                "query_id": query["query_id"],
                "query_text": query["query_text"],
                "query_image_path": query["query_image_path"],
                "result_id": result_id,
                "result_image_path": record["path"],
                "result_category": record["label"],
                "ranking_positions": {},
                "cosine_similarity": {},
            })
            if entry["result_category"] != result["label"]:
                raise ValueError(f"Result category mismatch for {result_id}")
            score = float(result["score"])
            prior_scores = entry["cosine_similarity"]
            if prior_scores and not np.isclose(
                score,
                next(iter(prior_scores.values())),
                rtol=0.0,
                atol=1e-6,
            ):
                raise ValueError(f"Cosine score mismatch across methods for {result_id}")
            entry["ranking_positions"][method] = rank
            entry["cosine_similarity"][method] = score
    rows = [
        {
            **row,
            "ranking_positions": json.dumps(row["ranking_positions"], sort_keys=True),
            "cosine_similarity": json.dumps(row["cosine_similarity"], sort_keys=True),
        }
        for row in merged.values()
    ]
    return sorted(
        rows,
        key=lambda row: (
            min(json.loads(row["ranking_positions"]).values()),
            row["result_id"],
        ),
    )


def build_review_manifest(benchmark_dir: Path) -> tuple[dict[str, Any], list[dict[str, str]]]:
    benchmark_dir = _inside_benchmark(benchmark_dir, "Benchmark directory")
    benchmark_path = benchmark_dir / "benchmark.json"
    if not benchmark_path.is_file():
        raise FileNotFoundError(f"Missing retrieval benchmark: {benchmark_path}")
    benchmark = json.loads(benchmark_path.read_text(encoding="utf-8"))
    if benchmark.get("model", {}).get("id") != MODEL_ID:
        raise ValueError("Unexpected FashionCLIP model id")
    if benchmark.get("model", {}).get("revision") != MODEL_REVISION:
        raise ValueError("Unexpected FashionCLIP model revision")
    source_run = Path(benchmark["source_run"])
    try:
        source_run.resolve().relative_to(PACKAGE_DIR.resolve())
    except ValueError as error:
        raise ValueError("The source benchmark must be inside the isolated benchmark folder") from error
    audit_path = source_run / "dataset_audit.json"
    if not audit_path.is_file():
        raise FileNotFoundError(f"Missing source dataset audit: {audit_path}")
    audit = json.loads(audit_path.read_text(encoding="utf-8"))
    records = audit.get("records")
    if not isinstance(records, list) or not records:
        raise ValueError("Source dataset audit contains no image records")
    records_by_id = {record["id"]: record for record in records}
    if len(records_by_id) != len(records):
        raise ValueError("Source dataset audit contains duplicate image ids")
    embeddings, cache_path = _load_image_embeddings(records)
    if len(embeddings) != len(records) or embeddings.ndim != 2:
        raise ValueError("Cached image embeddings do not align with audited images")

    query_indices = [i for i, record in enumerate(records) if record["partition"] == "query"]
    gallery_indices = [i for i, record in enumerate(records) if record["partition"] == "gallery"]
    gallery_records = [records[index] for index in gallery_indices]
    gallery_vectors = embeddings[gallery_indices]
    image_rows: list[dict[str, Any]] = []
    for index in query_indices:
        record = records[index]
        query = {
            "task": "image_to_image",
            "query_id": record["id"],
            "query_text": "",
            "query_image_path": record["path"],
        }
        rankings = rank_gallery_variants(
            embeddings[index],
            gallery_vectors,
            gallery_records,
            query_record=record,
            top_k=10,
            diversity_lambda=0.75,
        )
        image_rows.extend(_merge_rankings(query, rankings, records_by_id))

    text_rows: list[dict[str, Any]] = []
    text_results = benchmark.get("text_to_image", {}).get("queries")
    if not isinstance(text_results, list) or not text_results:
        raise ValueError("Benchmark has no text-to-image query results")
    if len(query_indices) != benchmark.get("image_to_image", {}).get("query_count"):
        raise ValueError("Source query split does not match the benchmark image-query count")
    if len(text_results) != benchmark.get("text_to_image", {}).get("query_count"):
        raise ValueError("Text query results do not match benchmark metadata")
    for result in text_results:
        query = {
            "task": "text_to_image",
            "query_id": result["query"],
            "query_text": result["query"],
            "query_image_path": "",
        }
        text_rows.extend(
            _merge_rankings(query, result.get("rankings", {}), records_by_id)
        )

    review_rows: list[dict[str, str]] = []
    for row in image_rows + text_rows:
        review_rows.append({
            **{field: str(row[field]) for field in REVIEW_FIELDS
               if field not in {"reviewer_id", "judgment", "reviewer_comment", "relevant_gallery_total"}},
            "reviewer_id": "",
            "judgment": "",
            "reviewer_comment": "",
            "relevant_gallery_total": "",
        })
    manifest = {
        "status": "awaiting_human_judgments",
        "benchmark_run_id": benchmark_dir.name,
        "source_benchmark_run_id": source_run.name,
        "model_id": MODEL_ID,
        "model_revision": MODEL_REVISION,
        "diversity_mmr_lambda": 0.75,
        "embedding_cache": str(cache_path.resolve()),
        "image_embeddings_recomputed": False,
        "model_weights_downloaded": False,
        "ranking_methods": list(METHODS),
        "judgment_labels": [
            "Highly relevant", "Relevant", "Partially relevant", "Not relevant"
        ],
        "image_to_image_query_count": len(query_indices),
        "text_to_image_query_count": len(text_results),
        "image_to_image_judgment_rows": len(image_rows),
        "text_to_image_judgment_rows": len(text_rows),
        "retrieved_depth_per_method": 10,
        "same_judgment_applies_to_method_ranks": (
            "Each unique query/result pair is judged once; ranking_positions "
            "maps that judgment to each method that returned the result."
        ),
        "records": review_rows,
    }
    return manifest, review_rows


def _reviewer_html(
    reviewer_id: str,
    rows: list[dict[str, str]],
) -> str:
    groups: dict[tuple[str, str], list[dict[str, str]]] = {}
    for index, row in enumerate(rows):
        groups.setdefault((row["task"], row["query_id"]), []).append({
            **row,
            "_index": str(index),
        })
    sections: list[str] = []
    for (task, query_id), query_rows in groups.items():
        first = query_rows[0]
        prompt = first["query_text"] or query_id
        if task == "image_to_image":
            query_uri = Path(first["query_image_path"]).resolve().as_uri()
            query_display = (
                f'<img class="query-image" src="{html.escape(query_uri, quote=True)}" '
                f'alt="Original query image">'
            )
            task_title = "Image-to-image"
        else:
            query_display = f'<p class="query-text">{html.escape(prompt)}</p>'
            task_title = "Text-to-image"
        table_rows: list[str] = []
        for row in query_rows:
            result_uri = Path(row["result_image_path"]).resolve().as_uri()
            query_pair = ""
            if task == "image_to_image":
                query_uri = Path(row["query_image_path"]).resolve().as_uri()
                query_pair = (
                    f'<img class="pair-query" src="{html.escape(query_uri, quote=True)}" '
                    'alt="Original query image" loading="lazy">'
                )
            ranks = json.loads(row["ranking_positions"])
            scores = json.loads(row["cosine_similarity"])
            rank_text = " · ".join(
                f"{html.escape(method)} rank {rank}"
                for method, rank in ranks.items()
            )
            score_text = " · ".join(
                f"{html.escape(method)} {float(score):.4f}"
                for method, score in scores.items()
            )
            options = ['<option value="">Select relevance</option>']
            options.extend(
                f'<option value="{label}">{label}</option>'
                for label in (
                    "Highly relevant",
                    "Relevant",
                    "Partially relevant",
                    "Not relevant",
                )
            )
            table_rows.append(
                "<tr>"
                f'<td><div class="image-pair">{query_pair}'
                f'<img class="result-image" src="{html.escape(result_uri, quote=True)}" '
                'alt="Retrieved result" loading="lazy"></div></td>'
                f'<td>{html.escape(row["result_category"])}</td>'
                f"<td>{rank_text}</td><td>{score_text}</td>"
                f'<td><select class="judgment" data-row="{row["_index"]}">'
                f'{"".join(options)}</select></td>'
                f'<td><textarea class="comment" data-row="{row["_index"]}" '
                'rows="2" placeholder="Optional comment"></textarea></td>'
                "</tr>"
            )
        label = f"{task_title} — {html.escape(prompt)}"
        sections.append(
            f'<details class="query" data-task="{task}"><summary>{label}</summary>'
            '<div class="query-panel">'
            f'<div class="query-reference"><strong>Query</strong>{query_display}</div>'
            '<label class="known-total">Known total relevant gallery items for this exact query '
            '(optional; do not enter the Top-10 count): '
            f'<input class="total" type="number" min="1" data-query="{html.escape(task + "|" + query_id, quote=True)}"></label>'
            '<div class="table-wrap"><table><thead><tr>'
            '<th>Retrieved result</th><th>Result category</th><th>Method and rank</th>'
            '<th>Cosine similarity (raw score)</th><th>Reviewer judgment</th><th>Optional comment</th>'
            '</tr></thead><tbody>'
            f'{"".join(table_rows)}</tbody></table></div></div></details>'
        )
    serialized = json.dumps(rows, ensure_ascii=False).replace("<", "\\u003c")
    fields = json.dumps(REVIEW_FIELDS)
    page = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>FashionCLIP independent review — {reviewer_id}</title>
<style>
body{{font:16px/1.5 Arial,sans-serif;margin:0;background:#f3f5f7;color:#17212b}}
header{{position:sticky;top:0;background:#17324d;color:#fff;padding:12px 20px;z-index:3;display:flex;gap:18px;align-items:center}}
button{{font-size:16px;padding:10px 15px;cursor:pointer}} main{{padding:16px}}
.notice{{background:#fff3cd;border:1px solid #e1ca82;padding:12px;margin:12px auto;max-width:1500px}}
.query{{max-width:1600px;margin:12px auto;background:#fff;border:1px solid #cbd4dd;border-radius:6px}}
summary{{padding:14px;font-weight:bold;cursor:pointer;background:#e8eef3}}
.query-panel{{padding:14px}}.query-reference{{display:flex;align-items:center;gap:16px;margin-bottom:12px}}
.query-image{{width:170px;height:170px;object-fit:contain;background:#f7f7f7}}
.query-text{{font-size:22px;font-weight:bold}}.known-total{{display:block;margin:10px 0}}
.table-wrap{{overflow-x:auto}}table{{border-collapse:collapse;width:100%;min-width:1100px}}
th,td{{border:1px solid #cbd4dd;padding:8px;vertical-align:middle;text-align:left}}
th{{background:#e8eef3}}.image-pair{{display:flex;gap:6px;align-items:center}}.result-image{{width:160px;height:160px;object-fit:contain;background:#f7f7f7}}
.pair-query{{width:90px;height:90px;object-fit:contain;background:#e8eef3}}
select{{min-width:190px;padding:8px}}textarea{{min-width:200px}}
.status{{font-weight:bold}}.progress{{margin-left:auto}}
</style></head>
<body><header><strong>Independent FashionCLIP review — {reviewer_id}</strong>
<button id="download" type="button">Export {reviewer_id}.csv snapshot</button>
<span class="progress" id="progress"></span></header>
<main><p class="notice"><b>Independent review:</b> this file contains only {reviewer_id}'s blank review session. Do not share judgments with the other reviewer before both submissions.
Judge retrieval relevance to the exact query, not outfit compatibility. The category and cosine score are descriptive only; cosine is not a probability.
For image queries, the original query is shown beside the result list. For text queries, the exact text is shown.</p>
{"".join(sections)}</main>
<script id="review-rows" type="application/json">{serialized}</script>
<script>
const rows=JSON.parse(document.getElementById("review-rows").textContent);
const fields={fields};
const reviewer="{reviewer_id}";
document.getElementById("progress").textContent=`0 / ${{rows.length}} judged`;
function updateProgress(){{
 const done=[...document.querySelectorAll("select.judgment")].filter(x=>x.value).length;
 document.getElementById("progress").textContent=`${{done}} / ${{rows.length}} judged`;
}}
document.querySelectorAll("select.judgment").forEach(x=>x.addEventListener("change",updateProgress));
document.getElementById("download").addEventListener("click",()=>{{
 const totals=new Map();
 document.querySelectorAll("input.total").forEach(input=>{{
   const value=input.value.trim();if(value)totals.set(input.dataset.query,value);
 }});
 document.querySelectorAll("select.judgment").forEach(select=>{{
   const i=Number(select.dataset.row);rows[i].judgment=select.value;
   rows[i].reviewer_id=reviewer;
   rows[i].reviewer_comment=document.querySelector(`textarea.comment[data-row="${{i}}"]`).value;
   rows[i].relevant_gallery_total=totals.get(rows[i].task+"|"+rows[i].query_id)||"";
 }});
 const quote=value=>'"'+String(value??"").replaceAll('"','""')+'"';
 const body=[fields.map(quote).join(","),...rows.map(row=>fields.map(k=>quote(row[k]??"")).join(","))].join("\\r\\n");
 const link=document.createElement("a");link.href=URL.createObjectURL(new Blob([body],{{type:"text/csv;charset=utf-8"}}));
 link.download="{reviewer_id}.csv";link.click();setTimeout(()=>URL.revokeObjectURL(link.href),1000);
}});
</script></body></html>"""
    return page


def _initial_awaiting_reports(output_dir: Path, metadata: dict[str, Any]) -> None:
    results = {
        "status": "awaiting_human_judgments",
        "metrics_calculated": False,
        "validation": {
            "reviewers_expected": ["reviewer_1", "reviewer_2"],
            "completed_judgments": {"reviewer_1": 0, "reviewer_2": 0},
            "missing_judgments": {
                "reviewer_1": metadata["total_judgment_rows"],
                "reviewer_2": metadata["total_judgment_rows"],
            },
            "invalid_judgments": 0,
            "duplicate_judgments": 0,
        },
        "image_to_image": None,
        "text_to_image": None,
        "reason": "No human-review labels have been collected.",
    }
    _exclusive_json(output_dir / "human_evaluation_results.json", results)
    _exclusive_json(output_dir / "evaluation_metadata.json", metadata)
    summary = f"""# FashionCLIP human evaluation — awaiting reviews

**Status: awaiting_human_judgments**

- Benchmark run: `{metadata['benchmark_run_id']}`
- Model revision: `{MODEL_REVISION}`
- Image-to-image queries: {metadata['image_to_image_query_count']}
- Text-to-image queries: {metadata['text_to_image_query_count']}
- Unique query/result judgments per reviewer: {metadata['total_judgment_rows']}
- Completed judgments: reviewer 1: 0; reviewer 2: 0
- Metrics have not been calculated. No ratings were generated or inferred.

Complete the independent files under `reviewer_1/` and `reviewer_2/`. The same
query/result pairs and original per-method ranks are present in both files.
After both are complete and validated, run `score_independent_reviews.py`.
"""
    (output_dir / "human_evaluation_summary.md").write_text(summary, encoding="utf-8")
    (output_dir / "reviewer_agreement.md").write_text(
        "# Reviewer agreement — awaiting reviews\n\n"
        "**Status: awaiting_human_judgments**\n\n"
        "Cohen's Kappa, weighted Kappa, raw agreement, and disagreements have "
        "not been calculated because no human judgments have been collected.\n",
        encoding="utf-8",
    )
    (output_dir / "method_comparison.md").write_text(
        "# Retrieval method comparison — awaiting reviews\n\n"
        "**Status: awaiting_human_judgments**\n\n"
        "No method-selection recommendation is made from category proxies. "
        "Human metrics and query-level paired bootstrap comparisons will be "
        "generated only after both reviewers' CSV files pass validation.\n",
        encoding="utf-8",
    )
    with (output_dir / "disagreement_cases.csv").open(
        "x", newline="", encoding="utf-8"
    ) as stream:
        csv.DictWriter(stream, fieldnames=[
            "task", "query_id", "result_id", "reviewer_1_judgment",
            "reviewer_2_judgment", "reviewer_1_comment", "reviewer_2_comment",
        ]).writeheader()


def prepare(output_dir: Path, benchmark_dir: Path) -> dict[str, Any]:
    output_dir = _inside_benchmark(output_dir, "Evaluation output directory")
    if output_dir.exists():
        raise FileExistsError(f"Refusing to overwrite review package: {output_dir}")
    benchmark_dir = _inside_benchmark(benchmark_dir, "Benchmark directory")
    manifest, rows = build_review_manifest(benchmark_dir)
    output_dir.mkdir(parents=True)
    manifest_path = output_dir / "review_manifest.json"
    _exclusive_json(manifest_path, manifest)
    reviewer_dirs: dict[str, str] = {}
    for reviewer_id in ("reviewer_1", "reviewer_2"):
        reviewer_dir = output_dir / reviewer_id
        reviewer_dir.mkdir()
        csv_path = reviewer_dir / f"{reviewer_id}.csv"
        html_path = reviewer_dir / "review.html"
        with csv_path.open("x", newline="", encoding="utf-8") as stream:
            fieldnames: list[str] = [str(field) for field in REVIEW_FIELDS]
            writer = csv.DictWriter(stream, fieldnames=fieldnames)
            writer.writeheader()
            reviewer_rows: list[dict[str, str]] = [{
                **row,
                "reviewer_id": reviewer_id,
            } for row in rows]
            writer.writerows(reviewer_rows)
        html_path.write_text(
            _reviewer_html(reviewer_id, rows),
            encoding="utf-8",
        )
        reviewer_dirs[reviewer_id] = str(reviewer_dir.resolve())

    metadata = {
        "status": "awaiting_human_judgments",
        "created_utc": datetime.now(timezone.utc).isoformat(),
        "evaluation_id": output_dir.name,
        "benchmark_run_id": manifest["benchmark_run_id"],
        "source_benchmark_run_id": manifest["source_benchmark_run_id"],
        "model_id": MODEL_ID,
        "model_revision": MODEL_REVISION,
        "device": "cached embeddings for images; no model loaded",
        "model_weights_downloaded": False,
        "image_embeddings_recomputed": False,
        "retrieval_methods": list(METHODS),
        "diversity_mmr_lambda": 0.75,
        "image_to_image_query_count": manifest["image_to_image_query_count"],
        "text_to_image_query_count": manifest["text_to_image_query_count"],
        "total_judgment_rows": len(rows),
        "retrieval_depth_per_method": 10,
        "reviewer_ids": ["reviewer_1", "reviewer_2"],
        "reviewer_dirs": reviewer_dirs,
        "label_mapping": {
            "Highly relevant": 3,
            "Relevant": 2,
            "Partially relevant": 1,
            "Not relevant": 0,
        },
        "binary_relevance": {
            "relevant": ["Highly relevant", "Relevant"],
            "not_relevant": ["Partially relevant", "Not relevant"],
        },
        "aggregation": (
            "Report each retrieval task separately. Per-method aggregate metrics "
            "will macro-average query-level metrics, with reviewers weighted equally. "
            "Paired bootstrap resamples query IDs and averages the two reviewer-level "
            "query metrics; it does not pool image and text tasks."
        ),
        "paired_bootstrap": {
            "seed": 42,
            "replicates": 2000,
            "confidence_level": 0.95,
        },
        "minimum_practical_ndcg_at_10_improvement": 0.02,
        "recall_at_5_policy": (
            "Only report when every query in a task has the same positive "
            "reviewer-supplied relevant-gallery total from both reviewers. "
            "Top-10 judged results do not define this denominator."
        ),
        "outputs": {
            "human_evaluation_results.json": "awaiting placeholder; final metrics deferred",
            "human_evaluation_summary.md": "awaiting placeholder; final metrics deferred",
            "reviewer_agreement.md": "awaiting placeholder; agreement deferred",
            "method_comparison.md": "awaiting placeholder; comparison deferred",
            "disagreement_cases.csv": "header-only placeholder; no disagreements fabricated",
            "evaluation_metadata.json": "this file",
        },
    }
    _initial_awaiting_reports(output_dir, metadata)
    (output_dir / "README.md").write_text(
        f"""# Independent FashionCLIP reviewer package

**Status: awaiting_human_judgments**

Benchmark: `{manifest['benchmark_run_id']}`; model revision:
`{MODEL_REVISION}`. This package contains {manifest['image_to_image_query_count']}
image queries and {manifest['text_to_image_query_count']} text queries. Each
reviewer receives the same {len(rows)} unique query/result pairs across all
three methods. Image Top-10 rankings were generated from the existing cached
image embeddings; no model weights were loaded and no embeddings were
regenerated.

## Independent sessions

- Reviewer 1: open `reviewer_1/review.html`, complete the judgments, then
  download and return `reviewer_1.csv` into `reviewer_1/`.
- Reviewer 2: open `reviewer_2/review.html`, complete the judgments, then
  download and return `reviewer_2.csv` into `reviewer_2/`.

The HTML pages contain no storage or retrieval of the other reviewer's labels.
Keep completed files separate and do not exchange them before both are
submitted. Each unique query/result is judged once, even when returned by
multiple methods; `ranking_positions` preserves each method's rank. The
image-to-image query image is displayed with its result list. Text queries
display their exact prompt. Result categories and cosine values are context
only; they are not relevance labels or probabilities.

Allowed labels are exactly: `Highly relevant`, `Relevant`, `Partially relevant`,
and `Not relevant`. Optional comments are allowed. Leave
`relevant_gallery_total` blank unless the reviewer knows the total number of
relevant items in the full gallery; the Top-10 result count is not a valid
denominator.

## Validation and final scoring

After both completed reviewer CSVs are in their respective folders, validate
and score with:

```powershell
ml\\experiments\\fashionclip_benchmark\\.venv\\Scripts\\python.exe `
  ml\\experiments\\fashionclip_benchmark\\score_independent_reviews.py `
  --evaluation-dir ml\\experiments\\fashionclip_benchmark\\results\\{output_dir.name}
```

The scorer refuses to produce final metrics when either CSV is missing,
incomplete, duplicated, has an invalid label/reviewer ID, or changes query/
result associations. It writes completed reports to a new `scored_<UTC>`
subdirectory so the reviewer files and initial awaiting reports remain
preserved. No final evaluation has been run.
""",
        encoding="utf-8",
    )
    return metadata


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Prepare two independent FashionCLIP human-review sessions from cached results"
    )
    parser.add_argument("--benchmark-dir", type=Path, default=DEFAULT_BENCHMARK)
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=RESULTS_DIR / datetime.now(timezone.utc).strftime("human-evaluation-%Y%m%dT%H%M%SZ"),
    )
    args = parser.parse_args()
    result = prepare(args.output_dir, args.benchmark_dir)
    print(json.dumps({
        "status": result["status"],
        "evaluation_id": result["evaluation_id"],
        "output_dir": str(args.output_dir),
        "image_queries": result["image_to_image_query_count"],
        "text_queries": result["text_to_image_query_count"],
        "judgment_rows_per_reviewer": result["total_judgment_rows"],
        "image_embeddings_recomputed": result["image_embeddings_recomputed"],
        "model_weights_downloaded": result["model_weights_downloaded"],
    }, indent=2))


if __name__ == "__main__":
    main()
