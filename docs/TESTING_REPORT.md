# Testing report

| Test ID | Module | Test Scenario | Expected Result | Actual Result | Status |
| --- | --- | --- | --- | --- | --- |
| T01 | Backend | Registration roles, hashing, login limit, suspension | Correct access and status | Expected responses in unit tests | Passed |
| T02 | Backend | Listing create/update/delete ownership | Owner allowed; others denied | Expected responses in unit tests | Passed |
| T03 | Backend | Numeric fields, negotiable rate, cleared optional fields | Validated and persisted values | Validation tests passed; HBase mocked | Passed |
| T04 | Backend | Paired coordinates and privacy rounding | Reject incomplete; store two decimals | Expected validation results | Passed |
| T05 | Backend | Verification submission, approval, rejection | Admin-only decisions and reason | Expected responses in unit tests | Passed |
| T06 | Backend | Report creation, decision, private notes | Valid listing and admin-only review | Expected responses in unit tests | Passed |
| T07 | Flutter | Navigation, form validation, role visibility | Correct widgets and actions | Widget tests passed | Passed |
| T08 | Flutter | Listing search, report dialog, price summary | Correct filtered UI and payload | Widget tests passed | Passed |
| T09 | Flutter | Map pins, manual distance, phone layout | Marker and straight-line result | Widget tests passed | Passed |
| T10 | Flutter | Admin review dialogs and theme toggle | Validated action and brightness | Widget tests passed | Passed |
| T11 | Static analysis | `flutter analyze --no-pub` | No issues | No issues found | Passed |
| T12 | Build | `flutter build web --no-pub` | Web bundle built | Built `build/web` | Passed |
| T13 | HBase | Create/edit/delete, restart persistence | Records persist | HBase health responded locally; persistence was not retested | Untested |
| T14 | Browser | Clickthrough with running Flask/HBase and external map tiles | All flows render and persist | No end-to-end browser walkthrough was run | Untested |
| T15 | Mapping | Browser tile loading and attribution link | Tiles visible and link opens | Build and widget tests only | Untested |

Prior audit commands (2026-12-02): 27 backend tests passed with a test-only `FLASK_SECRET_KEY`; 20 Flutter tests passed; Flutter analysis and web build passed. Backend tests mock HBase. Responsive checks covered selected phone and desktop sizes, not every device. No actual account or listing was created in the user's HBase instance.

## Premium redesign verification — 2026-12-02

| Check | Result | Limit |
| --- | --- | --- |
| flutter analyze --no-pub | Passed, no issues | Static analysis only |
| flutter test --no-pub | Passed, 20 tests | Widget tests use controlled API responses |
| flutter build web --no-pub | Passed, release bundle in build/web | Build does not prove browser rendering |
| Backend unittest discovery | Passed, 27 tests | HBase is mocked in tests |
| Dashboard data test | Passed: owned active count and recent product, demand, hauling items | No real HBase record created by this test |
| Existing role, form, map, admin, and theme tests | Passed after updating assertions for the new layout | Browser clickthrough and cross-session theme persistence not rerun |

Widget tests cover selected phone and desktop widths, not every viewport or browser. External map tile loading and full visual contrast review were not verified in a browser during this update.

## Email verification verification — 2026-12-03

| Check | Result | Limit |
| --- | --- | --- |
| Backend unittest discovery | 37 passed | SMTP delivery mocked |
| Flutter widget suite | 23 passed | API responses mocked |
| Flutter analysis | No issues | Static check |
| Flutter web build | Succeeded | Browser delivery untested |
| Live HBase OTP CAS probe | Initial put and consume succeeded; stale revision rejected; probe row removed | Temporary row only |
| Live HBase rate row probe | Conditional put succeeded; probe row removed | No sustained traffic test |
| SMTP delivery | Not run | Local backend/.env has no SMTP credentials or OTP_HMAC_SECRET |

Tests covered wrong and expired codes, resend and previous-code invalidation, five failed attempts, consumed-code reuse, account binding, unauthorized access, SMTP failure handling, persistent rate-counter logic, older account defaults, and light/dark mobile dialog behavior. Real Gmail inbox delivery, cross-session browser status, multi-worker concurrency stress, email changes, and full desktop browser visual review remain untested.

