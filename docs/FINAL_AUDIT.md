# CocoMart final audit — 2026-12-02

## Evidence and scope

Inspected all routed Flutter pages, backend endpoints, role checks, project dependencies, test files, and the 11 existing documentation files. Ran 27 Flask unit tests, 18 Flutter tests, `flutter analyze --no-pub`, and `flutter build web --no-pub`; all passed after corrections. These tests use mocked users or listing responses. Stargate at `127.0.0.1:8080` was unreachable, so real persistence and a browser clickthrough could not be verified. A passing web build is not a production readiness claim.

## Page and control inventory

| Page | Controls audited | Result | Remaining test limit |
| --- | --- | --- | --- |
| Login | Email/password validation, sign-in, registration link | Forms and navigation widget-tested; backend hashing, suspension, role and login limit tested | Real HBase sign-in untested |
| Registration | Name/email/password/role fields, submit/back | Backend role and hash tests pass; form source reviewed | Browser registration untested |
| Farmer/buyer home | Sidebar, bottom navigation, hero and quick actions, theme, logout | Phone/desktop layout and navigation widget-tested; sidebar overflow fixed | Full browser role clickthrough untested |
| Product marketplace | Search, unit filter, refresh, post/edit/remove/report | Live-response search and owner controls tested; backend CRUD/ownership tested | HBase persistence and photo upload absent |
| Buyer demands | Shared listing editor, statuses and search | Backend validation and role checks tested | Dedicated browser test and expiration absent |
| Hauling services | Capacity, rate basis, negotiable rate, status | Negotiable validation tested | Dedicated browser test absent |
| Prices and earnings | Product/unit/area filters, listed-price summary, two opportunity estimate | Compatible-unit summary widget-tested; numeric source reviewed | Calculator interaction and live prices not browser-tested |
| Nearby map | Role filter, coordinates, nearby search, zoom, pins, licence link | Coordinate/phone/marker/distance tests pass; web build passes | External tile loading and link opening not browser-tested |
| Profile | Verification request, report statuses, theme, logout | Dialog source reviewed; backend workflow tested | Full browser profile flow untested; profile editing absent |
| Administrator | Refresh, approval/rejection, report decisions, role/status controls, theme/logout | Review dialog validation widget-tested; backend authorization tested | Real records, exports and audit logs untested/absent |

## Corrections made during this audit

- Removed unreachable bundled sample listings and old marketplace widgets/tests.
- Fixed desktop sidebar and dropdown overflows, a map state error, and text controller disposal during dialog closing.
- Added client validation to report and verification dialogs; improved dark-mode auth forms.
- Cleared optional price and sack-weight cells when edited; allowed empty rates when negotiable.
- Added rounded approximate coordinates, a map, manual nearby sorting, marker details, distance labels, and OpenStreetMap attribution.
- Added process-local login/registration attempt limits, minimum non-placeholder secret length, request-size JSON errors, and verification reset on role changes.

## Remaining risks and omissions

- **External services:** HBase and Flask were not running; runtime database writes, reads, restarts, and migrations are untested. The web map needs internet and an available OpenStreetMap tile service.
- **Security:** Tokens cannot be revoked before their one-hour expiry; process-local rate limits and registration locking do not protect multi-process deployment. No admin audit log or secure verification document storage exists.
- **Data quality:** Verification is text-only. Map coordinates and area names are user supplied and may be inaccurate. Sack-to-kg comparison is intentionally unavailable without a reliable weight.
- **Functionality:** No product images, profile editing, demand expiration, report evidence uploads, CSV/PDF export, detailed analytics, device geolocation, road routes, or mobile native map assurance. Payments and automatic booking remain outside project scope.
- **Scale:** HBase reads use full table scans and have no pagination. This is suitable only for a small demonstration dataset.

## Demonstration gate

Before a panel demonstration, create the HBase tables in `SETUP_GUIDE.md`, start Stargate and Flask, register one account for each public role, and verify create/edit/remove and report/verification flows in a browser. Use consented public area-center coordinates and real test accounts. Capture the screenshots suggested in `WEEKLY_ACCOMPLISHMENT_REPORT.md`. Do not display sensitive account or report notes publicly.

## Subsequent UI redesign and service update (2026-12-02)

The earlier 18-test count and unreachable Stargate statement above describe the prior audit run. HBase health later returned OK after the local master and required tables were started. The premium UI update then passed 27 backend tests, 20 Flutter tests, Flutter analysis, and a release web build. It added live home summaries and recent sections, a shared branded header, and a bundled coconut hero image. Actual account login, create/edit/delete persistence, and full browser visual review were not rerun. See the five updated UI and testing reports for current scope and limitations.
