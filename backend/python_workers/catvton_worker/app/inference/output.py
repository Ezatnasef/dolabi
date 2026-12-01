from __future__ import annotations

import io

from PIL import Image, UnidentifiedImageError

from app.errors import ErrorCode, WorkerError
from app.inference.preprocessing import TARGET_SIZE


def validate_png(data: bytes) -> None:
    if not data.startswith(b"\x89PNG\r\n\x1a\n"):
        raise WorkerError(ErrorCode.INVALID_IMAGE, "The generated result is not a valid PNG.")
    try:
        with Image.open(io.BytesIO(data)) as image:
            if image.format != "PNG" or image.size != TARGET_SIZE:
                raise WorkerError(ErrorCode.INVALID_IMAGE, "The generated result has invalid dimensions.")
            image.verify()
    except WorkerError:
        raise
    except (UnidentifiedImageError, OSError) as error:
        raise WorkerError(ErrorCode.INVALID_IMAGE, "The generated result is corrupt.") from error
