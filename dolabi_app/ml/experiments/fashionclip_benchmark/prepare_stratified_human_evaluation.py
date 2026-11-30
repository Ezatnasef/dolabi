from __future__ import annotations

import argparse
import csv
import hashlib
import html
import json
import random
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

from config import LABELS, MODEL_ID, MODEL_REVISION, PACKAGE_DIR, RESULTS_DIR

METHODS = ("cosine", "deduplicated_cosine", "diversity_mmr")
JUDGMENT_LABELS = (
    "Highly relevant",
    "Relevant",
    "Partially relevant",
    "Not relevant",
)
REVIEW_FIELDS = (
    "task",
    "query_id",
    "query_text",
    "query_image_path",
    "query_category",
    "query_sha256",
    "query_duplicate_group",
    "result_id",
    "result_image_path",
    "result_category",
    "result_sha256",
    "result_duplicate_group",
    "ranking_positions",
    "cosine_similarity",
    "ranking_scores",
    "source_result_metadata",
    "reviewer_id",
    "judgment",
    "reviewer_comment",
    "relevant_gallery_total",
)
DEFAULT_BENCHMARK = RESULTS_DIR / "retrieval-quality-20261107T013800Z"


def _inside_package(path: Path, label: str) -> Path:
    resolved = path.resolve()
    try:
        resolved.relative_to(PACKAGE_DIR.resolve())
    except ValueError as error:
        raise ValueError(f"{label} must remain inside {PACKAGE_DIR}") from error
    return resolved


