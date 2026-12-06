# Security testing report

Automated backend suite: 78 passed. Flutter widget suite: 35 passed. The table records the specific scenario verified for each mandatory item; "Partially Tested" means other required scenarios remain. No unrun test is marked passed.

| Test ID | Security requirement | Test scenario | Expected result | Actual result | Evidence | Status |
|---|---|---|---|---|---|---|
| S01 | SECURITY-01 | GET notifications without token | 401 | 401 | `backend/test_notifications.py` | Passed |
| S02 | SECURITY-02 | Expired/replayed email code | Rejected | Rejected in OTP tests | `backend/test_registration_email.py`, `test_email_verification.py` | Partially Tested |
| S03 | SECURITY-03 | Nonadmin admin API | 403 | 403 | `backend/test_reports.py`, `test_admin.py` | Passed |
| S04 | SECURITY-04 | Read another user's notification | 404, no write | 404, no write | `backend/test_notifications.py` | Partially Tested |
| S05 | SECURITY-05 | Reset expiry/replay and old token | Rejected | Rejected | `backend/test_password_reset.py` | Passed |
| S06 | SECURITY-06 | Check secret storage and API fields | No cleartext secrets | Code review only | `backend/app.py`, ignored `.env` | Partially Tested |
| S07 | SECURITY-07 | Nonowner/admin mutation checks | Denied | Existing backend tests passed | `test_listings.py`, `test_admin_management.py` | Partially Tested |
| S08 | SECURITY-08 | Farmer accesses admin resolution | 403 | 403 | `backend/test_reports.py` | Partially Tested |
| S09 | SECURITY-09 | Remote HTTPS host health | 200 over tailnet | Host 200 on final build | `curl` to private `/api/health/hbase` | Partially Tested |
| S10 | SECURITY-10 | Reuse token after logout | 401 | 401 | `backend/test_password_reset.py` | Passed |
| S11 | SECURITY-11 | Sign-in/admin event audit | Stored without secrets | Event code exercised; live log review pending | `backend/app.py`, audit table | Partially Tested |
| S12 | SECURITY-12 | Open security center and simulate five failed sign-ins/hour | Review cue visible | Code added; scenario not executed | `admin_page.dart` | Untested |
| S13 | SECURITY-13 | Rate limit/validation/CORS/header checks | Malformed request denied | Selected backend tests passed; no pen test | Auth/OTP suites | Partially Tested |
| S14 | SECURITY-14 | Python vulnerability audit and Flutter outdated check | Findings reviewed | `pip-audit`: no known vulnerabilities; `flutter pub outdated`: older packages listed | Tool output, 5 Dec 2026 | Partially Tested |
| S15 | SECURITY-15 | Database failure response | Friendly 503 | Error handler covered by tests/source review | `backend/app.py` | Partially Tested |
| S16 | SECURITY-16 | Snapshot all seven app tables | HBase lists each | Seven listed, manifest saved | `scripts/.runtime/backups/snapshot_20261205071551.json` | Partially Tested |
| S17 | SECURITY-17 | Clone notification snapshot and synthetic row | Isolated table and marker exist | Notification clone exists; synthetic cloned row matches `marker_20261205072812` | Backup and recovery test script outputs | Partially Tested |
| S18 | SECURITY-18 | Submit incident | Pending admin report | 201 and pending record | `backend/test_notifications.py` | Partially Tested |
| S19 | SECURITY-19 | Submit signup without notice acknowledgment | Blocked | Widget test passed | `test/auth_validation_test.dart` | Partially Tested |
| S20 | SECURITY-20 | Suspend/role change invalidates token | Old access denied | Unit tests passed for status/version | `backend/test_admin_management.py` | Partially Tested |

Physical Android, live SMTP, actual suspicious activity thresholds, backup export and full disaster recovery require further verification. A clean advisory scan is not proof that dependencies contain no vulnerabilities.

## Additional profile tests

`backend/test_profiles.py` checks profile write limits, public contact privacy, and image validation/re-encoding. Existing notification tests cover recipient separation. Current suite and build evidence is in `docs/TESTING_REPORT.md`; untested manual items are not upgraded.
