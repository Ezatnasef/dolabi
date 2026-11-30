from __future__ import annotations

import html
import random
from pathlib import Path
from typing import Any

from PIL import Image, ImageDraw, ImageFont, ImageOps

from config import LABELS


def _font(size: int = 18) -> ImageFont.ImageFont:
    try:
        return ImageFont.truetype("arial.ttf", size)
    except OSError:
        return ImageFont.load_default()


def write_retrieval_contact_sheet(
    examples: list[dict[str, Any]],
    records_by_id: dict[str, dict[str, Any]],
    destination: Path,
    *,
    limit: int = 18,
) -> None:
    chosen = examples[:limit]
    cell_width, image_height, title_height = 190, 160, 42
    columns = 6
    rows = len(chosen)
    canvas = Image.new("RGB", (columns * cell_width, rows * (image_height + title_height)), "white")
    draw = ImageDraw.Draw(canvas)
    font = _font(13)
    for row_index, example in enumerate(chosen):
        y = row_index * (image_height + title_height)
        candidates = [("QUERY", example["query_id"], example["query_label"], None)]
        candidates.extend(
            (f"TOP {rank}", result["id"], result["label"], result["score"])
            for rank, result in enumerate(example["top5"], start=1)
        )
        for column, (role, record_id, label, score) in enumerate(candidates):
            record = records_by_id[record_id]
            box_x = column * cell_width
            try:
                with Image.open(record["path"]) as source:
                    image = ImageOps.fit(source.convert("RGB"), (cell_width - 8, image_height - 8))
                canvas.paste(image, (box_x + 4, y + title_height))
            except (OSError, ValueError):
                draw.rectangle((box_x + 4, y + title_height, box_x + cell_width - 4, y + title_height + image_height - 8), fill="#eeeeee")
                draw.text((box_x + 12, y + title_height + 12), "image unavailable", fill="#aa0000", font=font)
            score_text = "" if score is None else f" {score:.3f}"
            draw.text((box_x + 4, y + 3), f"{role}: {label}{score_text}", fill="#111111", font=font)
    destination.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(destination)


def write_text_contact_sheet(
    text_results: list[dict[str, Any]],
    records_by_id: dict[str, dict[str, Any]],
    destination: Path,
) -> None:
    cell_width, image_height, title_height = 200, 190, 52
    columns = 5
    rows = len(text_results)
    canvas = Image.new("RGB", (columns * cell_width, rows * (image_height + title_height)), "white")
    draw = ImageDraw.Draw(canvas)
    font = _font(13)
    for row_index, result in enumerate(text_results):
        y = row_index * (image_height + title_height)
        draw.text((4, y + 4), result["query"], fill="#111111", font=font)
        for column, item in enumerate(result["top_results"]):
            record = records_by_id[item["id"]]
            x = column * cell_width
            try:
                with Image.open(record["path"]) as source:
                    image = ImageOps.fit(source.convert("RGB"), (cell_width - 8, image_height - 8))
                canvas.paste(image, (x + 4, y + title_height))
            except (OSError, ValueError):
                draw.rectangle((x + 4, y + title_height, x + cell_width - 4, y + title_height + image_height - 8), fill="#eeeeee")
                draw.text((x + 12, y + title_height + 12), "image unavailable", fill="#aa0000", font=font)
            draw.text(
                (x + 4, y + title_height + image_height - 3),
                f"{item['label']} {item['score']:.3f}",
                fill="#111111",
                font=font,
            )
    destination.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(destination)


