from __future__ import annotations

from enum import StrEnum


class ErrorCode(StrEnum):
    INVALID_IMAGE = "INVALID_IMAGE"
    UNSUPPORTED_IMAGE = "UNSUPPORTED_IMAGE"
    IMAGE_TOO_LARGE = "IMAGE_TOO_LARGE"
    GARMENT_NOT_FOUND = "GARMENT_NOT_FOUND"
    GPU_UNAVAILABLE = "GPU_UNAVAILABLE"
    MODEL_LOAD_FAILED = "MODEL_LOAD_FAILED"
    CUDA_OUT_OF_MEMORY = "CUDA_OUT_OF_MEMORY"
    INFERENCE_TIMEOUT = "INFERENCE_TIMEOUT"
    STORAGE_DOWNLOAD_FAILED = "STORAGE_DOWNLOAD_FAILED"
    STORAGE_UPLOAD_FAILED = "STORAGE_UPLOAD_FAILED"
    JOB_LEASE_LOST = "JOB_LEASE_LOST"
    WORKER_RESTARTED = "WORKER_RESTARTED"
    DATABASE_UPDATE_FAILED = "DATABASE_UPDATE_FAILED"


class WorkerError(Exception):
    def __init__(self, code: ErrorCode, user_message: str) -> None:
        super().__init__(code.value)
        self.code = code
        self.user_message = user_message
