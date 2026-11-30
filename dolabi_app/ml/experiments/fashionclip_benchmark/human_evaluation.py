from __future__ import annotations

import argparse
import csv
import html
import json
import math
from collections import defaultdict
from pathlib import Path
from typing import Any


JUDGMENT_GAINS = {
    "Highly relevant": 3,
    "Relevant": 2,
    "Partially relevant": 1,
    "Irrelevant": 0,
}
RANKING_METHODS = ("cosine", "deduplicated_cosine", "diversity_mmr")
REVIEW_FIELDS: tuple[str, ...] = (
    "query_kind",
    "query_id",
    "query_prompt",
    "query_image_path",
    "query_category",
    "result_id",
    "result_image_path",
    "result_category",
    "cosine_similarity",
    "ranking_positions",
    "sha256",
    "duplicate_group",
    "query_sha256",
    "query_duplicate_group",
    "judgment",
    "relevant_total",
)
PACKAGE_DIR = Path(__file__).resolve().parent


def _isolated_path(path: Path, label: str) -> Path:
    resolved = path.resolve()
    try:
        resolved.relative_to(PACKAGE_DIR)
    except ValueError as error:
        raise ValueError(f"{label} must remain inside {PACKAGE_DIR}") from error
    return resolved


def build_review_rows(
    image_examples: list[dict[str, Any]],
    text_results: list[dict[str, Any]],
    records_by_id: dict[str, dict[str, Any]],
    text_categories: dict[str, str],
) -> list[dict[str, str]]:
    rows_by_query_result: dict[tuple[str, str, str], dict[str, Any]] = {}

    def add(
        query_kind: str,
        query_id: str,
        prompt: str,
        query_path: str,
        query_category: str,
        rankings: dict[str, list[dict[str, Any]]],
    ) -> None:
        for method, results in rankings.items():
            for rank, result in enumerate(results[:5], start=1):
                key = (query_kind, query_id, result["id"])
                record = records_by_id[result["id"]]
                row = rows_by_query_result.setdefault(key, {
                    "query_kind": query_kind,
                    "query_id": query_id,
                    "query_prompt": prompt,
                    "query_image_path": query_path,
                    "query_category": query_category,
                    "result_id": result["id"],
                    "result_image_path": record["path"],
                    "result_category": result["label"],
                    "cosine_similarity": f"{result['score']:.8f}",
                    "ranking_positions": {},
                    "sha256": record.get("sha256", ""),
                    "duplicate_group": record.get("duplicate_group", ""),
                    "query_sha256": "",
                    "query_duplicate_group": "",
                    "judgment": "",
                    "relevant_total": "",
                })
                query_record = records_by_id.get(query_id)
                if query_record is not None:
                    row["query_sha256"] = query_record.get("sha256", "")
                    row["query_duplicate_group"] = query_record.get("duplicate_group", "")
                row["ranking_positions"][method] = rank

    for example in image_examples:
        query = records_by_id[example["query_id"]]
        add(
            "image",
            example["query_id"],
            example["query_id"],
            query["path"],
            query["label"],
            example["rankings"],
        )
    for result in text_results:
        add(
            "text",
            result["query"],
            result["query"],
            "",
            text_categories.get(result["query"], ""),
            result["rankings"],
        )

    rows: list[dict[str, str]] = []
    for row in rows_by_query_result.values():
        rows.append({
            **{key: str(row[key]) for key in REVIEW_FIELDS if key != "ranking_positions"},
            "ranking_positions": json.dumps(row["ranking_positions"], sort_keys=True),
        })
    return sorted(rows, key=lambda row: (
        row["query_kind"], row["query_id"], row["result_id"]
    ))


def _dcg(gains: list[int]) -> float:
    return sum(
        gain / math.log2(rank + 1)
        for rank, gain in enumerate(gains, start=1)
    )


