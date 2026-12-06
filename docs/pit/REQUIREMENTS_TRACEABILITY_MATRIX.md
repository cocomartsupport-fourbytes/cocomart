# CocoMart PIT requirements traceability matrix

Assessment: 5 December 2026. **Implementation status** describes code present; **test evidence** describes what was actually exercised. "Completed" does not imply a physical phone test. Android and desktop statuses below refer to implementation availability. `P` means Partially Implemented, `C` means Completed. No requirement is marked Not Applicable.

| Requirement ID | Official requirement | CocoMart implementation / problem addressed | Related files or APIs and HBase structures | Android status | Desktop status | Test evidence | Test status | Implementation status | Remaining action |
|---|---|---|---|---|---|---|---|---|---|
| FLUTTER-01 | Flutter and Dart | Shared Flutter frontend | `lib/main.dart`, `pubspec.yaml` | C | C | `flutter analyze`, `flutter test` | Passed | Completed | None |
| FLUTTER-02 | Android compatibility | Android configuration and APK | `android/`, APK | P | C | APK build; physical four-role run untested | Partially Tested | Partially Implemented | Test on phone in all roles |
| FLUTTER-03 | Responsive UI | Width-aware dashboard/admin layouts | `dashboard_view.dart`, `admin_page.dart` | P | P | Web build; no tablet layout capture | Partially Tested | Partially Implemented | Test phone, tablet and desktop widths |
| FLUTTER-04 | Appropriate navigation | Role routes, mobile navigation, desktop sidebar | `lib/main.dart`, dashboard/admin screens | P | P | Route code reviewed; full manual flow untested | Partially Tested | Partially Implemented | Test back navigation and all destinations |
| FLUTTER-05 | Consistent design | Central themes, green branding and icon | `lib/core/theme/`, `assets/icon/` | C | C | Analyze/build | Partially Tested | Completed | Capture visual evidence |
| FLUTTER-06 | Clear feedback | Form errors, loading, empty and retry states | Auth and marketplace screens | P | P | Existing widget tests; new screens not visually tested | Partially Tested | Partially Implemented | Usability pass on devices |
| FLUTTER-07 | Relevant features | Marketplace, prices, hauling, map, security/admin | `lib/features/` | C | C | Source review, builds | Partially Tested | Completed | Verify user workflows |
| FLUTTER-08 | Stability and performance | Timeouts and guarded errors | `auth_service.dart`, Flask API | P | P | Unit tests/builds; no profiling | Partially Tested | Partially Implemented | Profile long sessions and large datasets |
| FUNCTION-01 | User registration | Strong password and Gmail code before row creation | `/api/register`, `/api/register/verify`, `app_email_otps` | C | C | Backend registration tests passed | Partially Tested | Completed | Confirm live SMTP on target phone |
| FUNCTION-02 | User login | Signed one-hour token and account checks | `/api/login`, `/api/me`, `app_users` | C | C | Backend auth tests passed | Partially Tested | Completed | Manual remote sign-in |
| FUNCTION-03 | User dashboard | Role dashboard and actual admin counts | `/api/admin/summary`, dashboard/admin screens | P | P | Summary tests passed; visual roles untested | Partially Tested | Partially Implemented | Manual role and zero-state review |
| FUNCTION-04 | User profile | Name, email status, password, verification and reports | `/api/me`, `/api/account/password`, `account_page.dart` | P | P | Backend profile/password tests | Partially Tested | Partially Implemented | Add controlled contact/location fields if required |
| FUNCTION-05 | Data management CRUD | Listing create/read/update/delete with ownership | `/api/listings`, `app_listings` | C | C | Backend listing tests passed | Partially Tested | Completed | Manual device flow |
| FUNCTION-06 | Search and filtering | Listing search and admin filters | `live_listings_page.dart`, `admin_page.dart` | P | P | Code review; large set untested | Partially Tested | Partially Implemented | Test all filters and pagination |
| FUNCTION-07 | Notifications | HBase in-app notifications and read state | `/api/notifications`, `app_notifications` | P | P | Three backend tests; UI untested | Partially Tested | Partially Implemented | Add more event types and delivery/retry monitoring |
| FUNCTION-08 | Reports | User complaints, security concerns, admin analytics | `/api/reports`, `/api/security/incidents`, `/api/admin/summary` | P | P | Backend report tests passed | Partially Tested | Partially Implemented | Add date range and export if needed |
| FUNCTION-09 | Logout | API invalidates token version; local token cleared | `/api/logout`, `auth_service.dart` | C | C | Password reset/logout backend test | Partially Tested | Completed | Manual back-navigation test |
| DATABASE-01 | Appropriate database | Apache HBase via Flask REST | `backend/app.py`, HBase Stargate | C | C | HBase REST version 2.5.15 observed | Passed | Completed | Monitor suitability as records grow |
| DATABASE-02 | Proper structure | Seven app tables with `account`/`data` columns | `app_users`, `app_listings`, `app_reports`, OTP/rate/audit/notifications | P | P | Schema and table list observed | Partially Tested | Partially Implemented | Formalize announcement and document data if introduced |
| DATABASE-03 | Relationships/references | Email/listing/report references checked in API | `owner_email`, `reporter_email`, `listing_id` | P | P | Report/listing tests | Partially Tested | Partially Implemented | Add cross-row recovery rules and orphan checks |
| DATABASE-04 | Data validation | Server validates auth, listings, report values | Flask validators, form validators | P | P | Backend validation tests | Partially Tested | Partially Implemented | Test all coordinate/unit edge cases and uploads if added |
| DATABASE-05 | Duplicate/incomplete prevention | Unique email, OTP CAS and UI loading guards | `/api/register`, OTP tables | P | P | Registration/replay tests | Partially Tested | Partially Implemented | Add request idempotency for listing/report submits |
| DATABASE-06 | Database error handling | Typed DB errors and friendly API response | `DatabaseUnavailable`, 503 handler | C | C | Error-path tests and source review | Partially Tested | Completed | Manual outage simulation |
| DATABASE-07 | Data consistency | HBase authoritative status and summary counts | `/api/admin/summary`, `app_users` | P | P | Summary tests; no cross-device live run | Partially Tested | Partially Implemented | Validate Android/Web simultaneous updates |
| DATABASE-08 | Backup and recovery | Native snapshots and isolated clone verification | `scripts/backup_hbase.ps1`, seven tables | P | P | Seven snapshots and clone on 5 Dec 2026 | Partially Tested | Partially Implemented | Export off-host and schedule/retain securely |
| SECURITY-01 | Authentication before protected access | API token checks and protected routes | `authenticated_user`, `lib/main.dart` | C | C | Unauthenticated notification/admin tests | Passed | Completed | Manual route test |
| SECURITY-02 | User identity verification | Email OTP and separate administrator review | OTP/verification endpoints, `app_users` | P | P | OTP tests passed | Partially Tested | Partially Implemented | Secure evidence/document process if added |
| SECURITY-03 | Role-based access | Server checks farmer/buyer/hauler/admin | Listing/admin endpoints | C | C | Admin/listing role tests | Passed | Completed | Manual all-role review |
| SECURITY-04 | Unauthorized account access | Owner checks and restricted API fields | Listing/report/notification endpoints | P | P | Cross-user notification test | Partially Tested | Partially Implemented | Broader object ID tampering tests |
| SECURITY-05 | Secure credential change/recovery | Current password and purpose-separated reset OTP | `/api/account/password`, `/api/password-reset/*` | C | C | Reset expiry/replay/invalidation tests | Passed | Completed | Live SMTP reset confirmation |
| SECURITY-06 | Confidentiality | Password hashes, secret env, redacted API fields | `backend/.env`, `app_users`, `app_email_otps` | P | P | Source review; no storage audit | Partially Tested | Partially Implemented | Protect exported backups and device storage |
| SECURITY-07 | Unauthorized/accidental modification | Ownership, admin checks, validation, audit | Listing/admin endpoints | P | P | Backend role/ownership tests | Partially Tested | Partially Implemented | Add CAS to all contested row updates |
| SECURITY-08 | Least privilege | Role UI/API and minimal profile/listing responses | `authenticated_user`, `safe_user` | P | P | Admin forbidden tests | Partially Tested | Partially Implemented | Review administrator data access scope |
| SECURITY-09 | Secure submission/storage/transmission | Tailscale HTTPS, hashes, HMAC OTP, validation | Tailscale Serve, Flask, HBase | P | P | Host HTTPS health observed previously | Partially Tested | Partially Implemented | Confirm phone HTTPS; off-host storage protection |
| SECURITY-10 | Session termination | Server session version rotated on logout | `/api/logout`, `auth_service.dart` | C | C | Old-token invalidation test passed | Passed | Completed | Manual browser back check |
| SECURITY-11 | Activity recording | Login/password/admin events to audit HBase | `app_admin_audit`, `/api/admin/activity` | P | P | Login/audit code and tests | Partially Tested | Partially Implemented | Cover denied admin actions and OTP abuse |
| SECURITY-12 | Suspicious activity monitoring | Admin center shows events, incidents and five failed sign-ins/hour review cue | `admin_page.dart`, audit/report tables | P | P | Build only; rule not manually tested | Untested | Partially Implemented | Test rule and cover OTP/admin patterns |
| SECURITY-13 | Common threat safeguards | Auth, rate limits, validation, CORS, headers | Flask API, OTP rate table | P | P | Backend security tests, header code | Partially Tested | Partially Implemented | Review uploads, XSS and threat model |
| SECURITY-14 | Updates/maintenance | Dependency manifests and documented checks | `requirements.txt`, `pubspec.lock` | P | P | `pip-audit` clean; `flutter pub outdated` lists updates | Partially Tested | Partially Implemented | Review and test updates regularly |
| SECURITY-15 | Secure understandable errors | Friendly errors and no API tracebacks | Flask error handler, `auth_service.dart` | C | C | Error tests/source review | Partially Tested | Completed | Manual outage/error review |
| SECURITY-16 | Regular backups | Manual timestamped snapshot procedure | `scripts/backup_hbase.ps1` | P | P | Snapshot manifest verified | Partially Tested | Partially Implemented | Schedule and copy off-host |
| SECURITY-17 | Data recovery | Isolated clone from snapshot | HBase `clone_snapshot`, recovery script | P | P | Clone and synthetic row read passed | Partially Tested | Partially Implemented | Test off-host restore |
| SECURITY-18 | Security incident reporting | Profile form and admin security queue | `/api/security/incidents`, `app_reports` | P | P | Backend submission test passed | Partially Tested | Partially Implemented | Add category/evidence and response workflow |
| SECURITY-19 | Security/privacy responsibilities | In-app notice and acknowledgement | `privacy_page.dart`, `register_page.dart` | P | P | Build only; policy approval pending | Partially Tested | Partially Implemented | Team/legal review and retention policy |
| SECURITY-20 | Access adjustment/revocation | Suspension, role changes and token version rotation | Admin account endpoints, `app_users` | P | P | Status/role tests passed | Partially Tested | Partially Implemented | Protect last usable admin and test live revocation |

