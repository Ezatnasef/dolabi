from __future__ import annotations

import os
import unittest
from unittest.mock import patch

from app.settings import MAX_IMAGE_BYTES, MAX_IMAGE_PIXELS, Settings


class SettingsTests(unittest.TestCase):
    def _load(self, **overrides: str) -> Settings:
        values = {
            "SUPABASE_URL": "https://project.example",
            "SUPABASE_ANON_KEY": "public-key",
            "TRY_ON_WORKER_SECRET": "x" * 40,
        }
        values.update(overrides)
        with patch.dict(os.environ, values, clear=True):
            return Settings.from_env()

    def test_accepts_https_and_exact_localhost_development_origins(self) -> None:
        self.assertEqual(self._load().supabase_url, "https://project.example")
        self.assertEqual(
            self._load(SUPABASE_URL="http://localhost:54321").supabase_url,
            "http://localhost:54321",
        )

    def test_rejects_http_hostname_prefix_lookalikes_and_url_credentials(self) -> None:
        for url in (
            "http://localhost.attacker.example",
            "http://127.0.0.1.attacker.example",
            "http://project.example",
            "https://user:password@project.example",
            "https://project.example/supabase",
            "https://project.example?token=secret",
        ):
            with self.subTest(url=url), self.assertRaises(ValueError):
                self._load(SUPABASE_URL=url)

    def test_image_and_lease_limits_cannot_be_raised_above_policy(self) -> None:
        with self.assertRaises(ValueError):
            self._load(TRY_ON_MAX_IMAGE_BYTES=str(MAX_IMAGE_BYTES + 1))
        with self.assertRaises(ValueError):
            self._load(TRY_ON_MAX_IMAGE_PIXELS=str(MAX_IMAGE_PIXELS + 1))
        with self.assertRaises(ValueError):
            self._load(WORKER_LEASE_SECONDS="30")
        with self.assertRaises(ValueError):
            self._load(WORKER_LEASE_SECONDS="601")
        with self.assertRaises(ValueError):
            self._load(WORKER_MAX_ATTEMPTS="6")


if __name__ == "__main__":
    unittest.main()
