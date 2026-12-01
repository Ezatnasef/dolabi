# Play Permissions Review

Date: 2026-11-13

Merged manifest permissions:

- INTERNET — app networking.
- CAMERA — potentially used for image capture; verify active user-facing path.
- ACCESS_COARSE_LOCATION / ACCESS_FINE_LOCATION — potentially used for weather; confirm precision and runtime request behavior.
- POST_NOTIFICATIONS / VIBRATE — reminders/notifications; verify opt-in and behavior.
- READ_EXTERNAL_STORAGE / WRITE_EXTERNAL_STORAGE — plugin-merged legacy storage access; assess SDK-specific need and minimize.
- READ_PHONE_STATE — plugin-merged; no justified user-facing use was established in this audit.
- `com.dolabi.app.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` — merged app permission.

Do not submit until each permission has a current code-path justification and applicable Play Console declaration. Remove unnecessary permissions after a targeted code/manifest review.

Evidence: [packaged merged manifest](../02_RELEASE_READINESS_AUDIT/packaged_manifest_permissions_20261113.txt).
