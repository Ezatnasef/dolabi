from __future__ import annotations

import io
import warnings
from dataclasses import dataclass

from PIL import Image, ImageOps, UnidentifiedImageError

from app.errors import ErrorCode, WorkerError

TARGET_SIZE = (768, 1024)
MIME_BY_FORMAT = {
    "PNG": "image/png",
    "JPEG": "image/jpeg",
    "WEBP": "image/webp",
}
SIGNATURES = {
    "PNG": b"\x89PNG\r\n\x1a\n",
    "JPEG": b"\xff\xd8\xff",
}


@dataclass(frozen=True)
class DecodedImage:
    image: Image.Image
    mime_type: str


def decode_image(data: bytes, declared_mime: str | None, *, max_bytes: int, max_pixels: int) -> DecodedImage:
    if not data:
        raise WorkerError(ErrorCode.INVALID_IMAGE, "The selected image is empty or invalid.")
    if len(data) > max_bytes:
        raise WorkerError(ErrorCode.IMAGE_TOO_LARGE, "The selected image exceeds the 20 MiB limit.")
    detected = _detect_signature(data)
    if detected is None:
        raise WorkerError(ErrorCode.UNSUPPORTED_IMAGE, "Use a PNG, JPEG, or WebP image.")
    declared = (declared_mime or "").split(";", 1)[0].strip().lower()
    if declared and declared != MIME_BY_FORMAT[detected]:
        raise WorkerError(ErrorCode.UNSUPPORTED_IMAGE, "The image format does not match its declared type.")

    try:
        with warnings.catch_warnings():
            warnings.simplefilter("error", Image.DecompressionBombWarning)
            with Image.open(io.BytesIO(data)) as source:
                if source.format != detected or source.width < 1 or source.height < 1:
                    raise WorkerError(ErrorCode.INVALID_IMAGE, "The selected image is corrupt or invalid.")
                if source.width * source.height > max_pixels:
                    raise WorkerError(ErrorCode.IMAGE_TOO_LARGE, "The image dimensions exceed the supported limit.")
                source.verify()
            with Image.open(io.BytesIO(data)) as source:
                oriented = ImageOps.exif_transpose(source)
                return DecodedImage(oriented.convert("RGB"), MIME_BY_FORMAT[detected])
    except WorkerError:
        raise
    except (
        UnidentifiedImageError,
        OSError,
        SyntaxError,
        Image.DecompressionBombError,
        Image.DecompressionBombWarning,
    ) as error:
        raise WorkerError(ErrorCode.INVALID_IMAGE, "The selected image is corrupt or invalid.") from error


def prepare_person(image: Image.Image) -> Image.Image:
    source = image.convert("RGB")
    width, height = source.size
    target_width, target_height = TARGET_SIZE
    if width / height < target_width / target_height:
        new_width = width
        new_height = width * target_height // target_width
    else:
        new_height = height
        new_width = height * target_width // target_height
    cropped = source.crop(
        (
            (width - new_width) // 2,
            (height - new_height) // 2,
            (width + new_width) // 2,
            (height + new_height) // 2,
        )
    )
    return cropped.resize(TARGET_SIZE, Image.Resampling.LANCZOS)


def prepare_garment(image: Image.Image) -> Image.Image:
    source = image.convert("RGB")
    width, height = source.size
    target_width, target_height = TARGET_SIZE
    if width / height < target_width / target_height:
        new_height = target_height
        new_width = width * target_height // height
    else:
        new_width = target_width
        new_height = height * target_width // width
    resized = source.resize((new_width, new_height), Image.Resampling.LANCZOS)
    canvas = Image.new("RGB", TARGET_SIZE, (255, 255, 255))
    canvas.paste(resized, ((target_width - new_width) // 2, (target_height - new_height) // 2))
    return canvas


def prepare_mask(image: Image.Image) -> Image.Image:
    source = image.convert("L")
    width, height = source.size
    target_width, target_height = TARGET_SIZE
    if width / height < target_width / target_height:
        new_width = width
        new_height = width * target_height // target_width
    else:
        new_height = height
        new_width = height * target_width // target_height
    cropped = source.crop(
        (
            (width - new_width) // 2,
            (height - new_height) // 2,
            (width + new_width) // 2,
            (height + new_height) // 2,
        )
    )
    return validate_mask(cropped.resize(TARGET_SIZE, Image.Resampling.LANCZOS))


def validate_mask(mask: Image.Image) -> Image.Image:
    if mask.size != TARGET_SIZE:
        raise WorkerError(ErrorCode.INVALID_IMAGE, "The generated body mask has invalid dimensions.")
    result = mask.convert("L")
    extrema = result.getextrema()
    if extrema is None or extrema[0] == extrema[1]:
        raise WorkerError(ErrorCode.INVALID_IMAGE, "The generated body mask is empty or uniform.")
    return result


def _detect_signature(data: bytes) -> str | None:
    for image_format, signature in SIGNATURES.items():
        if data.startswith(signature):
            return image_format
    if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "WEBP"
    return None
