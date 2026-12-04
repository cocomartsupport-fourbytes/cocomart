# CocoMart administrator API

All routes are under `/api`. Administrator routes require `Authorization: Bearer <token>` from `/api/login` for an active HBase account whose role is `admin`. Missing/expired tokens return 401; non-admin callers return 403. The backend, not Flutter navigation, enforces this. Do not put a real token in project files.

| Method | Path | Purpose | Input and output | HBase use |
| --- | --- | --- | --- | --- |
| POST | `/login` | Sign in, including admin role routing | `{email,password}` → `{token,user}` | Read `app_users`; rejects suspended accounts |
| GET | `/me` | Current profile | Name, email, role, separate verification states | Read `app_users` |
| PATCH | `/me` | Update display name | `{name}` → `{name}` | Update `app_users` |
| POST | `/account/password` | Change password and revoke old sessions | `{current_password,new_password}` → new token | Update password hash and session version in `app_users` |
| GET | `/admin/summary` | Actual dashboard counts and distributions | Totals, roles, months, statuses, categories | Scan users, listings, reports |
| GET | `/admin/users` | Filtered account list | Optional `q`, `role`, `account_status`, `verification_status`, `email_verified` | Scan `app_users`; never return password hashes |
| GET | `/admin/users/<email>` | Account detail with related records | Sanitized user, listings, related reports | Read user; scan listings/reports |
| PATCH | `/admin/users/role` | Change a public role | `{email,role}`; cannot grant admin | Update `app_users`; append audit |
| PATCH | `/admin/users/status` | Suspend/reactivate | `{email,status,reason}`; reason 5–500 characters | Update `app_users`; append audit |
| GET | `/admin/verifications` | Pending/under-review queue | `{requests:[...]}` | Scan `app_users` |
| PATCH | `/admin/verifications/<email>` | Review identity/business claim | `{decision,reason}`; supported decisions: `under_review`, `verified`, `rejected`, `needs_correction`, `revoked` | Update `app_users`; append audit |
| GET | `/admin/listings` | All marketplace listings for moderation | Optional `type=product|demand|hauling` | Scan listings and reports |
| PATCH | `/admin/listings/<id>/moderation` | Deactivate or restore | `{action,reason}` with 5–500 character reason | Update listing moderation cells; append audit |
| GET | `/admin/reports` | Submitted complaints | `{reports:[...]}` including private admin fields | Scan `app_reports` |
| PATCH | `/admin/reports/<id>` | Review, resolve, dismiss | `{status,note}`; note 5–1000 characters | Update `app_reports`; append audit |
| GET | `/admin/activity` | Recent audit events | Optional `limit=1..500`; default 100 | Scan `app_admin_audit` |
| GET | `/admin/health` | Admin-only dependency status | API, HBase, email configuration, check time; no secrets | Check required HBase schemas |
| GET | `/health/hbase` | Dependency check | `{status:"ok"}` or 503 | Read schemas of all required tables |

Example status change with fictional data:

```json
{"email":"sample-farmer@example.com","status":"suspended","reason":"Repeated misleading listings"}
```

Example successful response: `{"email":"sample-farmer@example.com","account_status":"suspended"}`. The matching audit row contains action, actor, target, reason, timestamp, and result. It does not contain a password, token, OTP, or private document.

Existing `/email-verification/request`, `/email-verification/resend`, and `/email-verification/verify` routes remain separate from administrator identity approval. Ordinary users may still register and log in before redeeming the Gmail code. HBase scans in several reporting endpoints are intended for a small demonstration dataset; pagination and indexed aggregates remain future work. Management writes and audit writes are in different HBase tables and are not transactional together.

The current summary response also includes `registered_users_include_admins=true`, `undated_accounts`, `unknown_email_status`, and `unknown_account_status`. The administrator user list includes `email_verified_at`. Unrecognized stored email status is returned as JSON null, distinct from false; a missing legacy flag remains false. Protected routes return 401 for a missing session and 403 for a non-administrator.