## Count

The 45 entries contain **14 Completed** and **31 Partially Implemented** requirements. Separately, the listed test scenarios have **6 Passed**, **38 Partially Tested**, and **1 Untested** results. A "Passed" scenario is narrower than full user acceptance. Automated tests, builds, isolated HBase clone and host checks do not establish full Android or desktop user acceptance.

## December profile, registration, and notification evidence

The Flutter/Dart frontend audit and new screen ownership are documented in [FLUTTER_DART_TECHNOLOGY_COMPLIANCE.md](FLUTTER_DART_TECHNOLOGY_COMPLIANCE.md). Shared notification header, editable profile, public profile privacy, and five-step registration are implemented in `lib/features/`; server authorization and HBase persistence are in `backend/app.py`. Existing status codes retain their original assessment scope; physical Android and instructor review remain separate evidence.

## GPS and nearby implementation evidence (5 December 2026)

`backend/app.py` now owns authenticated marketplace-location updates, public-coordinate sanitization, Haversine nearby search, and administrator location review. Flutter owns foreground GPS permission handling, interactive map/picker, filters, and directions. See `docs/GPS_LOCATION_IMPLEMENTATION_REPORT.md` and `docs/LOCATION_MAPPING_TESTING_REPORT.md`. Automated checks do not establish physical GPS behavior; retain partial status for device/browser acceptance.

