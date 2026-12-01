# See It On You / Virtual Try-On Runtime QA

Generated: 2026-11-13  
Safety: no production service was contacted, no Replicate prediction was created, and no paid inference was attempted.

## Inspected Request Flow

1. The Try-On screen requires a profile/person photo and a selected wardrobe item; its disclosure states photos leave the device and explains the Replicate sharing/retention implications.
2. `ReplicateTryOnService` uploads the person photo and first selected garment to the private `wardrobe-media` bucket under the current user's ID.
3. It creates signed image URLs with a 3,600-second validity and invokes the `virtual-try-on` Supabase Edge Function with person URL, garment URL, and a category/color description.
4. The Edge Function calls Replicate model `cuuupid/idm-vton`, polls prediction status up to 60 times with a 2-second delay, and returns the output URL.
5. The Flutter service accepts a string output or the first element of an output list; the screen handles result display/save/share.

Relevant source: [ReplicateTryOnService](../../dolabi_app/lib/core/services/replicate_try_on_service.dart), [Edge Function](../../dolabi_app/supabase/functions/virtual-try-on/index.ts), [Try-On screen](../../dolabi_app/lib/features/try_on/presentation/try_on_screen.dart).

## Status by Boundary

| Boundary | Status | Evidence / limitation |
|---|---|---|
| UI entry and disclosure | PASS | Release candidate screen and disclosure screenshots in this folder |
| Person image selection | NOT VERIFIED | No person photo was selected; selection was stopped at the consent/explanation state |
| Garment selection | NOT VERIFIED | No garment was selected for inference |
| Upload and signed URL creation | NOT VERIFIED | No request was submitted |
| Edge Function invocation | NOT VERIFIED | No request was submitted; no local Deno/Supabase CLI or staging deployment |
| Replicate request/status | BLOCKED | Real request could incur charges; explicit paid-inference approval is absent |
| Real inference/output delivery | BLOCKED | No prediction was created; there is no real output image |
| Result rendering on device | NOT VERIFIED | No real or mocked result was presented |
| Unauthorized-user isolation | BLOCKED | No disposable two-user Supabase project; deployed JWT verification could not be inspected |
| Upload/result cleanup | NOT VERIFIED | Current disclosure says uploaded files are not automatically deleted |
| Unconfigured-service guard | PASS | Existing `ai_service_readiness_test.dart` asserts an unconfigured Try-On path does not upload or return a fake result |

The exact no-request record is [release_tryon_no_submission_final_20261113.txt](../04_SEE_IT_ON_YOU_QA/release_tryon_no_submission_final_20261113.txt). This is explicitly **not** evidence of successful inference. No architecture or model was changed.

## Security and Privacy Notes

- The Edge Function code does not explicitly validate a user identity; effective access control depends on the deployed Supabase gateway's JWT verification setting, which was not available.
- CORS allows `*`; assess whether this is acceptable for the deployed function in conjunction with authentication and request authorization.
- The Replicate API token is read from the Edge Function environment; no token value was emitted in the audit.
- Person and garment images are uploaded to private storage, but application flow does not automatically delete Try-On uploads. Confirm retention/deletion policy before release.

## Required to Complete

- Disposable non-production Supabase project with migrations, RLS, bucket policies, and Edge Function deployed.
- Test account(s) and disposable images.
- Confirm Edge gateway JWT enforcement and storage access.
- Explicit approval for any billable Replicate inference, or a verified non-billable test path.

