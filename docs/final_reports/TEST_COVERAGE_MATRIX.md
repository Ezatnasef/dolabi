# Test Coverage Matrix

## Automated and build checks

| Area | Verification | Status | Evidence / limitation |
|---|---|---|---|
| SQLite account isolation | Distinct guest, account A, and account B databases; restart/reopen persistence for items, outfits, and profile; UUID validation | PASS | Included in the full serial Flutter suite |
| Recommendation history | Guest/account history separation, repeat policy, feedback and rating validation | PASS | Included in the full serial Flutter suite |
| Paid Try-On safety | Service reports unavailable and rejects generation by default | PASS | No provider request was made |
| Existing feature/unit/widget tests | `flutter test --no-pub --concurrency=1` | PASS, 108 tests | Exit code 0; `14_REGRESSION_STABILITY/flutter_test_full_serial.txt` |
| Focused SQLite tests | `flutter test --no-pub test/unit/sqlite_repository_test.dart` | PASS, 5 tests | Exit code 0 |
| Focused recommendation history tests | `flutter test --no-pub test/unit/recommendation_history_test.dart` | PASS, 4 tests | Exit code 0 |
| Focused AI readiness tests | `flutter test --no-pub test/unit/ai_service_readiness_test.dart` | PASS, 3 tests | Exit code 0 |
| Static analysis | `flutter analyze` | PASS, no issues on the completed run | Final evidence capture was still running when reports were prepared |
| Dart formatting | `dart format --output=none --set-exit-if-changed` over edited Dart files | PASS | Exit code 0 |
| Localization generation | `flutter gen-l10n` | PASS | Exit code 0 |
| Release APK | `flutter build apk --release --no-pub` | PASS | Unsigned by design; fresh artifact archived |
| Release AAB | `flutter build appbundle --release --no-pub` | PASS | Unsigned by design; fresh artifact archived |
| Release model packaging | Inspect APK and AAB archives for TFLite model and labels | PASS for packaging only | Does not establish on-device Release inference |
| Final merged Android permissions | Inspect manifest after merger-removal rules | PASS for reviewed permission list | CAMERA, location, notifications, INTERNET and plugin VIBRATE remain |

## Required runtime and external-system verification

| Journey / boundary | Status | Evidence gap |
|---|---|---|
| Two disposable Supabase accounts on one Android install | BLOCKED | No authorized staging project/credentials; ADB emulator remained `offline` |
| Guest ↔ authenticated account switching on Android | BLOCKED | No installable/connected Android device during this run |
| Supabase RLS isolation for database/storage | UNVERIFIED | Source migrations were inspected; deployed policies were not queried |
| Offline synchronization, durable outbox, conflict/retry behavior | UNVERIFIED | No durable synchronization queue was established or tested |
| Secure account deletion and backend cleanup | NOT IMPLEMENTED | No trusted deletion endpoint/process or disposable staging account available |
| Public Google Play account deletion URL | NOT LIVE | No owner-controlled domain/hosting access was provided |
| Real IDM-VTON inference | BLOCKED | Paid inference is disabled and was not authorized |
| Release APK install and device critical journey | BLOCKED | API 35 emulator was ADB-offline; no device journey is claimed |
| Classifier inference on Release Android | UNVERIFIED | Asset presence is confirmed; inference on the final Release binary was not run |
| Arabic/English UI runtime, RTL and permissions | PARTIAL / UNVERIFIED | Existing widget tests ran; no final Android device inspection |
| Crash/ANR/performance lifecycle testing | UNVERIFIED | No final connected device or session available |
| Store/privacy declarations and legal review | OWNER APPROVAL REQUIRED | No legal/product-owner declarations were invented |

The 108-test pass is automated repository evidence, not proof of staging security, account-switch device behavior, paid inference, or release readiness.

