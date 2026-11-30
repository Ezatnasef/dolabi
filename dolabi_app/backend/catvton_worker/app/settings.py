from __future__ import annotations

import os
from dataclasses import dataclass
from pathlib import Path
from urllib.parse import urlsplit


MAX_IMAGE_BYTES = 20 * 1024 * 1024
MAX_IMAGE_PIXELS = 40_000_000


@dataclass(frozen=True)
class Settings:
    supabase_url: str
    supabase_anon_key: str
    worker_secret: str
    model_cache_dir: Path
    worker_id: str
    poll_interval_seconds: int
    lease_seconds: int
    max_attempts: int
    max_image_bytes: int
    max_image_pixels: int

    @classmethod
    def from_env(cls) -> Settings:
        def required(name: str) -> str:
            value = os.environ.get(name, "").strip()
            if not value:
                raise ValueError(f"{name} must be configured")
            return value

        def positive_int(name: str, default: int) -> int:
            raw = os.environ.get(name, str(default))
            try:
                value = int(raw)
            except ValueError as error:
                raise ValueError(f"{name} must be a positive integer") from error
            if value <= 0:
                raise ValueError(f"{name} must be a positive integer")
            return value

        url = required("SUPABASE_URL").rstrip("/")
        parsed_url = urlsplit(url)
        local_http = (
            parsed_url.scheme == "http"
            and parsed_url.hostname in {"localhost", "127.0.0.1"}
        )
        if (
            parsed_url.scheme != "https"
            and not local_http
        ) or (
            not parsed_url.hostname
            or parsed_url.username is not None
            or parsed_url.password is not None
            or parsed_url.path not in ("", "/")
            or parsed_url.query
            or parsed_url.fragment
        ):
            raise ValueError("SUPABASE_URL must use HTTPS outside local development")
        secret = required("TRY_ON_WORKER_SECRET")
        if len(secret) < 32:
            raise ValueError("TRY_ON_WORKER_SECRET must contain at least 32 characters")
        worker_id = os.environ.get("WORKER_ID", "catvton-worker-1").strip()
        if not worker_id or len(worker_id) > 80:
            raise ValueError("WORKER_ID must contain between 1 and 80 characters")
        lease_seconds = positive_int("WORKER_LEASE_SECONDS", 240)
        max_attempts = positive_int("WORKER_MAX_ATTEMPTS", 3)
        max_image_bytes = positive_int("TRY_ON_MAX_IMAGE_BYTES", MAX_IMAGE_BYTES)
        max_image_pixels = positive_int("TRY_ON_MAX_IMAGE_PIXELS", MAX_IMAGE_PIXELS)
        if not 60 <= lease_seconds <= 600:
            raise ValueError("WORKER_LEASE_SECONDS must be between 60 and 600")
        if not 1 <= max_attempts <= 5:
            raise ValueError("WORKER_MAX_ATTEMPTS must be between 1 and 5")
        if max_image_bytes > MAX_IMAGE_BYTES:
            raise ValueError("TRY_ON_MAX_IMAGE_BYTES cannot exceed 20 MiB")
        if max_image_pixels > MAX_IMAGE_PIXELS:
            raise ValueError("TRY_ON_MAX_IMAGE_PIXELS cannot exceed 40 million")
        return cls(
            supabase_url=url,
            supabase_anon_key=required("SUPABASE_ANON_KEY"),
            worker_secret=secret,
            model_cache_dir=Path(os.environ.get("MODEL_CACHE_DIR", "/var/cache/catvton")),
            worker_id=worker_id,
            poll_interval_seconds=positive_int("WORKER_POLL_INTERVAL_SECONDS", 5),
            lease_seconds=lease_seconds,
            max_attempts=max_attempts,
            max_image_bytes=max_image_bytes,
            max_image_pixels=max_image_pixels,
        )