def render_review_html(rows: list[dict[str, Any]], destination: Path) -> None:
    grouped: dict[tuple[str, str], list[dict[str, Any]]] = defaultdict(list)
    for index, row in enumerate(rows):
        grouped[(str(row["query_kind"]), str(row["query_id"]))].append({
            **row,
            "_row_index": index,
        })

    def image_uri(value: str) -> str:
        if not value:
            return ""
        path = Path(value)
        if not path.is_file():
            return ""
        return html.escape(path.resolve().as_uri(), quote=True)

    cards: list[str] = []
    for (query_kind, query_id), query_rows in grouped.items():
        first = query_rows[0]
        if query_kind == "image":
            query_src = image_uri(str(first.get("query_image_path", "")))
            query_view = (
                f'<img class="query-image" src="{query_src}" alt="Query image" loading="lazy">'
                if query_src else '<p class="missing">Query image unavailable</p>'
            )
            query_heading = f"Image query: {html.escape(query_id)}"
        else:
            query_view = f'<p class="prompt">{html.escape(str(first.get("query_prompt", "")))}</p>'
            query_heading = "Text query"
        total_value = next(
            (
                str(row.get("relevant_total", "")).strip()
                for row in query_rows
                if str(row.get("relevant_total", "")).strip()
            ),
            "",
        )
        table_rows: list[str] = []
        for row in query_rows:
            result_src = image_uri(str(row.get("result_image_path", "")))
            result_image = (
                f'<img src="{result_src}" alt="Retrieved image" loading="lazy">'
                if result_src else '<span class="missing">Image unavailable</span>'
            )
            positions = json.loads(row.get("ranking_positions") or "{}")
            position_labels = ", ".join(
                f"{html.escape(method)} #{rank}" for method, rank in positions.items()
            )
            row_index = row["_row_index"]
            selected_judgment = str(row.get("judgment", "")).strip()
            blank_selected = " selected" if not selected_judgment else ""
            options = [
                f'<option value=""{blank_selected}>Choose a judgment</option>'
            ]
            options.extend(
                f'<option value="{html.escape(label, quote=True)}"'
                f'{" selected" if selected_judgment == label else ""}>'
                f'{html.escape(label)}</option>'
                for label in JUDGMENT_GAINS
            )
            table_rows.append(
                "<tr>"
                f"<td>{result_image}</td>"
                f"<td>{html.escape(str(row.get('result_category', '')))}</td>"
                f"<td>{html.escape(str(row.get('cosine_similarity', '')))}</td>"
                f"<td>{position_labels}</td>"
                f'<td><select data-row-index="{row_index}">{"".join(options)}</select></td>'
                "</tr>"
            )
        total_input = (
            f'<label>Known total relevant gallery images (optional): '
            f'<input class="relevant-total" type="number" min="1" '
            f'value="{html.escape(total_value, quote=True)}" '
            f'data-query-key="{html.escape(query_kind + "|" + query_id, quote=True)}"></label>'
        )
        cards.append(
            f'<details class="query-card"><summary>{query_heading}: '
            f'{html.escape(str(first.get("query_prompt", query_id)))}</summary>'
            f'<div class="query-content">{query_view}{total_input}'
            '<table><thead><tr><th>Retrieved image</th><th>Category</th>'
            '<th>Cosine similarity</th><th>Ranking positions</th><th>Human judgment</th>'
            '</tr></thead><tbody>'
            f'{"".join(table_rows)}</tbody></table></div></details>'
        )
    serialized_rows = json.dumps(rows, ensure_ascii=False).replace("<", "\\u003c")
    serialized_headers = json.dumps(REVIEW_FIELDS)
    page = f"""<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>FashionCLIP human relevance review</title>
<style>
body{{font:16px/1.45 Arial,sans-serif;margin:0;background:#f3f5f7;color:#17212b}}
header{{position:sticky;top:0;background:#263238;color:#fff;padding:14px 20px;z-index:2}}
button{{padding:10px 16px;font-size:16px;cursor:pointer}} main{{padding:18px}}
.query-card{{background:#fff;margin:12px auto;max-width:1400px;border:1px solid #ccd3d9;border-radius:6px}}
summary{{padding:14px;font-weight:700;cursor:pointer}} .query-content{{padding:12px 18px 22px}}
.query-image{{display:block;max-width:220px;max-height:220px;object-fit:contain;margin:8px 0}}
.prompt{{font-size:20px;font-weight:600}} table{{border-collapse:collapse;width:100%;margin-top:12px}}
th,td{{border:1px solid #ccd3d9;padding:8px;text-align:left}} th{{background:#e8edf1}}
td img{{width:130px;height:130px;object-fit:contain;background:#f7f7f7}} select{{min-width:190px;padding:7px}}
.relevant-total{{width:100px;padding:5px}} .missing{{color:#9e3030}}
</style></head>
<body><header><strong>FashionCLIP retrieval review</strong> — relevance only; this is not outfit-compatibility labeling.
<button id="download" type="button">Download completed CSV</button></header>
<main><p>Rate each unique result once per query. Ranking positions show which methods returned it. Similarity is a raw cosine score, not a probability.
Recall@5 is calculated only when an independently known relevant total is entered.</p>
{"".join(cards)}</main>
<script id="review-rows" type="application/json">{serialized_rows}</script>
<script>
const rows=JSON.parse(document.getElementById("review-rows").textContent);
const headers={serialized_headers};
document.getElementById("download").addEventListener("click",()=>{{
  const totals=new Map();
  document.querySelectorAll(".relevant-total").forEach(input=>{{
    const value=input.value.trim();
    if(value) totals.set(input.dataset.queryKey,value);
  }});
  document.querySelectorAll("select[data-row-index]").forEach(select=>{{
    const i=Number(select.dataset.rowIndex);
    rows[i].judgment=select.value;
    const key=rows[i].query_kind+"|"+rows[i].query_id;
    rows[i].relevant_total=totals.get(key)||"";
  }});
  const quote=value=>'"'+String(value??"").replaceAll('"','""')+'"';
  const content=[headers.map(quote).join(","),...rows.map(row=>headers.map(key=>quote(
    key==="ranking_positions" ? row[key] : row[key]||""
  )).join(","))].join("\\r\\n");
  const link=document.createElement("a");
  link.href=URL.createObjectURL(new Blob([content],{{type:"text/csv;charset=utf-8"}}));
  link.download="fashionclip_human_reviews.csv";
  link.click();
  setTimeout(()=>URL.revokeObjectURL(link.href),1000);
}});
</script></body></html>
"""
    destination = _isolated_path(destination, "HTML review output")
    destination.parent.mkdir(parents=True, exist_ok=True)
    with destination.open("x", encoding="utf-8") as stream:
        stream.write(page)