def write_image_ranking_sheet(
    examples: list[dict[str, Any]],
    records_by_id: dict[str, dict[str, Any]],
    destination: Path,
    *,
    method: str,
    limit: int = 18,
) -> None:
    chosen = examples[:limit]
    cell_width, image_height, title_height, caption_height = 300, 240, 62, 54
    columns = 6
    row_height = title_height + image_height + caption_height
    canvas = Image.new("RGB", (columns * cell_width, max(1, len(chosen)) * row_height), "#f4f6f8")
    draw = ImageDraw.Draw(canvas)
    title_font, caption_font = _font(20), _font(16)
    for row_index, example in enumerate(chosen):
        y = row_index * row_height
        draw.rectangle((0, y, columns * cell_width, y + title_height - 1), fill="#263238")
        query_name = example["query_id"]
        draw.text((12, y + 8), f"Query image | {query_name} | Ranking: {method}", fill="white", font=title_font)
        candidates = [("QUERY", example["query_id"], example["query_label"], None)]
        candidates.extend(
            (f"TOP {rank}", result["id"], result["label"], result["score"])
            for rank, result in enumerate(example["rankings"][method][:5], start=1)
        )
        for column, (role, record_id, label, score) in enumerate(candidates):
            record = records_by_id[record_id]
            x = column * cell_width
            try:
                with Image.open(record["path"]) as source:
                    image = ImageOps.fit(source.convert("RGB"), (cell_width - 12, image_height - 12))
                canvas.paste(image, (x + 6, y + title_height))
            except (OSError, ValueError):
                draw.rectangle((x + 6, y + title_height, x + cell_width - 6, y + title_height + image_height - 12), fill="#eeeeee")
                draw.text((x + 16, y + title_height + 16), "image unavailable", fill="#aa0000", font=caption_font)
            fill = "#e3f2fd" if role == "QUERY" else "white"
            draw.rectangle(
                (x + 4, y + title_height + image_height, x + cell_width - 4, y + row_height),
                fill=fill,
            )
            score_text = "—" if score is None else f"{score:.4f}"
            draw.text(
                (x + 10, y + title_height + image_height + 8),
                f"{role} | {label}\nCosine similarity: {score_text}",
                fill="#111111",
                font=caption_font,
                spacing=4,
            )
    destination.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(destination, dpi=(300, 300), optimize=True)


def write_text_ranking_sheet(
    text_results: list[dict[str, Any]],
    records_by_id: dict[str, dict[str, Any]],
    destination: Path,
    *,
    method: str,
) -> None:
    cell_width, image_height, title_height, caption_height = 340, 270, 78, 60
    columns = 5
    row_height = title_height + image_height + caption_height
    canvas = Image.new(
        "RGB",
        (columns * cell_width, max(1, len(text_results)) * row_height),
        "#f4f6f8",
    )
    draw = ImageDraw.Draw(canvas)
    title_font, caption_font = _font(20), _font(16)
    for row_index, result in enumerate(text_results):
        y = row_index * row_height
        draw.rectangle((0, y, columns * cell_width, y + title_height - 1), fill="#263238")
        draw.text(
            (12, y + 8),
            f'Text query: "{result["query"]}" | Ranking: {method}',
            fill="white",
            font=title_font,
        )
        for column, item in enumerate(result["rankings"][method][:5]):
            record = records_by_id[item["id"]]
            x = column * cell_width
            try:
                with Image.open(record["path"]) as source:
                    image = ImageOps.fit(source.convert("RGB"), (cell_width - 12, image_height - 12))
                canvas.paste(image, (x + 6, y + title_height))
            except (OSError, ValueError):
                draw.rectangle((x + 6, y + title_height, x + cell_width - 6, y + title_height + image_height - 12), fill="#eeeeee")
                draw.text((x + 16, y + title_height + 16), "image unavailable", fill="#aa0000", font=caption_font)
            draw.rectangle(
                (x + 4, y + title_height + image_height, x + cell_width - 4, y + row_height),
                fill="white",
            )
            draw.text(
                (x + 10, y + title_height + image_height + 8),
                f'TOP {column + 1} | {item["label"]}\nCosine similarity: {item["score"]:.4f}',
                fill="#111111",
                font=caption_font,
                spacing=4,
            )
    destination.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(destination, dpi=(300, 300), optimize=True)


