from __future__ import annotations

import json
import logging
import threading
import time
from typing import Any

import requests

from app.errors import ErrorCode, WorkerError
from app.inference.catvton_runtime import CatVtonRuntime
from app.inference.output import validate_png
from app.services.job_api import JobApi
from app.services.supabase_storage import SupabaseStorage
from app.settings import Settings


logger = logging.getLogger("catvton.worker")


class Worker:
    def __init__(self, settings: Settings) -> None:
        self.settings = settings
        self.api = JobApi(settings)
        self.storage = SupabaseStorage(settings)
        self.runtime = CatVtonRuntime(
            settings.model_cache_dir,
            max_image_bytes=settings.max_image_bytes,
            max_image_pixels=settings.max_image_pixels,
        )
        self.ready = False
        self.stop_event = threading.Event()
        self._last_cleanup = 0.0

    def initialize(self) -> None:
        self.runtime.initialize()
        self.ready = True

    def run(self) -> None:
        try:
            while not self.stop_event.is_set():
                if time.monotonic() - self._last_cleanup > 3600:
                    try:
                        self.api.call("cleanup")
                    except (requests.RequestException, ValueError, WorkerError):
                        logger.warning("retention_cleanup_failed")
                    self._last_cleanup = time.monotonic()
                try:
                    response = self.api.call("claim")
                except (requests.RequestException, ValueError, WorkerError):
                    logger.warning("queue_claim_failed")
                    self.stop_event.wait(self.settings.poll_interval_seconds)
                    continue
                job = response.get("job")
                if not isinstance(job, dict):
                    self.stop_event.wait(self.settings.poll_interval_seconds)
                    continue
                self._process(job)
        finally:
            self.api.close()
            self.storage.close()

    def stop(self) -> None:
        self.stop_event.set()

    def _process(self, job: dict[str, Any]) -> None:
        job_id = str(job.get("id", ""))
        lease_token = str(job.get("lease_token", ""))
        lease_lost = threading.Event()
        heartbeat_stop = threading.Event()
        heartbeat = threading.Thread(
            target=self._heartbeat,
            args=(job_id, lease_token, heartbeat_stop, lease_lost, int(job.get("lease_seconds", self.settings.lease_seconds))),
            daemon=True,
        )
        heartbeat.start()
        started = time.monotonic()
        try:
            download_started = time.monotonic()
            person, person_mime = self.storage.download(
                str(job["person_image_url"]),
                bucket="try-on-media",
                object_path=str(job["person_image_path"]),
            )
            person_download_seconds = time.monotonic() - download_started
            download_started = time.monotonic()
            garment, garment_mime = self.storage.download(
                str(job["garment_image_url"]),
                bucket="wardrobe-media",
                object_path=str(job["garment_image_path"]),
            )
            garment_download_seconds = time.monotonic() - download_started
            self._assert_active_lease(job_id, lease_token, lease_lost)
            png, metrics = self.runtime.infer(person, person_mime, garment, garment_mime)
            validate_png(png)
            self._assert_active_lease(job_id, lease_token, lease_lost)
            upload_started = time.monotonic()
            upload_grant = self.api.call(
                "prepare_upload",
                job_id=job_id,
                lease_token=lease_token,
            )
            result_path = str(job["result_image_path"])
            upload_url = upload_grant.get("result_upload_url")
            if (
                upload_grant.get("result_image_path") != result_path
                or not isinstance(upload_url, str)
                or not upload_url
            ):
                raise WorkerError(
                    ErrorCode.STORAGE_UPLOAD_FAILED,
                    "The result upload grant did not match the job.",
                )
            self.storage.upload_png(
                upload_url,
                png,
                bucket="try-on-media",
                object_path=result_path,
            )
            metrics["upload_seconds"] = time.monotonic() - upload_started
            metrics["person_download_seconds"] = person_download_seconds
            metrics["garment_download_seconds"] = garment_download_seconds
            metrics["queue_wait_seconds"] = float(job.get("queue_wait_seconds", 0))
            if lease_lost.is_set():
                raise WorkerError(ErrorCode.JOB_LEASE_LOST, "The job lease is no longer active.")
            completion = self.api.call(
                "complete",
                job_id=job_id,
                lease_token=lease_token,
            )
            if completion.get("input_cleanup_pending") is True:
                logger.warning(json.dumps({
                    "event": "input_cleanup_pending",
                    "job_id": job_id,
                }))
            logger.info(json.dumps({
                "event": "job_completed",
                "job_id": job_id,
                "attempt": job.get("attempts"),
                "total_seconds": round(time.monotonic() - started, 3),
                **{name: round(value, 3) for name, value in metrics.items()},
            }))
        except WorkerError as error:
            if error.code != ErrorCode.JOB_LEASE_LOST:
                self._fail(job_id, lease_token, error.code)
            logger.warning(json.dumps({"event": "job_failed", "job_id": job_id, "error_code": error.code.value}))
        except (requests.RequestException, ValueError, KeyError):
            self._fail(job_id, lease_token, ErrorCode.STORAGE_UPLOAD_FAILED)
            logger.warning(json.dumps({"event": "job_failed", "job_id": job_id, "error_code": ErrorCode.STORAGE_UPLOAD_FAILED.value}))
        except Exception as error:
            code = (
                ErrorCode.CUDA_OUT_OF_MEMORY
                if type(error).__name__ == "OutOfMemoryError" and type(error).__module__.startswith("torch")
                else ErrorCode.MODEL_LOAD_FAILED
            )
            self._fail(job_id, lease_token, code)
            logger.error(json.dumps({"event": "job_failed", "job_id": job_id, "error_code": code.value}))
        finally:
            heartbeat_stop.set()
            heartbeat.join(timeout=5)

    def _assert_active_lease(
        self,
        job_id: str,
        lease_token: str,
        lease_lost: threading.Event,
    ) -> None:
        if lease_lost.is_set():
            raise WorkerError(
                ErrorCode.JOB_LEASE_LOST,
                "The job lease is no longer active.",
            )
        try:
            response = self.api.call(
                "heartbeat",
                job_id=job_id,
                lease_token=lease_token,
            )
        except (requests.RequestException, ValueError, WorkerError) as error:
            lease_lost.set()
            raise WorkerError(
                ErrorCode.JOB_LEASE_LOST,
                "The job lease could not be verified.",
            ) from error
        if response.get("active") is not True:
            lease_lost.set()
            raise WorkerError(
                ErrorCode.JOB_LEASE_LOST,
                "The job lease is no longer active.",
            )

    def _heartbeat(
        self,
        job_id: str,
        lease_token: str,
        stop: threading.Event,
        lease_lost: threading.Event,
        lease_seconds: int,
    ) -> None:
        interval = max(20, lease_seconds // 3)
        while not stop.wait(interval):
            try:
                response = self.api.call("heartbeat", job_id=job_id, lease_token=lease_token)
            except (requests.RequestException, ValueError, WorkerError):
                lease_lost.set()
                return
            if response.get("active") is not True:
                lease_lost.set()
                return

    def _fail(self, job_id: str, lease_token: str, code: ErrorCode) -> None:
        try:
            self.api.call("fail", job_id=job_id, lease_token=lease_token, error_code=code.value)
        except (requests.RequestException, ValueError):
            logger.error(json.dumps({"event": "job_failure_update_failed", "job_id": job_id}))
        except WorkerError:
            logger.error(json.dumps({"event": "job_failure_update_failed", "job_id": job_id}))
