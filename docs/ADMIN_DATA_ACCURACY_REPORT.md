# Administrator data accuracy report

Updated 2026-12-04. No existing account or verification record was modified for this report.

| Measure | Source and rule | Live result at inspection |
| --- | --- | --- |
| Registered users | Valid `app_users` rows with `account:email`; includes administrator accounts | 5 |
| Role totals | `account:role`, with the existing legacy fallback for a missing role | 2 farmers, 1 buyer, 0 haulers, 2 administrators; sum 5 |
| Active accounts | `account:account_status=active`; missing legacy qualifier defaults to active, matching login behavior | 5 |
| Suspended accounts | Explicit `account:account_status=suspended` | 0 |
| Email verified | `account:email_verified=true`, written by OTP redemption | 2 |
| Email verification date | `account:email_verified_at`; included in admin list and detail | Present for both verified rows inspected |
| Dated registrations | Valid ISO timestamp in `account:created_at` | 1 |
| Undated legacy accounts | Missing or invalid `account:created_at` | 4 |

`app_users` uses the `account` column family. OTP challenge and rate-limit tables are separate and do not act as the durable verified flag. The application reads the newest timestamped version when a qualifier appears more than once. For an unrecognized verification value, the API returns an unknown state rather than treating it as verified or unverified. Email ownership, identity approval, and account access are distinct fields.

The `/api/admin/summary` route scans actual `app_users`, `app_listings`, and `app_reports` records. Counts are computed in Flask; the Flutter dashboard displays the returned values. If the request fails, the UI shows an error rather than a zero. Registration groups use validated timestamp values; historical records without a trustworthy creation date remain undated. Role counts include administrators and reconcile with the total user count. The summary also reports unknown email and account status counts when they exist.

The old server on port 5000 produced the observed discrepancy. After it was replaced, a read-only current-code route check returned 5 total, 5 active, 2 email verified, and 4 undated accounts. Both server ports now expose the protected admin routes. Unit tests cover HBase value parsing, legacy account defaults, newest cell versions, profile/list/detail agreement, role reconciliation, and summary totals. Android and Web use the same Flask/HBase data when built in the shared online mode; a physical cross-platform sign-in comparison has not yet been performed.