The 5 December UI follow-up adds the retained desktop sidebar, compact map-first layouts, search picker, explicit Search This Area, real result cards, and actionable empty state. Read-only HBase counts found no shared pins or eligible active listings. Backend role, status, and location privacy checks remain unchanged except an additional guard that excludes an exact saved pickup description from approximate listing results. Automated widget and API tests passed; physical device/browser mapping remains partially tested. See `docs/MAPPING_UI_UX_REDESIGN_REPORT.md`.
# Social authentication addendum — 6 December 2026

| Requirement | Implementation evidence | Current status |
| --- | --- | --- |
| Google and Facebook sign-in | `lib/features/auth/widgets/social_auth_options.dart`, `backend/app.py` token validation and session endpoints | Implemented in code; developer apps absent; no live provider test |
| First-time social registration | Signed onboarding token, profile/privacy dialog, role validation, email OTP when needed | Automated backend and Flutter tests pass; live provider test pending |
| Provider identity uniqueness | `app_users` provider-subject index rows with HBase compare-and-put | Automated conflict test passes; cross-process live load test pending |
| Existing-account linking | Authenticated password proof, provider token verification, administrator exclusion | Automated backend tests pass; live provider test pending |
| Connected methods and unlinking | `/api/me/auth-methods`, `/api/me/social-unlink`, Account Security UI | Implemented; social-only final method cannot be removed |

