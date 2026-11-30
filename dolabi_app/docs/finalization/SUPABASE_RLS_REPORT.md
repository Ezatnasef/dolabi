# Supabase and RLS Verification Report

Generated: 2026-11-14  
Static migration review: **PASS**.  
Live Supabase verification: **BLOCKED**.

## Static evidence

`supabase/migrations/20261105173000_wardrobe_sync.sql` enables RLS for:

- `profiles`, with `id = auth.uid()`;
- `clothing_items`, `outfits`, and `planned_outfits`, with
  `user_id = auth.uid()`;
- `outfit_items`, constrained through the owning outfit and clothing item;
- the private `wardrobe-media` bucket, with object paths under the current
  authenticated user's first path segment.

`supabase/migrations/20261106210000_recommendation_history.sql` enables RLS
on `recommendation_history` and requires `user_id = auth.uid()`.

The `delete-account` Edge Function obtains the user by validating the bearer
token through Supabase Auth, requires a recent `iat`, lists only the user's
storage prefix, removes those files, and then deletes that Auth user through a
server-side service-role key. The key is read from the Edge Function
environment; it is not embedded in Flutter source.

The old `virtual-try-on` Edge Function returns HTTP 410. No inference provider
or service-role key is configured in the Flutter client.

## Verification matrix

| Check | Status | Evidence / limitation |
|---|---|---|
| Table RLS policies present in migrations | PASS | Static SQL inspection only. |
| Storage bucket private and UID-path scoped | PASS | Static SQL inspection only. |
| Recommendation history RLS | PASS | Static SQL inspection only. |
| Delete function validates caller before admin deletion | PASS | Static source review; not deployed or invoked. |
| Effective live RLS / schema state | BLOCKED | No confirmed non-production project and no live request made. |
| Cross-user identifier manipulation | BLOCKED | Requires two staging users and deployed policy tests. |
| Auth, refresh, reset, logout, session persistence | BLOCKED | Requires disposable project/accounts and test inbox. |
| Upload/download, signed URL scope and expiry | BLOCKED | No Storage integration test executed. |
| Remote deletion and orphan cleanup | BLOCKED | Edge Function deployment and Storage state are unverified. |

## Required authorized staging actions

1. Supply a disposable Supabase staging project, test accounts, and test inbox.
2. Apply the migrations to staging only.
3. Verify `auth.uid()` enforcement with two accounts, including Storage object
   paths and recommendation history.
4. Deploy and test `delete-account` in staging; confirm all owned Storage files,
   table rows, and the Auth account are removed after the exact expected flow.
5. Exercise synchronization failure and recovery without production data.

No migrations were deployed and no live service was contacted for this report.
