from __future__ import annotations

import ast
import json
import zipfile
from pathlib import Path, PurePosixPath
from tempfile import TemporaryDirectory

import pytest


PROJECT_ROOT = Path(__file__).resolve().parents[4]
NOTEBOOK_PATH = (
    PROJECT_ROOT
    / "application"
    / "dolabi_app"
    / "ml"
    / "virtual_try_on"
    / "catvton"
    / "kaggle"
    / "catvton_kaggle.ipynb"
)


def _notebook() -> dict:
    return json.loads(NOTEBOOK_PATH.read_text(encoding="utf-8"))


def _cell_source(cell_id: str) -> str:
    cell = next(cell for cell in _notebook()["cells"] if cell.get("id") == cell_id)
    return "".join(cell["source"])


def _package_reader(input_dir: Path):
    source = _cell_source("catvton-patch-import")
    module = ast.parse(source)
    function = next(
        node
        for node in module.body
        if isinstance(node, ast.FunctionDef) and node.name == "read_dolabi_package"
    )
    isolated_module = ast.Module(body=[function], type_ignores=[])
    namespace = {
        "KAGGLE_INPUT_DIR": input_dir,
        "PACKAGE_PATTERN": "dolabi_try_on_package_*.zip",
        "MAX_IMAGE_BYTES": 20 * 1024 * 1024,
        "PurePosixPath": PurePosixPath,
        "zipfile": zipfile,
    }
    exec(compile(isolated_module, str(NOTEBOOK_PATH), "exec"), namespace)
    return namespace["read_dolabi_package"]


def test_notebook_code_cells_are_valid_python() -> None:
    for cell in _notebook()["cells"]:
        if cell["cell_type"] == "code":
            ast.parse("".join(cell["source"]), filename=cell["id"])


def test_notebook_reads_app_package_and_inspects_mask_before_inference() -> None:
    config = _cell_source("catvton-config")
    install = _cell_source("catvton-install")
    package_inputs = _cell_source("catvton-patch-import")
    mask = _cell_source("catvton-mask")
    inference = _cell_source("catvton-inference")

    assert 'INPUT_MODE = "dolabi_package"' in config
    assert 'if INPUT_MODE != "dolabi_package":' in install
    assert "MANUAL_MASK_PATH" not in install
    assert "dolabi_try_on_package_*.zip" in config
    assert "person.png" in package_inputs
    assert "garment.png" in package_inputs
    assert "manual_mask.png" in mask
    assert "STOP: inspect the mask" in mask
    assert "catvton_result.png" in inference
    assert "24a6952918a8c6168b89ae32ad61e7e447e3987b" in config
    assert "2969fcf85fe62f2036605716f0b56f0b81d01d79" in config
    assert "8a4288a76071f7280aedbdb3253bdb9e9d5d84bb" in config
    assert "VAE_REVISION = \"31f26fdeee1355a5c34592e401dd41e45d25a493\"" in config
    assert "VAE_SHA256 = \"a1d993488569e928462932c8c38a0760b874d166399b14414135bd9c42df5815\"" in config
    assert "torch==2" not in install


def test_package_reader_loads_exact_app_zip_inputs_without_extracting_them() -> None:
    expected = {
        "person.png": b"person image",
        "garment.png": b"garment image",
        "manual_mask.png": b"binary mask",
    }
    with TemporaryDirectory() as temporary:
        input_dir = Path(temporary) / "input"
        dataset_dir = input_dir / "private_dataset"
        dataset_dir.mkdir(parents=True)
        package_path = dataset_dir / "dolabi_try_on_package_12345.zip"
        with zipfile.ZipFile(package_path, "w") as package:
            for name, content in expected.items():
                package.writestr(name, content)
            package.writestr("catvton_kaggle.ipynb", "{}")
            package.writestr("README.txt", "private package")

        assert _package_reader(input_dir)() == expected


def test_package_reader_rejects_missing_or_duplicate_images() -> None:
    with TemporaryDirectory() as temporary:
        input_dir = Path(temporary) / "input"
        input_dir.mkdir()
        package_path = input_dir / "dolabi_try_on_package_12345.zip"
        with zipfile.ZipFile(package_path, "w") as package:
            package.writestr("person.png", b"person")

        with pytest.raises(ValueError, match="missing"):
            _package_reader(input_dir)()

        with zipfile.ZipFile(package_path, "w") as package:
            package.writestr("person.png", b"person")
            package.writestr("folder/person.png", b"duplicate")
            package.writestr("garment.png", b"garment")
            package.writestr("manual_mask.png", b"mask")

        with pytest.raises(ValueError, match="duplicate person.png"):
            _package_reader(input_dir)()


def test_package_reader_accepts_dataset_files_kaggle_unpacked() -> None:
    expected = {
        "person.png": b"person image",
        "garment.png": b"garment image",
        "manual_mask.png": b"binary mask",
    }
    with TemporaryDirectory() as temporary:
        input_dir = Path(temporary) / "input"
        dataset_dir = input_dir / "private_dataset"
        dataset_dir.mkdir(parents=True)
        for name, content in expected.items():
            (dataset_dir / name).write_bytes(content)

        assert _package_reader(input_dir)() == expected
