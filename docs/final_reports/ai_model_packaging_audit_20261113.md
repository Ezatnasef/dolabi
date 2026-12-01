# AI and Model Packaging Audit

Date: 2026-11-13

- Release APK includes `assets/models/dolabi_clothing_classifier.tflite` (1,112,936 bytes).
- Previous baseline evidence confirmed classifier output shape `[1, 6]`; the preserved fix runs inference with the actual output tensor shape before flattening.
- Candidate classifier runtime inference: NOT VERIFIED. Release diagnostics did not record an inference output.
- Try-On uses Flutter -> private Supabase Storage uploads -> 3,600-second signed URLs -> `virtual-try-on` Edge Function -> Replicate `cuuupid/idm-vton` -> prediction polling (up to 60 attempts at two seconds each) -> output URL.
- No Try-On request or paid inference was made. Uploaded Try-On files are not automatically deleted according to the current disclosure.

Evidence: [candidate APK metadata](../06_RELEASE_CANDIDATE/release_artifacts_metadata_20261113.txt), [classifier QA log](../01_ANDROID_RUNTIME_QA/release_classifier_log_20261113.txt), [Try-On runtime report](../08_FINAL_REPORTS/SEE_IT_ON_YOU_RUNTIME_QA.md).

