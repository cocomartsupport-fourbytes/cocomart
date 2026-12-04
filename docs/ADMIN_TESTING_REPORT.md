# Administrator testing report

Updated 2026-12-04. All 51 Flask tests and 33 Flutter tests passed. Dart analysis found no issues. Flutter Web and the shared-backend Android debug APK built successfully. Mocked tests do not prove live end-to-end persistence.

| Test ID | Platform | Module | Test Scenario | Expected Result | Actual Result | Status |
| --- | --- | --- | --- | --- | --- | --- |
| A01 | Flask unit | Authentication | Invalid/weak new password and old-token revocation | Reject weak password; revoke old token | New password test passed | Passed |
| A02 | Flask unit | Authorization | Ordinary account calls admin route | HTTP 403 | Admin tests passed | Passed |
| A03 | Flask unit | Users | Suspension without reason and with reason | Reject missing reason; save reasoned action | Management test passed with mocks | Passed |
| A04 | Flask unit | Moderation | Ordinary user moderates; admin deactivates | Reject ordinary user; hide deactivated listing | Management test passed with mocks | Passed |
| A05 | Flask unit | Dashboard | Counts from supplied records | Accurate totals/months | Aggregate test passed | Passed |
| A06 | Flask unit | Audit | Store action without credentials | Action metadata only | Mocked HBase payload test passed | Passed |
| A07 | Local HBase | Schema | Check required audit table family | `app_admin_audit:data` exists | Idempotent migration created table; health check 200 | Passed |
| A08 | Local HBase | Aggregates | Count existing users/listings/reports | Actual database counts | Five users, zero listings, zero reports; read-only check | Passed |
| A09 | Flutter widget | Admin page | Navigate users/verification/reports and perform mocked decisions | Working controls | Widget tests passed after navigation update | Passed |
| A10 | Flutter widget | Phone layout | Bottom navigation at 390-pixel width | No overflow and sections reachable | Phone layout test and full suite passed | Passed |
| A10a | Flask unit and LAN | System health | Admin access and dependency status | Restrict details; use live HBase status | Admin-only route test passed; LAN HBase health 200 | Passed |
| A11 | Android device | End-to-end | Install APK, log in, manage records | Shared backend changes visible | Debug APK built for `http://192.168.1.16:5001`; updated Flask health check 200 via LAN; no device connected | Untested |
| A12 | Desktop browser | End-to-end | Login and manage real HBase records | Changes saved and visible | No live browser run | Untested |
| A13 | Flask unit and live HBase | Email and account accuracy | Verified flag, timestamp, legacy defaults, role totals | Profile, list, detail, and summary agree | Tests passed; live summary 5 total, 5 active, 2 verified, 4 undated | Passed |
| A14 | Flutter widget | Desktop layout | Full-width table and collapsible sidebar at 1440 pixels | Table and navigation work without overflow | Targeted and full suite passed | Passed |
| A15 | Flutter widget | API failure | Admin section fails, then Retry succeeds | Readable error and honest empty state | Targeted and full suite passed | Passed |
| A16 | Android build | Theme preference bridge | Compile Kotlin preference channel and shared Flutter code | Debug APK builds | Build passed; persistence on a physical phone not exercised | Partially tested |

Do not use personal account information in screenshots. Tests that mock HBase and authentication prove route behavior only. The local schema and aggregate checks are real read-only HBase operations; they did not create or edit account records.
