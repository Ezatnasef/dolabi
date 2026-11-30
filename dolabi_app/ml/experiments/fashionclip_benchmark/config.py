from __future__ import annotations

from pathlib import Path

MODEL_ID = "Marqo/marqo-fashionCLIP"
MODEL_REVISION = "44f4c655124ed71e90cbf528d82f508d69d8a81b"
LABELS = ("tops", "bottoms", "dresses", "outerwear", "shoes", "accessories")
DEFAULT_SEED = 42
DEFAULT_QUERY_FRACTION = 0.2
DEFAULT_BATCH_SIZE = 32
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}
TEXT_QUERIES = (
    "Black oversized casual shirt",
    "White cotton T-shirt",
    "Dark blue slim-fit jeans",
    "Brown leather jacket",
    "Red knitted sweater",
    "Formal navy blue dress",
    "White low-top sneakers",
)
TEXT_QUERY_CATEGORIES = {
    "Black oversized casual shirt": "tops",
    "White cotton T-shirt": "tops",
    "Dark blue slim-fit jeans": "bottoms",
    "Brown leather jacket": "outerwear",
    "Red knitted sweater": "tops",
    "Formal navy blue dress": "dresses",
    "White low-top sneakers": "shoes",
}

PACKAGE_DIR = Path(__file__).resolve().parent
REPO_ROOT = PACKAGE_DIR.parents[2]
DEFAULT_DATASET_ROOT = (
    REPO_ROOT / "ml" / "experiments" / "classifier_candidates" / "dataset_split" / "train"
)
RESULTS_DIR = PACKAGE_DIR / "results"
REPORTS_DIR = PACKAGE_DIR / "reports"
HF_HOME = PACKAGE_DIR / ".cache" / "huggingface"
MODEL_SNAPSHOT_DIR = (
    HF_HOME
    / "hub"
    / "models--Marqo--marqo-fashionCLIP"
    / "snapshots"
    / MODEL_REVISION
)
