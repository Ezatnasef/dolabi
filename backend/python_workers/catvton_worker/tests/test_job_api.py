from __future__ import annotations

import unittest
from types import SimpleNamespace
from unittest.mock import Mock, patch

from app.errors import ErrorCode, WorkerError
from app.services.job_api import JobApi


class JobApiTests(unittest.TestCase):
    def _call_with_error(self, response: Mock) -> WorkerError:
        settings = SimpleNamespace(
            supabase_url="https://project.example",
            supabase_anon_key="public-key",
            worker_secret="x" * 40,
            worker_id="test-worker",
            lease_seconds=60,
            max_attempts=3,
        )
        with patch("app.services.job_api.requests.Session") as session_class:
            session_class.return_value.post.return_value = response
            api = JobApi(settings)
            with self.assertRaises(WorkerError) as raised:
                api.call("prepare_upload", job_id="job-id", lease_token="lease-id")
            return raised.exception

    def test_api_error_code_is_preserved(self) -> None:
        response = Mock(status_code=503)
        response.json.return_value = {"error": "STORAGE_UPLOAD_FAILED"}

        error = self._call_with_error(response)

        self.assertEqual(error.code, ErrorCode.STORAGE_UPLOAD_FAILED)

    def test_unknown_api_error_uses_safe_generic_code(self) -> None:
        response = Mock(status_code=503)
        response.json.return_value = {"error": "UNEXPECTED_INTERNAL_DETAIL"}

        error = self._call_with_error(response)

        self.assertEqual(error.code, ErrorCode.DATABASE_UPDATE_FAILED)


if __name__ == "__main__":
    unittest.main()
