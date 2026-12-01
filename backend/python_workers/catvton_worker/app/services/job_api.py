from __future__ import annotations

import threading
from typing import Any

import requests

from app.errors import ErrorCode, WorkerError
from app.settings import Settings


class JobApi:
    def __init__(self, settings: Settings) -> None:
        self.settings = settings
        self.session = requests.Session()
        self.endpoint = f"{settings.supabase_url}/functions/v1/try-on-jobs"
        self._request_lock = threading.Lock()

    def call(self, action: str, **payload: Any) -> dict[str, Any]:
        if action == "claim":
            payload.update(
                worker_id=self.settings.worker_id,
                lease_seconds=self.settings.lease_seconds,
                max_attempts=self.settings.max_attempts,
            )
        elif action in ("heartbeat", "fail"):
            payload.setdefault("lease_seconds", self.settings.lease_seconds)
            payload.setdefault("max_attempts", self.settings.max_attempts)
        with self._request_lock:
            response = self.session.post(
                self.endpoint,
                json={"action": action, **payload},
                headers={
                    "apikey": self.settings.supabase_anon_key,
                    "X-Try-On-Worker": self.settings.worker_secret,
                    "Content-Type": "application/json",
                },
                timeout=(10, 30),
            )
        if response.status_code == 409:
            raise WorkerError(
                ErrorCode.JOB_LEASE_LOST,
                "The job lease is no longer active.",
            )
        if response.status_code >= 400:
            error_code = ErrorCode.DATABASE_UPDATE_FAILED
            try:
                body = response.json()
            except ValueError:
                body = None
            if isinstance(body, dict) and isinstance(body.get("error"), str):
                try:
                    error_code = ErrorCode(body["error"])
                except ValueError:
                    pass
            raise WorkerError(
                error_code,
                "The try-on job could not be updated.",
            )
        result = response.json()
        if not isinstance(result, dict):
            raise ValueError("The job API returned an invalid response.")
        return result

    def close(self) -> None:
        self.session.close()
