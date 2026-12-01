# Google Play Readiness

Generated: 2026-11-13

## Technical Checklist

| Requirement | Finding | Status |
|---|---|---|
| Application ID | `com.dolabi.app` | Recorded |
| Version | `1.0.0`, code `1` | Recorded; increment before submission |
| Target API | 36; compile SDK 37; min SDK 24 | Meets the current new-app/update target floor |
| AAB | Builds and signature verifies | Not submission-ready: debug/self-signed certificate |
| Signing | Android Debug certificate | BLOCKED: owner-controlled Play upload/release signing required |
| Permissions | CAMERA, coarse/fine location, notifications, storage read/write, READ_PHONE_STATE, INTERNET, VIBRATE | Review necessity, purpose, SDK-specific behavior, and Play declarations; remove unjustified permissions |
| Privacy policy | No owner-approved public privacy-policy URL was confirmed | BLOCKED for submission; publish and verify a policy consistent with actual data handling |
| Data Safety | Must be completed by the publisher from verified data practices | Product-owner/legal confirmation required |
| Account deletion | App has account creation; no in-app account deletion was found, and no web request resource was supplied or confirmed | BLOCKED; implement both paths and complete Play Data deletion questions |
| App access/test accounts | No Play Console app access instructions or test account prepared | NOT VERIFIED |
| App icon/screenshots | No Play listing asset package reviewed in this task | NOT VERIFIED |
| Content rating | No Play Console questionnaire completed | NOT VERIFIED |
| Play Console setup | No Console access or submission performed | NOT VERIFIED |

Google Play's current policy says new apps and updates must target Android 16/API 36 or higher starting August 31, 2026; this candidate targets API 36. Existing apps have a separate availability requirement. Source: [Target API level requirements](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en). Account-creation apps must provide an in-app account deletion path and a web resource for deletion requests: [Account deletion requirements](https://support.google.com/googleplay/android-developer/answer/13327111?hl=en).

## Permission Review

The merged Release manifest includes INTERNET, CAMERA, coarse/fine location, POST_NOTIFICATIONS, VIBRATE, WRITE/READ_EXTERNAL_STORAGE, and READ_PHONE_STATE. Some permissions may be plugin-merged. Before submission, map each to a user-facing feature, remove any that are not needed, and complete any applicable Play Console permission declarations. Do not assert location, image retention, or analytics practices in the Data Safety form without product-owner confirmation.

## Data Safety Questions for Product Owner

Confirm, with current deployed behavior and provider agreements:

- Account identifiers/email, profile name, gender, city, and style preferences.
- Wardrobe item descriptions, notes, and garment photos.
- Optional profile/person photo used for virtual try-on.
- Coarse/fine location use and whether it leaves the device.
- Storage providers, signed URL access, retention, deletion, and backups.
- Try-On image sharing with Replicate, processing purpose, and deletion/retention policy.
- Data linked to account, encryption in transit/at rest, and sharing with service providers.
- Account deletion scope and completion timing.

This report does not make legal declarations or infer that data is not collected.