def evaluate_review_rows(rows: list[dict[str, Any]]) -> dict[str, Any]:
    grouped: dict[tuple[str, str], list[dict[str, Any]]] = defaultdict(list)
    judgment_counts = {label: 0 for label in JUDGMENT_GAINS}
    for row in rows:
        kind = str(row.get("query_kind", ""))
        query_id = str(row.get("query_id", ""))
        if not kind or not query_id:
            raise ValueError("review rows require query_kind and query_id")
        grouped[(kind, query_id)].append(row)
        judgment = str(row.get("judgment", "")).strip()
        if judgment:
            if judgment not in JUDGMENT_GAINS:
                raise ValueError(f"Unknown human judgment: {judgment}")
            judgment_counts[judgment] += 1

    by_kind: dict[str, dict[str, Any]] = {}
    for kind in ("image", "text"):
        method_results: dict[str, list[dict[str, float]]] = {
            method: [] for method in RANKING_METHODS
        }
        duplicate_counts = {method: [0, 0] for method in RANKING_METHODS}
        mismatch_counts = {method: [0, 0] for method in RANKING_METHODS}
        complete_counts = {method: 0 for method in RANKING_METHODS}
        total_queries = sum(query_kind == kind for query_kind, _ in grouped)
        recall_values: dict[str, list[float]] = {
            method: [] for method in RANKING_METHODS
        }

        for (query_kind, _), query_rows in grouped.items():
            if query_kind != kind:
                continue
            if any(not str(row.get("judgment", "")).strip() for row in query_rows):
                continue
            for method in RANKING_METHODS:
                ranked: list[dict[str, Any]] = []
                for row in query_rows:
                    positions = json.loads(row.get("ranking_positions") or "{}")
                    if method in positions:
                        ranked.append({**row, "rank": int(positions[method])})
                ranked.sort(key=lambda result: result["rank"])
                if not ranked:
                    continue
                ranks = [result["rank"] for result in ranked]
                if ranks != list(range(1, len(ranks) + 1)):
                    continue
                complete_counts[method] += 1
                gains = [
                    JUDGMENT_GAINS[str(result["judgment"]).strip()]
                    for result in ranked[:5]
                ]
                pool_gains = [
                    JUDGMENT_GAINS[str(row["judgment"]).strip()]
                    for row in query_rows
                    if str(row.get("judgment", "")).strip()
                ]
                relevant = [gain >= JUDGMENT_GAINS["Relevant"] for gain in gains]
                precision = sum(relevant) / 5
                ideal = sorted(pool_gains, reverse=True)[:5]
                ideal_dcg = _dcg(ideal)
                ndcg = _dcg(gains) / ideal_dcg if ideal_dcg else 0.0
                first_relevant = next(
                    (rank for rank, is_relevant in enumerate(relevant, start=1) if is_relevant),
                    None,
                )
                reciprocal_rank = 1 / first_relevant if first_relevant else 0.0
                method_results[method].append({
                    "precision_at_5": precision,
                    "ndcg_at_5": ndcg,
                    "mrr": reciprocal_rank,
                })

                query_sha = str(query_rows[0].get("query_sha256", ""))
                query_group = str(query_rows[0].get("query_duplicate_group", ""))
                seen_hashes: set[str] = set()
                seen_groups: set[str] = set()
                duplicate_items = 0
                for result in ranked[:5]:
                    sha = str(result.get("sha256", ""))
                    group = str(result.get("duplicate_group", ""))
                    duplicate = (
                        bool(sha and (sha == query_sha or sha in seen_hashes))
                        or bool(group and (group == query_group or group in seen_groups))
                    )
                    duplicate_items += int(duplicate)
                    if sha:
                        seen_hashes.add(sha)
                    if group:
                        seen_groups.add(group)
                duplicate_counts[method][0] += duplicate_items
                duplicate_counts[method][1] += min(5, len(ranked))

                query_category = str(query_rows[0].get("query_category", ""))
                if query_category:
                    mismatch_counts[method][0] += sum(
                        result.get("result_category") != query_category
                        for result in ranked[:5]
                    )
                    mismatch_counts[method][1] += min(5, len(ranked))

                totals = {
                    str(row.get("relevant_total", "")).strip()
                    for row in query_rows
                    if str(row.get("relevant_total", "")).strip()
                }
                if len(totals) > 1:
                    raise ValueError("relevant_total must be consistent within each query")
                if totals:
                    relevant_total = int(next(iter(totals)))
                    if relevant_total < 1:
                        raise ValueError("relevant_total must be positive")
                    if relevant_total < sum(relevant):
                        raise ValueError(
                            "relevant_total cannot be smaller than relevant results shown in Top-5"
                        )
                    recall_values[method].append(sum(relevant) / relevant_total)

        method_metrics: dict[str, Any] = {}
        for method in RANKING_METHODS:
            values = method_results[method]
            avg = lambda metric: (
                sum(row[metric] for row in values) / len(values) if values else None
            )
            duplicate_total, returned_total = duplicate_counts[method]
            mismatch_total, categorized_total = mismatch_counts[method]
            method_metrics[method] = {
                "complete_queries": complete_counts[method],
                "query_coverage": (
                    complete_counts[method] / total_queries if total_queries else 0.0
                ),
                "precision_at_5": avg("precision_at_5"),
                "ndcg_at_5": avg("ndcg_at_5"),
                "mrr": avg("mrr"),
                "recall_at_5": (
                    sum(recall_values[method]) / len(recall_values[method])
                    if recall_values[method] else None
                ),
                "recall_queries_with_valid_ground_truth": len(recall_values[method]),
                "duplicate_retrieval_rate": (
                    duplicate_total / returned_total if returned_total else None
                ),
                "category_mismatch_rate": (
                    mismatch_total / categorized_total if categorized_total else None
                ),
            }
        by_kind[kind] = {
            "queries_in_template": total_queries,
            "judged_items": sum(
                bool(str(row.get("judgment", "")).strip())
                for query_key, query_rows in grouped.items()
                if query_key[0] == kind
                for row in query_rows
            ),
            "methods": method_metrics,
        }
    any_judgments = any(judgment_counts.values())
    all_queries_complete = all(
        by_kind[kind]["methods"][method]["complete_queries"]
        == by_kind[kind]["queries_in_template"]
        for kind in ("image", "text")
        for method in RANKING_METHODS
    )
    status = (
        "awaiting_human_judgments" if not any_judgments
        else "scored" if all_queries_complete
        else "partially_scored" if any(
            values["complete_queries"]
            for kind_result in by_kind.values()
            for values in kind_result["methods"].values()
        )
        else "partially_judged"
    )
    return {
        "status": status,
        "judgment_scale": JUDGMENT_GAINS,
        "binary_relevance_threshold": "Relevant or Highly relevant",
        "judgment_counts": judgment_counts,
        "image_to_image": by_kind["image"],
        "text_to_image": by_kind["text"],
        "recall_definition": (
            "Recall@5 is reported only when a reviewer supplies relevant_total, "
            "the total known number of relevant gallery items for that query."
        ),
    }


