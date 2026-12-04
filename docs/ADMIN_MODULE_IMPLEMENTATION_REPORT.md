# CocoMart administrator implementation report

Updated 2026-12-03. This report describes code and checks performed in this repository; it does not imply a physical-phone or live-browser acceptance test.

## Initial condition

The project already had Flutter login, role routing, a single scrolling administrator page, HBase-backed user/listing/report APIs, administrator-only role and account-status endpoints, a text-based identity review, complaint decisions, and Gmail six-digit email verification. The administrator page had basic counts and lacked an audit trail, listing moderation, account action reasons, user filters, and dedicated phone navigation. Android had an optional separate offline dataset. The latest requested default is the shared Flask/HBase backend on Android and Web; the offline build remains optional.

The local HBase instance had `app_users` (`account` family), `app_listings` (`data`), `app_reports` (`data`), `app_email_otps` (`data`), and `app_email_rate_limits` (`data`). Aggregate inspection found four users, no listings, no reports, and one administrator account; no account details or credentials were copied into this report. `app_admin_audit` did not exist and was created with a `data` family by the idempotent migration script. The updated HBase health check returned 200.

## Implemented

- **Authentication and profile:** Role routing remains in Flutter. Public registration still accepts only farmer, buyer, and hauler. `create_admin.py --email` provisions an administrator without a hardcoded email or password. Password changes require the current password and a new strong password, rotate the session version, and invalidate prior tokens. A profile name editor was added. Existing Gmail OTP routes remain intact.
- **Dashboard:** The backend computes user roles, email and identity verification totals, account status, listing status, report status, registration month, and report category counts from actual records. The Flutter dashboard shows summary cards, role distribution bars, and attention links.
- **Users:** Backend filters cover search, role, account status, identity status, and email verification. The UI provides search and filters, a detail dialog with related listing/report counts, role changes among public roles, and reason-required suspension/reactivation. The user detail response excludes password hashes and tokens.
- **Identity review:** Pending and under-review queues support approval, rejection, correction request, and revocation of approved status. Email verification remains a separate field and does not approve identity.
- **Marketplace moderation:** Administrators can list all product, demand, and hauling records, view report counts, and deactivate or restore a listing with a reason. A moderated listing is hidden from other ordinary users while its owner can still see it. Administrators cannot edit an owner's price through the ordinary listing endpoint.
- **Reports and activity:** Complaint decisions retain private notes. Administrator role, account, verification, moderation, and report actions write append-only HBase audit rows. Only admins can read the activity endpoint. The app shows recent activity in More. Report categories now include purchasing requirements, location, suspicious activity, and general feedback.
- **Adaptive UI:** Phone layouts use a five-destination bottom bar. Desktop layouts use a grouped collapsible sidebar. The theme controller supplies light and dark colors, with preferences saved on Web and Android. The existing location map is linked from More and the desktop marketplace group.
- **System health:** An admin-only endpoint checks the required HBase table schemas and reports API state, email configuration state, and check time. The More section displays these results without revealing configuration values.

## Data and security

The added HBase table is `app_admin_audit` with the `data` family. New account cells `created_at` and `session_version` use defaults for old rows; no existing table was dropped or rewritten. Audit rows store action, actor, target, reason, timestamp, and result, with no passwords, OTPs, or tokens. The Flask API checks the administrator role on every admin route. Tokens expire after one hour; changing a password rotates the session version. The local HBase audit write and its associated management write are separate operations, so they are not atomic across tables.

## Accuracy and interface follow-up (2026-12-04)

The previous Web process on port 5000 was serving older code and returned 404 for Listings, Activity, and Health. It was replaced with the updated backend, while the phone-facing backend on port 5001 was refreshed. Current protected routes return 401 without a token and HBase health returns 200 on both ports. Live current-code totals are 5 registered users, 5 active accounts, 2 email-verified accounts, and 4 undated legacy accounts; no HBase account rows were changed.

The backend now selects the newest timestamped HBase cell version, normalizes account status, includes email verification timestamps in the administrator list, validates registration months, and separates undated records. The Flutter administrator interface now uses a grouped collapsible desktop sidebar, full-width sortable/paginated user table, mobile user cards and details, dedicated marketplace/activity/health pages, actual-count donut and bar charts, and readable API failure states. Requests load when their section opens; Retry reloads that section. See `ADMIN_BUG_FIX_REPORT.md` and `ADMIN_DATA_ACCURACY_REPORT.md` for evidence and remaining limits.

## Limits and remaining work

Secure document uploads/review, announcements, a stored notification center, category management, CSV/PDF export, deep analytics and date filtering, account location fields, paginated HBase scans, and secure persisted Android login sessions are not implemented. Audit listing uses a full scan suitable for a small demonstration dataset. No physical Android device was connected. Remote use requires a reachable HTTPS Flask deployment; an APK alone cannot carry the shared HBase database. A verified badge indicates an administrator decision based on submitted text, not independent identity proof.
