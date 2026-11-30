from __future__ import annotations

import unittest
from pathlib import Path
from unittest.mock import MagicMock

from app.errors import ErrorCode, WorkerError
from app.services.supabase_storage import SupabaseStorage
from app.settings import Settings


class SupabaseStorageTests(unittest.TestCase):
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
            max_image_bytes=4,
            max_image_pixels=100,
        )
        self.storage = SupabaseStorage(settings)
        self.storage.session = MagicMock()
        self.addCleanup(self.storage.close)

    def test_download_accepts_only_expected_signed_object_and_streams_with_limit(self) -> None:
        response = MagicMock()
        response.__enter__.return_value = response
        response.status_code = 200
        response.headers = {
            "Content-Length": "3",
            "Content-Type": "image/png; charset=binary",
        }
        response.iter_content.return_value = [b"abc"]
        self.storage.session.get.return_value = response
        url = (
            "https://project.example/storage/v1/object/sign/"
            "try-on-media/user/job/person.png?token=grant"
        )

        image, mime_type = self.storage.download(
            url,
            bucket="try-on-media",
            object_path="user/job/person.png",
        )

        self.assertEqual(image, b"abc")
        self.assertEqual(mime_type, "image/png")
        self.storage.session.get.assert_called_once_with(
            url,
            headers={"apikey": "public-key"},
            allow_redirects=False,
            stream=True,
            timeout=(10, 120),
        )

    def test_download_rejects_wrong_bucket_or_object_before_network_access(self) -> None:
        with self.assertRaises(WorkerError) as raised:
            self.storage.download(
                "https://project.example/storage/v1/object/sign/try-on-media/other/file.png?token=x",
                bucket="try-on-media",
                object_path="user/job/person.png",
            )

        self.assertEqual(raised.exception.code, ErrorCode.STORAGE_DOWNLOAD_FAILED)
        self.storage.session.get.assert_not_called()

    def test_expired_signed_download_fails_as_retryable_storage_error(self) -> None:
        response = MagicMock()
        response.__enter__.return_value = response
        response.status_code = 403
        response.headers = {}
        self.storage.session.get.return_value = response

        with self.assertRaises(WorkerError) as raised:
            self.storage.download(
                "https://project.example/storage/v1/object/sign/try-on-media/user/job/person.png?token=expired",
                bucket="try-on-media",
                object_path="user/job/person.png",
            )

        self.assertEqual(raised.exception.code, ErrorCode.STORAGE_DOWNLOAD_FAILED)

    def test_download_rejects_oversized_response_before_or_during_streaming(self) -> None:
        response = MagicMock()
        response.__enter__.return_value = response
        response.status_code = 200
        response.headers = {"Content-Length": "5"}
        self.storage.session.get.return_value = response

        with self.assertRaises(WorkerError) as raised:
            self.storage.download(
                "https://project.example/storage/v1/object/sign/try-on-media/user/job/person.png?token=grant",
                bucket="try-on-media",
                object_path="user/job/person.png",
            )

        self.assertEqual(raised.exception.code, ErrorCode.IMAGE_TOO_LARGE)
        response.iter_content.assert_not_called()

        response.headers = {}
        response.iter_content.return_value = [b"12345"]
        with self.assertRaises(WorkerError) as raised:
            self.storage.download(
                "https://project.example/storage/v1/object/sign/try-on-media/user/job/person.png?token=grant",
                bucket="try-on-media",
                object_path="user/job/person.png",
            )
        self.assertEqual(raised.exception.code, ErrorCode.IMAGE_TOO_LARGE)

    def test_upload_requires_exact_signed_upload_path_and_grant_token(self) -> None:
        response = MagicMock(status_code=200)
        self.storage.session.put.return_value = response

        self.storage.upload_png(
            "https://project.example/storage/v1/object/upload/sign/try-on-media/user/job/result.png?token=grant",
            b"png",
            bucket="try-on-media",
            object_path="user/job/result.png",
        )

        with self.assertRaises(WorkerError) as raised:
            self.storage.upload_png(
                "https://project.example/storage/v1/object/upload/sign/try-on-media/user/job/other.png?token=grant",
                b"png",
                bucket="try-on-media",
                object_path="user/job/result.png",
            )
        self.assertEqual(raised.exception.code, ErrorCode.STORAGE_UPLOAD_FAILED)
        self.assertEqual(self.storage.session.put.call_count, 1)


if __name__ == "__main__":
    unittest.main()