def evaluate_csv(input_path: Path, output_path: Path) -> dict[str, Any]:
    input_path = _isolated_path(input_path, "Review CSV input")
    output_path = _isolated_path(output_path, "Metrics output")
    with input_path.open(newline="", encoding="utf-8-sig") as stream:
        rows = list(csv.DictReader(stream))
    result = evaluate_review_rows(rows)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    with output_path.open("x", encoding="utf-8") as stream:
        json.dump(result, stream, indent=2, ensure_ascii=False)
        stream.write("\n")
    return result


def main() -> None:
    parser = argparse.ArgumentParser(description="Score completed FashionCLIP human-review CSV")
    parser.add_argument("--input", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--html-output", type=Path)
    args = parser.parse_args()
    result = evaluate_csv(args.input, args.output)
    if args.html_output:
        with args.input.open(newline="", encoding="utf-8-sig") as stream:
            review_rows = list(csv.DictReader(stream))
        render_review_html(review_rows, args.html_output)
    print(json.dumps({
        "status": result["status"],
        "output": str(args.output),
        "image_to_image_queries": result["image_to_image"]["queries_in_template"],
        "text_to_image_queries": result["text_to_image"]["queries_in_template"],
        "html_review": str(args.html_output) if args.html_output else None,
    }, indent=2))


if __name__ == "__main__":
    main()