def write_class_metrics_svg(per_class: dict[str, Any], destination: Path) -> None:
    width, height = 900, 420
    left, top, chart_height = 100, 65, 260
    bar_width, gap = 78, 42
    svg = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">',
        '<rect width="100%" height="100%" fill="white"/>',
        '<text x="20" y="30" font-size="20" font-family="sans-serif">FashionCLIP category retrieval (category-label proxy)</text>',
    ]
    for index, label in enumerate(LABELS):
        values = per_class.get(label, {})
        recall = values.get("recall_at_5")
        x = left + index * (bar_width + gap)
        if recall is not None:
            bar_height = float(recall) * chart_height
            y = top + chart_height - bar_height
            svg.append(f'<rect x="{x}" y="{y:.1f}" width="{bar_width}" height="{bar_height:.1f}" fill="#536dfe"/>')
            svg.append(f'<text x="{x}" y="{max(top - 3, y - 7):.1f}" font-size="13" font-family="sans-serif">{recall:.3f}</text>')
        svg.append(f'<text x="{x - 6}" y="{top + chart_height + 23}" font-size="12" font-family="sans-serif">{html.escape(label)}</text>')
    svg.append(f'<line x1="{left - 10}" y1="{top + chart_height}" x2="{width - 25}" y2="{top + chart_height}" stroke="#444"/>')
    svg.append('<text x="20" y="400" font-size="12" font-family="sans-serif">Recall@5; relevance means same category label, not human-rated visual similarity.</text>')
    svg.append("</svg>")
    destination.parent.mkdir(parents=True, exist_ok=True)
    destination.write_text("\n".join(svg) + "\n", encoding="utf-8")


def write_tsne_visualization(
    records: list[dict[str, Any]],
    embeddings: Any,
    destination: Path,
    *,
    max_points: int = 1000,
    seed: int = 42,
) -> str:
    try:
        from sklearn.manifold import TSNE
    except ImportError:
        return "Skipped: install requirements-visualization.txt to enable optional t-SNE."
    import numpy as np

    if len(records) < 4:
        return "Skipped: fewer than four valid images."
    indices = list(range(len(records)))
    if len(indices) > max_points:
        indices = sorted(random.Random(seed).sample(indices, max_points))
    vectors = np.asarray(embeddings, dtype=np.float32)[indices]
    perplexity = min(30.0, max(2.0, (len(indices) - 1) / 3))
    coordinates = TSNE(
        n_components=2,
        random_state=seed,
        init="pca",
        learning_rate="auto",
        perplexity=perplexity,
        max_iter=500,
    ).fit_transform(vectors)
    width, height, margin = 900, 650, 35
    min_x, max_x = float(coordinates[:, 0].min()), float(coordinates[:, 0].max())
    min_y, max_y = float(coordinates[:, 1].min()), float(coordinates[:, 1].max())
    scale_x = max(max_x - min_x, 1e-8)
    scale_y = max(max_y - min_y, 1e-8)
    colors = {
        "tops": "#ef5350", "bottoms": "#42a5f5", "dresses": "#ab47bc",
        "outerwear": "#ffa726", "shoes": "#66bb6a", "accessories": "#26a69a",
    }
    image = Image.new("RGB", (width, height), "white")
    draw = ImageDraw.Draw(image)
    for index, point in enumerate(coordinates):
        x = margin + (float(point[0]) - min_x) / scale_x * (width - 2 * margin)
        y = margin + (float(point[1]) - min_y) / scale_y * (height - 2 * margin)
        label = records[indices[index]]["label"]
        draw.ellipse((x - 3, y - 3, x + 3, y + 3), fill=colors.get(label, "#333333"))
    draw.text((15, 10), "FashionCLIP t-SNE, colored by existing category labels (exploratory)", fill="#111111", font=_font(17))
    destination.parent.mkdir(parents=True, exist_ok=True)
    image.save(destination)
    return f"Generated t-SNE for {len(indices)} images; visualization is exploratory, not a quality metric."
