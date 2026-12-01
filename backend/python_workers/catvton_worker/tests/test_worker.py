from __future__ import annotations

import io
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

from PIL import Image

from app.errors import ErrorCode, WorkerError
from app.settings import Settings
from app.worker import Worker


def valid_png() -> bytes:
    output = io.BytesIO()
    Image.new("RGB", (768, 1024), (30, 60, 90)).save(output, format="PNG")
    return output.getvalue()


class WorkerTests(unittest.TestCase):
    def setUp(self) -> None:
        settings = Settings(
            supabase_url="https://project.example",
            supabase_anon_key="public-key",
            worker_secret="x" * 40,
            model_cache_dir=Path("unused"),
            worker_id="test-worker",
            poll_interval_seconds=1,
            lease_seconds=60,
            max_attempts=3,
            max_image_bytes=20 * 1024 * 1024,
            max_image_pixels=40_000_000,
        )
        patches = (
            patch("app.worker.JobApi"),
            patch("app.worker.SupabaseStorage"),
            patch("app.worker.CatVtonRuntime"),
        )
        self.addCleanup(patches[2].stop)
        self.addCleanup(patches[1].stop)
        self.addCleanup(patches[0].stop)
        self.api_class = patches[0].start()
        self.storage_class = patches[1].start()
        self.runtime_class = patches[2].start()
        self.api = self.api_class.return_value
        self.storage = self.storage_class.return_value
        self.runtime = self.runtime_class.return_value
        self.storage.download.side_effect = [
            (b"person", "image/png"),
            (b"garment", "image/jpeg"),
        ]
        self.runtime.infer.return_value = (valid_png(), {"inference_seconds": 1.0})
        self.api.call.side_effect = self._api_response
        self.worker = Worker(settings)
        self.job = {
            "id": "job-id",
            "lease_token": "lease-id",
            "lease_seconds": 60,
            "attempts": 1,
            "person_image_path": "user-id/job-id/person.png",
            "garment_image_path": "user-id/clothing_1.png",
            "result_image_path": "user-id/job-id/result-lease-id.png",
            "person_image_url": "https://storage.example/person",
            "garment_image_url": "https://storage.example/garment",
        }

    def _api_response(self, action: str, **_payload: object) -> dict[str, object]:
        if action == "heartbeat":
            return {"active": True}
        if action == "prepare_upload":
            return {
                "result_image_path": self.job["result_image_path"],
                "result_upload_url": "https://storage.example/upload",
            }
        if action == "complete":
            return {"input_cleanup_pending": False}
        return {}

    def test_process_uploads_validated_output_and_completes_current_lease(self) -> None:
        self.worker._process(self.job)

        self.runtime.infer.assert_called_once_with(
            b"person",
            "image/png",
            b"garment",
            "image/jpeg",
        )
        self.storage.upload_png.assert_called_once()
        self.assertEqual(self.storage.upload_png.call_args.args[0], "https://storage.example/upload")
        self.assertEqual(
            self.storage.upload_png.call_args.kwargs,
            {
                "bucket": "try-on-media",
                "object_path": self.job["result_image_path"],
            },
        )
        self.api.call.assert_any_call("complete", job_id="job-id", lease_token="lease-id")
        self.assertEqual(
            [call.args[0] for call in self.api.call.call_args_list],
            ["heartbeat", "heartbeat", "prepare_upload", "complete"],
        )

    def test_cancelled_job_does_not_start_catvton_inference(self) -> None:
        self.api.call.side_effect = [{"active": False}]

        self.worker._process(self.job)

        self.runtime.infer.assert_not_called()
        self.storage.upload_png.assert_not_called()

    def test_cancelled_job_does_not_upload_result_after_inference(self) -> None:
        self.api.call.side_effect = [{"active": True}, {"active": False}]

        self.worker._process(self.job)

        self.runtime.infer.assert_called_once()
        self.storage.upload_png.assert_not_called()

    def test_mismatched_upload_grant_does_not_upload_result(self) -> None:
        self.api.call.side_effect = [
            {"active": True},
            {"active": True},
            {
                "result_image_path": "another-user/another-job/result.png",
                "result_upload_url": "https://storage.example/upload",
            },
            {},
        ]

        self.worker._process(self.job)

        self.storage.upload_png.assert_not_called()
        self.api.call.assert_any_call(
            "fail",
            job_id="job-id",
            lease_token="lease-id",
            error_code=ErrorCode.STORAGE_UPLOAD_FAILED.value,
        )

    def test_invalid_image_fails_job_without_uploading_result(self) -> None:
        self.runtime.infer.side_effect = WorkerError(
            ErrorCode.INVALID_IMAGE,
            "The selected image is invalid.",
        )

        self.worker._process(self.job)

        self.storage.upload_png.assert_not_called()
        self.api.call.assert_any_call(
            "fail",
            job_id="job-id",
            lease_token="lease-id",
            error_code=ErrorCode.INVALID_IMAGE.value,
        )


if __name__ == "__main__":
    unittest.main()
