# Administrator bug fix report

Updated 2026-12-04. This report describes the code and live checks completed for the administrator data and API problems. The pasted brief referred to screenshots, but its attachment contained text only; no image files were available for visual comparison.

## Root causes and corrections

| Symptom | Evidence and cause | Correction |
| --- | --- | --- |
| Admin pages showed zero verified emails and zero active accounts | Live HBase had five users: five active after applying the established default for missing legacy status cells, and two with `account:email_verified=true`. The current backend returned those values. A stale Flask process on Web's default port 5000 lacked the new admin routes and was serving an older code version. | Replaced the stale process with the current backend. Both port 5000 (local Web) and port 5001 (phone build) now return 200 for HBase health and 401 for protected admin routes without a token. The live current summary route returns 5 total, 5 active, 2 email verified. No account record was changed. |
| Email status could diverge when HBase exposes multiple cell versions | The old `decode_cells` relied on array order, so a previous value could overwrite a newer one if Stargate returned multiple versions. This was a code risk, not the cause observed in the five current rows. | Select the highest cell timestamp per qualifier. A regression test checks newest-version selection. |
| Listings, Activity, and Health showed `Instance of 'AuthException'` | The stale server returned HTTP 404 for all three routes. The UI rendered `snapshot.error.toString()`. The admin page also started every request immediately, so an error from a section that was not yet visible could go unhandled. | Replaced stale server processes, made the admin page load the selected section, attached error handlers before the page builds, and show readable messages with Retry or Sign in actions. HTTP 401, 403, 404, server failure, and network failure have distinct client messages. Authorization remains enforced. |
| Registration chart said no dated records | Four legacy user rows have no `account:created_at` cell; the newer admin row has a valid ISO timestamp. | New registrations continue to store an ISO UTC timestamp. The summary validates timestamp strings, groups valid dates by month, and reports undated legacy accounts separately. No date was invented or backfilled. |

## Data path

The existing OTP redemption writes `app_users` qualifiers `account:email_verified` and `account:email_verified_at`. Regular profile reads, administrator lists and details, and dashboard aggregates now use the same account record. The admin list response includes the verification timestamp. Missing legacy email status means unverified; an unrecognized stored value is represented as unknown instead of being silently marked unverified. Identity approval remains a separate `account:verification_status` field.

The backend normalizes account status consistently: missing legacy `account:account_status` means active, explicit `active` and `suspended` are recognized, and an unrecognized value is unknown and cannot authenticate. The registered-user total includes administrators; role counts reconcile with that total.

## Files and verification

Backend corrections are in `backend/app.py` with regression coverage in `backend/test_admin_management.py`. Client error handling and parsing are in `lib/features/auth/services/auth_service.dart`; admin loading and readable error states are in `lib/features/admin/screens/admin_page.dart`. Profile unknown-state wording is in `lib/features/dashboard/screens/account_page.dart`.

All 51 backend tests and 33 Flutter tests passed. Dart analysis found no issues. Web and Android debug builds succeeded. Live read-only HBase inspection and a current-code summary route check confirmed 5 total accounts, 5 active, 0 suspended, 2 email verified, and 4 without a reliable registration date. No physical Android device or live browser acceptance session was available. The installed old APK or a browser tab with old assets must be refreshed or replaced to show these changes.

## Remaining limits

No secure document review, persistent notifications, announcements, category management, or CSV/PDF export was added by this bug-fix pass. A physical phone and a real browser session still need an end-to-end sign-in and visual review. The phone test APK targets `http://192.168.1.16:5001`; access from other networks still needs a hosted HTTPS backend or VPN.
