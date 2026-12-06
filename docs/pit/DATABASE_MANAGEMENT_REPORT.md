# Database management

The observed host uses **Apache HBase 2.5.15** through the HBase REST/Stargate endpoint configured by `HBASE_REST_URL`. Flutter uses Flask only. The seven `app_` tables listed below were observed; `app_notifications` was added during this PIT pass. The unrelated `students` table was left untouched.

| Table | Row key | Family and representative qualifiers | Use |
|---|---|---|---|
| `app_users` | SHA-256 of normalized email | `account:name`, `email`, `password_hash`, `role`, `email_verified`, `verification_status`, `account_status`, `session_version` | Accounts and verification |
| `app_listings` | UUID hex | `data:type`, `owner_email`, `title`, `status`, `price`, `quantity`, coordinates | Farmer products, demands and hauling |
| `app_reports` | UUID hex | `data:reporter_email`, `listing_id`, `category`, `description`, `status`, `admin_note` | Complaints and security incidents |
| `app_email_otps` | Purpose plus email hash | OTP digest, nonce, expiry, attempts, state, revision | Registration, email confirmation and reset |
| `app_email_rate_limits` | Purpose/subject hash | Counters and window | Persistent OTP send/verify limits |
| `app_admin_audit` | UTC timestamp plus UUID | `data:actor_email`, `action`, `target_id`, `timestamp`, `result` | Administrative and selected security history |
| `app_notifications` | UUID hex | `data:recipient_email`, `title`, `message`, `category`, `created_at`, `read` | In-app notifications |

HBase cells are strings encoded in the REST JSON format. `owner_email`, `reporter_email` and `listing_id` are logical references, checked by Flask rather than foreign keys. Passwords are hashed, never returned; user rows are filtered before API responses. Registration checks duplicate email and uses conditional OTP writes to prevent replay. Backend validation covers role, status, password, report length, numeric listing values and coordinates. Listing/report submits do not yet use idempotency keys. Cross-row transactions, automatic orphan repair and large-scale pagination are still absent.

`DatabaseUnavailable` produces a controlled 503 response. The UI provides retry or friendly errors. Account and listing state is read from HBase for the admin summary; there is no separate status database. Native HBase snapshots and the isolated clone test are documented in [BACKUP_AND_RECOVERY_GUIDE.md](BACKUP_AND_RECOVERY_GUIDE.md). The snapshot copy is on the same host, so off-host protection remains necessary.
