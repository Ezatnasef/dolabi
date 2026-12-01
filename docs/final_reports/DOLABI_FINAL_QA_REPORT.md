# Dolabi Final QA Report

| Area | Status | Evidence |
|---|---|---|
| Flutter analyze | PASS | No issues in reorganized app |
| Flutter tests | PASS | 160 passed, 1 skipped |
| SQLite/outbox | PASS | Local reopen, migration, account isolation, coalescing |
| Supabase staging | BLOCKED | No staging project or credentials |
| Human recommendation review | BLOCKED | 42 rows; labels remain blank |
| CatVTON | EXTERNAL LIMITATION | Manual Kaggle fallback verified historically; no always-on free API |
| Android build | PASS locally | Release and debug build paths exist |
| APK install/launch | NOT TESTED | No isolated emulator run in this pass |
| Root reorganization | PASS | Root contains only .git/.github/.vscode plus approved directories |
| Dataset classification audit | PASS | 3409 valid prepared images; 0 corrupt; 0 exact duplicates |
| Official source split | PASS | 3068 train / 341 validation / 372 test; 3781 valid total |
| Near-duplicate audit | NOT TESTED | Hamming threshold candidates require manual/quarantine review |