def _json_text(value: Any) -> str:
    return json.dumps(value, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def _read_source(benchmark_dir: Path) -> tuple[dict[str, Any], list[dict[str, Any]]]:
    benchmark_dir = _inside_package(benchmark_dir, "Benchmark directory")
    benchmark_path = benchmark_dir / "benchmark.json"
    if not benchmark_path.is_file():
        raise FileNotFoundError(f"Missing retrieval benchmark: {benchmark_path}")
    benchmark = json.loads(benchmark_path.read_text(encoding="utf-8"))
    if benchmark.get("model", {}).get("id") != MODEL_ID:
        raise ValueError("Unexpected FashionCLIP model id")
    if benchmark.get("model", {}).get("revision") != MODEL_REVISION:
        raise ValueError("Unexpected FashionCLIP model revision")
    if benchmark.get("model", {}).get("image_embeddings_recomputed") is not False:
        raise ValueError("Source benchmark does not confirm reuse of existing image embeddings")
    source_run = _inside_package(Path(benchmark["source_run"]), "Source benchmark run")
    audit_path = source_run / "dataset_audit.json"
    if not audit_path.is_file():
        raise FileNotFoundError(f"Missing source dataset audit: {audit_path}")
    audit = json.loads(audit_path.read_text(encoding="utf-8"))
    records = audit.get("records")
    if not isinstance(records, list) or not records:
        raise ValueError("Source dataset audit contains no image records")
    return benchmark, records


def _build_review_data(
    benchmark: dict[str, Any],
    audit_records: list[dict[str, Any]],
    *,
    per_category: int = 10,
    seed: int = 42,
) -> tuple[dict[str, Any], list[dict[str, str]], dict[str, Any]]:
    if per_category < 1:
        raise ValueError("per_category must be positive")
    audit_by_id = {str(record["id"]): record for record in audit_records}
    if len(audit_by_id) != len(audit_records):
        raise ValueError("Dataset audit contains duplicate image IDs")
    examples = benchmark.get("image_to_image", {}).get("examples")
    if not isinstance(examples, list) or not examples:
        raise ValueError("Benchmark has no image-to-image query examples")
    candidates_by_category: dict[str, list[dict[str, Any]]] = {
        category: [] for category in LABELS
    }
    seen_query_ids: set[str] = set()
    for example in examples:
        query_id = str(example["query_id"])
        if query_id in seen_query_ids:
            raise ValueError(f"Benchmark contains a duplicate query ID: {query_id}")
        seen_query_ids.add(query_id)
        category = str(example["query_label"])
        if category not in candidates_by_category:
            raise ValueError(f"Unknown query category in benchmark: {category}")
        if query_id not in audit_by_id:
            raise ValueError(f"Query image is absent from source audit: {query_id}")
        candidates_by_category[category].append(example)

    rng = random.Random(seed)
    selected: list[dict[str, Any]] = []
    composition: dict[str, int] = {}
    for category in LABELS:
        candidates = sorted(
            candidates_by_category[category],
            key=lambda example: str(example["query_id"]),
        )
        if len(candidates) < per_category:
            raise ValueError(
                f"Need {per_category} queries in {category}; found {len(candidates)}"
            )
        sample = sorted(
            rng.sample(candidates, per_category),
            key=lambda example: str(example["query_id"]),
        )
        selected.extend(sample)
        composition[category] = len(sample)

    query_rows: list[dict[str, Any]] = []
    review_rows: list[dict[str, str]] = []
    proxy_values: dict[str, dict[str, list[float]]] = {
        method: {
            metric: [] for metric in ("precision_at_5", "recall_at_5", "mrr")
        }
        for method in METHODS
    }
    for example in selected:
        query_id = str(example["query_id"])
        query_record = audit_by_id[query_id]
        query_category = str(example["query_label"])
        rankings = example.get("rankings")
        if not isinstance(rankings, dict) or set(rankings) != set(METHODS):
            raise ValueError(f"Query {query_id} is missing one or more ranking methods")
        merged: dict[str, dict[str, Any]] = {}
        output_rankings: dict[str, list[dict[str, Any]]] = {}
        for method in METHODS:
            method_results = rankings[method]
            if not isinstance(method_results, list) or len(method_results) < 5:
                raise ValueError(f"{query_id}/{method} does not contain Top-5 results")
            top_five = method_results[:5]
            ids = [str(result["id"]) for result in top_five]
            if len(set(ids)) != 5:
                raise ValueError(f"{query_id}/{method} Top-5 contains duplicate IDs")
            output_rankings[method] = []
            for rank, original_result in enumerate(top_five, start=1):
                result_id = str(original_result["id"])
                if result_id == query_id:
                    raise ValueError(f"Query image appears in its own results: {query_id}")
                result_record = audit_by_id.get(result_id)
                if result_record is None:
                    raise ValueError(f"Unknown result ID in benchmark: {result_id}")
                if str(original_result.get("label")) != str(result_record["label"]):
                    raise ValueError(f"Result category mismatch for {result_id}")
                item = {
                    **original_result,
                    "result_image_path": str(result_record["path"]),
                }
                output_rankings[method].append(item)
                row = merged.setdefault(result_id, {
                    "task": "image_to_image",
                    "query_id": query_id,
                    "query_text": "",
                    "query_image_path": str(query_record["path"]),
                    "query_category": query_category,
                    "query_sha256": str(query_record.get("sha256", "")),
                    "query_duplicate_group": str(query_record.get("duplicate_group", "")),
                    "result_id": result_id,
                    "result_image_path": str(result_record["path"]),
                    "result_category": str(result_record["label"]),
                    "result_sha256": str(result_record.get("sha256", "")),
                    "result_duplicate_group": str(result_record.get("duplicate_group", "")),
                    "ranking_positions": {},
                    "cosine_similarity": {},
                    "ranking_scores": {},
                    "source_result_metadata": {},
                    "reviewer_id": "",
                    "judgment": "",
                    "reviewer_comment": "",
                    "relevant_gallery_total": "",
                })
                score = float(original_result["score"])
                previous_scores = row["cosine_similarity"].values()
                if any(abs(score - prior) > 1e-6 for prior in previous_scores):
                    raise ValueError(
                        f"Cosine score differs across methods for {query_id}/{result_id}"
                    )
                row["ranking_positions"][method] = rank
                row["cosine_similarity"][method] = score
                if "ranking_score" in original_result:
                    row["ranking_scores"][method] = float(original_result["ranking_score"])
                row["source_result_metadata"][method] = {
                    key: value for key, value in original_result.items()
                }

            metrics = example.get("category_metrics", {}).get(method, {})
            for metric in proxy_values[method]:
                value = metrics.get(metric)
                if value is not None:
                    proxy_values[method][metric].append(float(value))

        query_rows.append({
            "query_id": query_id,
            "query_category": query_category,
            "query_image_path": str(query_record["path"]),
            "query_sha256": str(query_record.get("sha256", "")),
            "query_duplicate_group": str(query_record.get("duplicate_group", "")),
            "source_query_metadata": example,
            "rankings": output_rankings,
            "judged_result_count": len(merged),
        })
        for row in sorted(
            merged.values(),
            key=lambda value: (
                min(value["ranking_positions"].values()),
                value["result_id"],
            ),
        ):
            review_rows.append({
                **{
                    key: str(row[key])
                    for key in REVIEW_FIELDS
                    if key not in {
                        "ranking_positions", "cosine_similarity", "ranking_scores",
                        "source_result_metadata",
                    }
                },
                "ranking_positions": _json_text(row["ranking_positions"]),
                "cosine_similarity": _json_text(row["cosine_similarity"]),
                "ranking_scores": _json_text(row["ranking_scores"]),
                "source_result_metadata": _json_text(row["source_result_metadata"]),
            })

    manifest = {
        "status": "awaiting_human_judgments",
        "evaluation_type": "local_stratified_image_to_image_human_review",
        "benchmark_run_id": str(benchmark.get("created_utc", "unknown")),
        "benchmark_directory": str(DEFAULT_BENCHMARK.resolve()),
        "source_benchmark_run": str(benchmark.get("source_run", "")),
        "model_id": MODEL_ID,
        "model_revision": MODEL_REVISION,
        "sampling": {
            "strategy": "stratified random sample without replacement by query category",
            "seed": seed,
            "queries_per_category": per_category,
            "category_order": list(LABELS),
            "composition": composition,
            "query_count": len(query_rows),
        },
        "ranking_methods": list(METHODS),
        "retrieved_depth_per_method": 5,
        "judgment_policy": (
            "Each unique query/result pair in the union of the three Top-5 lists "
            "is judged once. Its judgment is used at each method rank recorded in "
            "ranking_positions."
        ),
        "judgment_labels": list(JUDGMENT_LABELS),
        "label_gains": {
            "Highly relevant": 3,
            "Relevant": 2,
            "Partially relevant": 1,
            "Not relevant": 0,
        },
        "binary_relevance": {
            "relevant": ["Highly relevant", "Relevant"],
            "not_relevant": ["Partially relevant", "Not relevant"],
        },
        "query_count": len(query_rows),
        "unique_query_result_pairs": len(review_rows),
        "judgments_required_per_reviewer": len(review_rows),
        "judgments_required_total": len(review_rows) * 2,
        "category_proxy_policy": (
            "Existing category metrics are preserved separately and are not used "
            "as human relevance labels."
        ),
        "recall_at_5_policy": (
            "Unavailable: this review judges only the union of three Top-5 lists, "
            "not a complete relevance set for the full gallery."
        ),
        "image_embeddings_recomputed": False,
        "model_weights_downloaded": False,
        "external_requests_made": False,
        "selected_queries": query_rows,
        "records": review_rows,
    }
    proxy_summary = {
        "status": "category_proxy_only_not_human_relevance",
        "query_count": len(query_rows),
        "composition": composition,
        "relevance_definition": (
            "Same six-way dataset category; not a human visual-relevance judgment."
        ),
        "methods": {
            method: {
                metric: (
                    sum(values) / len(values) if values else None
                )
                for metric, values in metric_values.items()
            }
            for method, metric_values in proxy_values.items()
        },
    }
    return manifest, review_rows, proxy_summary


def _image_uri(path_value: str) -> str:
    path = Path(path_value)
    if not path.is_file():
        raise FileNotFoundError(f"Review image is missing: {path}")
    return html.escape(path.resolve().as_uri(), quote=True)


def _render_reviewer_html(
    reviewer_id: str,
    rows: list[dict[str, str]],
    queries: list[dict[str, Any]],
    evaluation_id: str,
) -> str:
    rows_by_query: dict[str, list[tuple[int, dict[str, str]]]] = {}
    for index, row in enumerate(rows):
        rows_by_query.setdefault(row["query_id"], []).append((index, row))
    sections: list[str] = []
    for query in queries:
        query_id = str(query["query_id"])
        query_rows = rows_by_query[query_id]
        table_rows: list[str] = []
        for index, row in query_rows:
            positions = json.loads(row["ranking_positions"])
            scores = json.loads(row["cosine_similarity"])
            ranking_scores = json.loads(row["ranking_scores"])
            rank_text = "<br>".join(
                f"{html.escape(method)} #{rank} "
                f"(cosine {float(scores[method]):.4f}"
                + (
                    f", MMR {float(ranking_scores[method]):.4f}"
                    if method in ranking_scores else ""
                )
                + ")"
                for method, rank in positions.items()
            )
            options = ['<option value="">Choose a judgment</option>']
            options.extend(
                f'<option value="{html.escape(label, quote=True)}">'
                f"{html.escape(label)}</option>"
                for label in JUDGMENT_LABELS
            )
            table_rows.append(
                "<tr>"
                f'<td><img class="result-image" src="{_image_uri(row["result_image_path"])}" '
                f'alt="Retrieved result {html.escape(row["result_id"], quote=True)}" loading="lazy">'
                f'<div class="result-id">{html.escape(row["result_id"])}</div></td>'
                f"<td>{html.escape(row['result_category'])}</td>"
                f"<td>{rank_text}</td>"
                f'<td><select class="judgment" data-row="{index}" required>'
                f'{"".join(options)}</select></td>'
                f'<td><textarea class="comment" data-row="{index}" rows="2" '
                'placeholder="Optional comment"></textarea></td>'
                "</tr>"
            )
        label = f"{query['query_category']} — {query_id}"
        sections.append(
            f'<details class="query-card"><summary>{html.escape(label)}</summary>'
            '<div class="query-body">'
            f'<div class="reference"><div><strong>Original query</strong>'
            f'<img class="query-image" src="{_image_uri(query["query_image_path"])}" '
            'alt="Query image" loading="lazy"></div>'
            f'<div>Category metadata: <strong>{html.escape(query["query_category"])}</strong>'
            '<p>Judge visual garment similarity and relevance. Category is context only.</p>'
            '</div></div>'
            '<div class="table-wrap"><table><thead><tr>'
            '<th>Retrieved image</th><th>Category</th><th>Ranking and scores</th>'
            '<th>Relevance</th><th>Optional comment</th></tr></thead><tbody>'
            f'{"".join(table_rows)}</tbody></table></div></div></details>'
        )
    serialized_rows = json.dumps(rows, ensure_ascii=False).replace("<", "\\u003c")
    serialized_fields = json.dumps(REVIEW_FIELDS)
    page = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>FashionCLIP local review — {html.escape(reviewer_id)}</title>
<style>
body{{font:16px/1.5 Arial,sans-serif;margin:0;background:#f2f4f7;color:#17212b}}
header{{position:sticky;top:0;background:#17324d;color:white;padding:12px 18px;z-index:5;display:flex;gap:12px;align-items:center;flex-wrap:wrap}}
header button{{font-size:15px;padding:8px 12px}}#progress{{margin-left:auto}}
main{{padding:14px}}.notice{{max-width:1450px;margin:10px auto;background:#fff3cd;padding:12px;border:1px solid #e1ca82}}
.query-card{{max-width:1500px;margin:12px auto;background:white;border:1px solid #cbd4dd;border-radius:6px}}
summary{{cursor:pointer;padding:14px;background:#e8eef3;font-weight:bold}}.query-body{{padding:14px}}
.reference{{display:flex;gap:18px;align-items:center;margin-bottom:16px}}.query-image{{display:block;width:230px;height:230px;object-fit:contain;background:#f6f7f8}}
.table-wrap{{overflow-x:auto}}table{{border-collapse:collapse;width:100%;min-width:1050px}}
th,td{{border:1px solid #ccd3da;padding:9px;vertical-align:middle;text-align:left}}th{{background:#e8eef3}}
.result-image{{display:block;width:180px;height:180px;object-fit:contain;background:#f6f7f8}}.result-id{{max-width:220px;overflow-wrap:anywhere;font-size:12px}}
select{{min-width:190px;padding:8px}}textarea{{width:220px;min-height:56px}}button{{cursor:pointer}}
@media(max-width:700px){{.reference{{align-items:flex-start;flex-direction:column}}.query-image{{width:180px;height:180px}}}}
</style></head><body>
<header><strong>Reviewer: {html.escape(reviewer_id)}</strong>
<button id="open-all" type="button">Open all queries</button>
<button id="close-all" type="button">Close all queries</button>
<button id="download" type="button">Download completed CSV</button>
<span id="progress"></span></header>
<main><div class="notice"><strong>Independent review.</strong>
Use only this reviewer folder; do not view or exchange the other reviewer's judgments.
Review each unique result once, using its displayed rank in each method.
Cosine scores are ranking scores, not probabilities. Choose one permitted label per result.
The CSV download is required to submit your review.</div>
{"".join(sections)}</main>
<script>
const rows={serialized_rows};
const fields={serialized_fields};
const reviewer="{reviewer_id}";
const evaluation="{html.escape(evaluation_id, quote=True)}";
function updateProgress(){{
 const done=[...document.querySelectorAll("select.judgment")].filter(x=>x.value).length;
 document.getElementById("progress").textContent=`${{done}} / ${{rows.length}} judged`;
}}
document.querySelectorAll("select.judgment").forEach(select=>select.addEventListener("change",updateProgress));
document.getElementById("open-all").addEventListener("click",()=>document.querySelectorAll("details.query-card").forEach(x=>x.open=true));
document.getElementById("close-all").addEventListener("click",()=>document.querySelectorAll("details.query-card").forEach(x=>x.open=false));
document.getElementById("download").addEventListener("click",()=>{{
 const missing=[...document.querySelectorAll("select.judgment")].filter(x=>!x.value).length;
 if(missing && !window.confirm(`${{missing}} judgments are blank. Download anyway?`)) return;
 document.querySelectorAll("select.judgment").forEach(select=>{{
  const i=Number(select.dataset.row);rows[i].judgment=select.value;rows[i].reviewer_id=reviewer;
  rows[i].reviewer_comment=document.querySelector(`textarea.comment[data-row="${{i}}"]`).value;
 }});
 const quote=value=>'"'+String(value??"").replaceAll('"','""')+'"';
 const body=[fields.map(quote).join(","),...rows.map(row=>fields.map(k=>quote(row[k]??"")).join(","))].join("\\r\\n");
 const link=document.createElement("a");link.href=URL.createObjectURL(new Blob([body],{{type:"text/csv;charset=utf-8"}}));
 link.download=reviewer+".csv";link.click();setTimeout(()=>URL.revokeObjectURL(link.href),1000);
}});
updateProgress();
</script></body></html>"""
    return page


def _write_json(path: Path, value: Any) -> None:
    with path.open("x", encoding="utf-8") as stream:
        json.dump(value, stream, indent=2, ensure_ascii=False)
        stream.write("\n")


def _default_output_dir() -> Path:
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ")
    return RESULTS_DIR / f"human-evaluation-stratified-{stamp}"


def prepare(
    output_dir: Path,
    benchmark_dir: Path = DEFAULT_BENCHMARK,
    *,
    per_category: int = 10,
    seed: int = 42,
) -> dict[str, Any]:
    output_dir = _inside_package(output_dir, "Evaluation output directory")
    if output_dir.exists():
        raise FileExistsError(f"Refusing to overwrite evaluation directory: {output_dir}")
    benchmark_dir = _inside_package(benchmark_dir, "Benchmark directory")
    benchmark, audit_records = _read_source(benchmark_dir)
    source_run = _inside_package(Path(benchmark["source_run"]), "Source benchmark run")
    manifest, rows, category_proxy = _build_review_data(
        benchmark,
        audit_records,
        per_category=per_category,
        seed=seed,
    )
    manifest["benchmark_directory"] = str(benchmark_dir)
    manifest["benchmark_run_id"] = benchmark_dir.name
    canonical_immutable_rows = [
        {
            key: row[key]
            for key in REVIEW_FIELDS
            if key not in {"reviewer_id", "judgment", "reviewer_comment", "relevant_gallery_total"}
        }
        for row in rows
    ]
    manifest["review_payload_sha256"] = hashlib.sha256(
        _json_text(canonical_immutable_rows).encode("utf-8")
    ).hexdigest()

    output_dir.mkdir(parents=True, exist_ok=False)
    _write_json(output_dir / "review_manifest.json", manifest)
    _write_json(output_dir / "category_proxy_metrics.json", category_proxy)
    with (output_dir / "sample_composition.csv").open(
        "x", newline="", encoding="utf-8"
    ) as stream:
        writer = csv.DictWriter(stream, fieldnames=("category", "query_count"))
        writer.writeheader()
        writer.writerows(
            {"category": category, "query_count": count}
            for category, count in manifest["sampling"]["composition"].items()
        )
    for reviewer_id in ("reviewer_1", "reviewer_2"):
        reviewer_dir = output_dir / reviewer_id
        reviewer_dir.mkdir()
        reviewer_rows = [{**row, "reviewer_id": reviewer_id} for row in rows]
        fieldnames: list[str] = list(REVIEW_FIELDS)
        with (reviewer_dir / f"{reviewer_id}.csv").open(
            "x", newline="", encoding="utf-8"
        ) as stream:
            writer = csv.DictWriter(stream, fieldnames=fieldnames)
            writer.writeheader()
            writer.writerows(reviewer_rows)
        (reviewer_dir / "review.html").write_text(
            _render_reviewer_html(
                reviewer_id,
                reviewer_rows,
                manifest["selected_queries"],
                output_dir.name,
            ),
            encoding="utf-8",
        )
        (reviewer_dir / "README.txt").write_text(
            f"""Reviewer {reviewer_id[-1]} — FashionCLIP image retrieval review

Open review.html locally in a browser. Review all {len(rows)} unique query/result
pairs, select one allowed judgment for each, optionally add comments, then use
Download completed CSV and return {reviewer_id}.csv to the evaluation owner.

Do not open, request, or exchange the other reviewer's folder or judgments.
The page contains no other reviewer's data. The CSV must retain its header and
all rows. Category is context only; assess visual relevance to the query image.
Cosine similarity is not a probability.

Labels: Highly relevant; Relevant; Partially relevant; Not relevant.
""",
            encoding="utf-8",
        )
    metadata = {
        "status": "awaiting_human_judgments",
        "evaluation_id": output_dir.name,
        "created_utc": datetime.now(timezone.utc).isoformat(),
        "benchmark_run_id": benchmark_dir.name,
        "source_benchmark_run": str(source_run),
        "model_id": MODEL_ID,
        "model_revision": MODEL_REVISION,
        "sampling_seed": seed,
        "sampling_method": "random sample without replacement, separately within each category",
        "sample_composition": manifest["sampling"]["composition"],
        "query_count": manifest["query_count"],
        "retrieval_methods": list(METHODS),
        "top_k_per_method": 5,
        "judgments_per_reviewer": len(rows),
        "judgments_total": 2 * len(rows),
        "unique_results_per_query_averaged": len(rows) / manifest["query_count"],
        "review_payload_sha256": manifest["review_payload_sha256"],
        "model_weights_downloaded": False,
        "image_embeddings_recomputed": False,
        "external_requests_made": False,
        "scoring_status": "awaiting_both_independent_reviews",
        "recall_at_5": "unavailable_without_complete_full_gallery_relevance_set",
    }
    _write_json(output_dir / "evaluation_metadata.json", metadata)
    readme = f"""# Stratified FashionCLIP human evaluation

**Status: awaiting_human_judgments**

- Benchmark: `{benchmark_dir.name}`
- Model revision: `{MODEL_REVISION}`
- Fixed random seed: `{seed}`
- Queries: {manifest['query_count']} (10 per category)
- Methods: cosine, deduplicated cosine, diversity MMR (lambda 0.75)
- Retrieved depth: Top-5 per method
- Unique query/result judgments: {len(rows)} per reviewer ({2 * len(rows)} total
  across both reviewers)
- Labels: {", ".join(JUDGMENT_LABELS)}
- Existing embeddings reused; no embeddings regenerated and no weights downloaded.
- No external requests made.

## Reviewer handoff

Provide only `reviewer_1/` to Reviewer 1 and only `reviewer_2/` to Reviewer 2.
Each folder contains the same query/result images, ranking positions, scores,
and blank independent review CSV. Each page exports only its own reviewer's
CSV. Reviewers should not exchange results before submission.

The HTML references original local dataset images by path; keep the source
dataset available on this computer. If reviewers share a Windows login or can
read the parent directory, filesystem permissions do not provide isolation:
use separate OS accounts/devices or hand each reviewer only their folder.

Each unique query/result pair appearing in one or more method Top-5 lists is
judged once; its label is applied at all listed positions. The CSV preserves
original IDs, categories, hashes, duplicate groups, cosine scores, MMR scores,
and complete source ranking metadata. Category proxies are reported separately
in `category_proxy_metrics.json`; they are not human relevance labels.

Leave `relevant_gallery_total` blank. Since this evaluation judges only the
union of three Top-5 lists, not the complete gallery, Recall@5 will be reported
as unavailable.

## Complete the review

1. Open that reviewer's `review.html` locally.
2. Select one permitted label for every result and optionally add comments.
3. Click **Download completed CSV**. Blank judgments trigger a confirmation.
4. Return the downloaded CSV to that reviewer's folder, replacing the blank
   template only after the reviewer has saved a separate copy.
5. Once both reviewers submit, validate and calculate metrics:

```powershell
ml\\experiments\\fashionclip_benchmark\\.venv\\Scripts\\python.exe `
  ml\\experiments\\fashionclip_benchmark\\score_stratified_human_evaluation.py `
  --evaluation-dir ml\\experiments\\fashionclip_benchmark\\results\\{output_dir.name}
```

The scorer refuses to emit metrics unless both submissions have every expected
judgment and pass ID, association, reviewer, label, and duplicate-row checks.
It reports P@5, graded NDCG@5, binary MRR@5, inter-reviewer agreement, and
stratified query-level bootstrap confidence intervals separately from category
proxies. No scoring has been run.
"""
    (output_dir / "README.md").write_text(readme, encoding="utf-8")
    return metadata


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Prepare two independent, stratified local FashionCLIP review packages"
    )
    parser.add_argument("--benchmark-dir", type=Path, default=DEFAULT_BENCHMARK)
    parser.add_argument("--output-dir", type=Path, default=_default_output_dir())
    parser.add_argument("--per-category", type=int, default=10)
    parser.add_argument("--seed", type=int, default=42)
    args = parser.parse_args()
    result = prepare(
        args.output_dir,
        args.benchmark_dir,
        per_category=args.per_category,
        seed=args.seed,
    )
    print(json.dumps(result, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
