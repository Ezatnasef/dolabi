from __future__ import annotations

from urllib.parse import parse_qs, quote, urlsplit

import requests

from app.errors import ErrorCode, WorkerError
from app.settings import Settings


class SupabaseStorage:
    def __init__(self, settings: Settings) -> None:
        self.origin = urlsplit(settings.supabase_url)
        self.api_key = settings.supabase_anon_key
        self.max_image_bytes = settings.max_image_bytes
        self.session = requests.Session()

    def download(
        self,
        signed_url: str,
        *,
        bucket: str,
        object_path: str,
    ) -> tuple[bytes, str]:
        self._validate_url(signed_url, bucket, object_path, upload=False)
        try:
            with self.session.get(
                signed_url,
                headers={"apikey": self.api_key},
                allow_redirects=False,
                stream=True,
                timeout=(10, 120),
            ) as response:
                if response.status_code != 200:
                    raise WorkerError(
                        ErrorCode.STORAGE_DOWNLOAD_FAILED,
                        "An authorized input image could not be downloaded.",
                    )
                content_length = response.headers.get("Content-Length")
                if content_length is not None:
                    try:
                        declared_length = int(content_length)
                    except ValueError as error:
                        raise WorkerError(
                            ErrorCode.STORAGE_DOWNLOAD_FAILED,
                            "The authorized image response is invalid.",
                        ) from error
                    if declared_length < 0:
                        raise WorkerError(
                            ErrorCode.STORAGE_DOWNLOAD_FAILED,
                            "The authorized image response is invalid.",
                        )
                    if declared_length > self.max_image_bytes:
                        raise WorkerError(
                            ErrorCode.IMAGE_TOO_LARGE,
                            "The selected image exceeds the 20 MiB limit.",
                        )

                chunks: list[bytes] = []
                total_bytes = 0
                for chunk in response.iter_content(chunk_size=64 * 1024):
                    if not chunk:
                        continue
                    total_bytes += len(chunk)
                    if total_bytes > self.max_image_bytes:
                        raise WorkerError(
                            ErrorCode.IMAGE_TOO_LARGE,
                            "The selected image exceeds the 20 MiB limit.",
                        )
                    chunks.append(chunk)
                mime_type = response.headers.get("Content-Type", "").split(";", 1)[0].lower()
                return b"".join(chunks), mime_type
        except WorkerError:
            raise
        except requests.RequestException as error:
            raise WorkerError(
                ErrorCode.STORAGE_DOWNLOAD_FAILED,
                "An authorized input image could not be downloaded.",
            ) from error

    def upload_png(
        self,
        signed_url: str,
        data: bytes,
        *,
        bucket: str,
        object_path: str,
    ) -> None:
        self._validate_url(signed_url, bucket, object_path, upload=True)
        try:
            response = self.session.put(
                signed_url,
                data=data,
                headers={
                    "apikey": self.api_key,
                    "Content-Type": "image/png",
                    "x-upsert": "false",
                },
                allow_redirects=False,
                timeout=(10, 120),
            )
        except requests.RequestException as error:
            raise WorkerError(
                ErrorCode.STORAGE_UPLOAD_FAILED,
                "The generated image could not be saved.",
            ) from error
        if response.status_code not in (200, 201):
            raise WorkerError(
                ErrorCode.STORAGE_UPLOAD_FAILED,
                "The generated image could not be saved.",
            )

    def close(self) -> None:
        self.session.close()

    def _validate_url(
        self,
        value: str,
        bucket: str,
        object_path: str,
        *,
        upload: bool,
    ) -> None:
        candidate = urlsplit(value)
        segments = object_path.split("/")
        endpoint = "upload/sign" if upload else "sign"
        expected_path = (
            f"/storage/v1/object/{endpoint}/{bucket}/"
            f"{quote(object_path, safe='/')}"
        )
        if (
            bucket not in {"try-on-media", "wardrobe-media"}
            or not object_path
            or len(object_path) > 512
            or any(
                not segment
                or segment in {".", ".."}
                or any(not (char.isalnum() or char in "._-") for char in segment)
                for segment in segments
            )
            or candidate.scheme != self.origin.scheme
            or candidate.netloc != self.origin.netloc
            or candidate.path != expected_path
            or candidate.fragment
            or not parse_qs(candidate.query).get("token", [""])[0]
        ):
            code = ErrorCode.STORAGE_UPLOAD_FAILED if upload else ErrorCode.STORAGE_DOWNLOAD_FAILED
            raise WorkerError(code, "The authorized image grant is invalid.")
