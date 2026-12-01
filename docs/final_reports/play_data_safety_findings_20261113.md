# Play Data Safety Findings

Date: 2026-11-13

No Data Safety declarations were submitted or guessed. Product owner/legal must confirm the complete deployed behavior, provider contracts, and retention for account email/ID, profile fields, wardrobe metadata and photos, person photos, location/weather, notifications, Supabase storage, Replicate processing, signed URL access, backups, and deletion timing.

The current Try-On disclosure says user images are sent to cloud/Replicate after consent and files are not automatically deleted. Verify this against actual deployment and define retention before making Play declarations.

Account creation is available. Google Play requires both an in-app account deletion path and a web resource for deletion requests: https://support.google.com/googleplay/android-developer/answer/13327111?hl=en. No in-app path was found in source; no public web resource was supplied or confirmed.
