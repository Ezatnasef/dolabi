# Core User Journey Coverage Audit

Date: 2026-11-13  
Automation: 21 Flutter test files; full suite 104 passed. Widget/unit tests are not runtime evidence.

| Journey family | Existing automated coverage | Runtime status |
|---|---|---|
| Auth: register/sign-in/reset/logout | Auth screen widget test and auth service code | NOT VERIFIED against Supabase |
| Wardrobe CRUD | Closet screen, repository, SQLite repository tests | Add/edit/delete exercised on API 35 QA; see runtime report |
| PNG/JPEG and image replacement | Image storage, photo preview, repository tests | PASS for PNG save, JPEG replacement, full process restart |
| Outfit create/save/delete | Repository and saved-outfit widget tests | PASS for QA outfit; garment deletion preserved outfit |
| Recommendations/history/rating | Recommender, candidate, impression, history tests | NOT VERIFIED on device |
| Planned outfits/reminders | Repository/UI code only | NOT VERIFIED on device |
| Profile/settings | Profile widget test and repository tests | NOT VERIFIED on device |
| Arabic/English/RTL | Localization sources/generated code and widget coverage | NOT VERIFIED on device |

Individual test sources include `test/widget/auth_screen_test.dart`, `closet_screen_test.dart`, `saved_outfit_crud_test.dart`, `profile_screen_test.dart`, and unit tests for repositories, image storage/preview, recommendation history, and Try-On readiness.

