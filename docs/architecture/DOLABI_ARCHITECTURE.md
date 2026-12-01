# Dolabi Architecture

## Application

`application/dolabi_app` contains the complete Flutter app, with Riverpod,
GoRouter, SQLite, SharedPreferences, generated localization, and
Supabase integration.

## Offline synchronization

Native account databases contain an `offline_sync_outbox` table. Failed remote
writes are persisted locally and retried later. SharedPreferences is a Web
fallback and cache/mapping store, not the native durable queue.

## AI

`ai/models/production` contains the authoritative TFLite model.
`ai/experiments` is reserved for research candidates and must not be treated
as production. CatVTON inputs and output evidence are under `ai/catvton`.

## Backend

`backend/supabase` contains migrations, RLS source, Storage source, and Edge
Functions. `backend/python_workers/catvton_worker` contains an isolated worker
scaffold that is not live-deployed.