## Password visibility check — 2026-12-03

The new widget test confirms both sign-in and registration passwords start obscured, can be revealed and hidden, and retain typed text. The full Flutter suite now has 24 passing tests; Flutter analysis and the web release build pass.

## Sign-in keyboard check — 2026-12-03

The password field uses the Done action. A widget test checks that an invalid form shows validation, physical Enter submits a valid sign-in once, a second submit during the pending request does not duplicate it, and Enter does not toggle password visibility. The full Flutter suite passed with 25 tests; `flutter analyze --no-pub` found no issues; `flutter build web --no-pub` succeeded. A live browser and backend sign-in was not performed for this keyboard change.

## Gmail SMTP configuration and live request — 2026-12-03

| Check | Result | Limit |
| --- | --- | --- |
| Existing `.env`, Gmail host/port, secret lengths, sender format | Passed; no values printed or changed | Gmail App Password validity checked separately |
| Gmail connection, STARTTLS, authentication | Passed against Gmail | Does not prove inbox delivery |
| Ubuntu HBase master, REST, OTP/rate table schemas | Passed; TTLs 300/86400 | Read-only check, no data migration |
| Flask and HBase health after process restart | HTTP 200 / 200 | Local development instance |
| Authorized account registration and login | HTTP 201 / 200 | Generated password retained only in ignored local file |
| Real application OTP request | HTTP 202; authorized recipient supplied newest received code | One authorized inbox and account |
| Immediate duplicate request | HTTP 429 with `retry_after` | One live cooldown observation |
| Unauthorized request | HTTP 401 | Live API check |
| Backend unit suite | 39 passed | HBase and SMTP mocked in unit tests |
| Flutter widget suite, analysis, web build | 26 passed; no issues; built | Browser visual check pending |

Wrong/expired codes, resend invalidation, five attempts, SMTP failures, and cross-account rejection are covered by backend unit tests; authentication and network failure paths now have distinct safe-error tests. Live incorrect-code rejection (400), expired-code rejection (410), resend acceptance (202), duplicate cooldown (429), received-code redemption (200), consumed-code rejection (409), and verified status after a fresh login passed. Maximum attempts and previous-code invalidation remain unit-tested only; the Profile UI was not exercised in a live browser. The first live request returned 503 because Flask had not reloaded `.env`; restarting the existing process resolved it.

## Administrator bug-fix regression (2026-12-04)

51 Flask tests and 33 Flutter tests passed. Dart analysis found no issues; Flutter Web and shared-backend Android debug builds succeeded. Read-only live HBase and route checks found 5 users, 5 active accounts, 2 verified emails, 4 undated legacy accounts, 0 listings, and 0 complaints. Both backend ports returned 200 for HBase health and 401 for protected admin routes without authentication. No physical Android device or live browser sign-in was tested. See ADMIN_TESTING_REPORT.md.

## Tailscale preparation — 2026-12-04

The single-origin Web/API route passed a backend test; the local Waitress API/HBase endpoint and Web root returned HTTP 200. Tailscale Serve/HTTPS was enabled. Through `https://katrinabaculi.tail3c2206.ts.net` from the host, `/`, `/admin`, `/flutter_bootstrap.js`, and `/api/health/hbase` returned HTTP 200; anonymous `/api/admin/users` returned HTTP 401. No separate-device or mobile-data request was tested. See [REMOTE_ACCESS_IMPLEMENTATION_REPORT.md](REMOTE_ACCESS_IMPLEMENTATION_REPORT.md).

## December 2026 extension

Profile unit tests verify permitted fields, public privacy, and image validation. The baseline was 66 backend and 34 Flutter tests. Current suites pass 78 backend and 35 Flutter tests. Flutter analysis and Web/Android builds pass. No physical Android test is claimed.

## Location mapping regression evidence

`backend/test_locations.py` and the registration tests verify coordinates, sharing, ownership, active-record filters, and Haversine behavior with in-memory fictional points. The full backend suite passes 78 tests; the Flutter suite passes 35 widget/service tests and `flutter analyze` reports no issues. Physical GPS, browser permission, map tile delivery, and external directions need manual testing. See `LOCATION_MAPPING_TESTING_REPORT.md`.
