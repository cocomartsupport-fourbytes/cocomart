# CocoMart email verification implementation report

Date: 2026-12-03

## Purpose and workflow

Email verification confirms control of the inbox. It is separate from administrator review of identity or business activity. New online registrations receive a six-digit code before the account is created. The pending registration is stored in the short-lived HBase OTP table; only a correct, unexpired code creates a verified account. Existing unverified accounts can still use Profile > Account security to confirm their email. Logging in again reads the status from HBase.

## Technology and configuration

The existing Flask backend uses Python's standard `smtplib`, `ssl`, and `email.message.EmailMessage` libraries. It sends through Gmail SMTP with STARTTLS on port 587. No Python dependency was added. Flutter Web receives only status, timing, and safe errors; it never receives SMTP credentials, the OTP HMAC secret, or a generated OTP.

Configure `backend/.env` locally from `backend/.env.example`:

```dotenv
SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_USER=your-dedicated-cocomart@gmail.com
SMTP_PASS=your-16-character-google-app-password
SMTP_FROM_NAME=CocoMart
SMTP_FROM_EMAIL=your-dedicated-cocomart@gmail.com
OTP_HMAC_SECRET=your-separate-random-secret-of-at-least-32-characters
```

Use a dedicated Gmail account, enable Google 2-Step Verification, then create an App Password if Google offers that option. Put the App Password in `SMTP_PASS` without spaces. Generate a separate HMAC secret with `python -c "import secrets; print(secrets.token_urlsafe(48))"`. Keep `backend/.env` local; `.gitignore` already excludes every `.env` file. Restart Flask after changing the file. App Password availability depends on Google account settings. Google documents [App Password requirements](https://support.google.com/mail/answer/185833?hl=en) and [SMTP port 587 with STARTTLS](https://developers.google.com/workspace/gmail/imap/imap-smtp).

At initial implementation, the local `.env` did not contain SMTP settings or `OTP_HMAC_SECRET`. They are now present, and the restarted Flask process uses them. See the 2026-12-03 live configuration update below for current delivery results.

## HBase schema and migration

Existing `app_users` uses the `account` family. A new online registration writes no user row until the emailed code is redeemed, then writes `account:email_verified=true` and a UTC ISO timestamp. Older rows without those cells read as unverified; no destructive migration is required. Successful Profile verification of an existing account writes the same status and timestamp.

Temporary code state is stored in `app_email_otps` with a `data` family and 300-second TTL. It contains a keyed HMAC digest, nonce, bound email, issue/expiry time, attempt count, state, and compare-and-put revision. The six-digit code itself is never stored. Rate counters live in `app_email_rate_limits` with a `data` family and 86,400-second TTL. Row keys for rates are HMAC-derived, so raw IP addresses are not stored. The application checks expiry even before HBase TTL cleanup. On success, expiration, fifth failed attempt, or failed delivery, it clears the digest.

The two tables and their TTL settings were created and confirmed in the local HBase instance on 2026-12-03. **No HBase command remains for that local instance.** On another instance, run these commands in HBase shell only if the tables do not already exist:

```ruby
create 'app_email_otps', {NAME => 'data', TTL => 300}
create 'app_email_rate_limits', {NAME => 'data', TTL => 86400}
describe 'app_email_otps'
describe 'app_email_rate_limits'
```

If `app_email_otps` already exists with a longer TTL, use `alter 'app_email_otps', {NAME => 'data', TTL => 300}`. Do not recreate or drop existing user, listing, or report tables. HBase REST's [conditional put](https://hbase.apache.org/docs/external-apis/) compares the revision cell and atomically writes the next state; the local instance rejected stale updates in a temporary-row probe.

## Backend endpoints

All four endpoints require a valid bearer token and use the email from that token's current HBase account:

| Method | Endpoint | Result |
| --- | --- | --- |
| GET | `/api/email-verification/status` | Email status, verified date, separate identity status |
| POST | `/api/email-verification/request` | Issue and send a new code; HTTP 202 on SMTP acceptance |
| POST | `/api/email-verification/resend` | Same action after cooldown |
| POST | `/api/email-verification/verify` | Accept `{"code":"123456"}` and consume matching code |

`/api/login` and `/api/me` also return `email_verified` and `email_verified_at`. A 202 means the SMTP server accepted the message; it does not prove inbox delivery. Errors cover bad/expired/used codes, cooldown, excessive attempts, SMTP failure, missing configuration, unavailable HBase, and unauthenticated requests without revealing secrets.

## Security measures

- `secrets.randbelow` generates a random six-digit code. HMAC-SHA256 binds it to the account row key, registered email, and per-code nonce; comparison uses `hmac.compare_digest`.
- Each code lasts five minutes, allows five incorrect attempts, and is consumed once. A new issue replaces the previous digest. HBase conditional puts prevent concurrent stale updates from reusing or overcounting a code.
- The backend enforces a 60-second resend cooldown, 10 sends per account per day, 30 sends per IP per hour, 30 verify requests per account per hour, and 100 verify requests per IP per hour. Rate counters are stored in HBase and shared by Flask workers. Deployment behind a reverse proxy must configure a trustworthy client IP; the app deliberately does not trust arbitrary `X-Forwarded-For` headers.
- SMTP uses TLS, authenticated login, HTML and plain-text alternatives, and safe server errors. The backend never logs or returns the OTP. HTTPS is required for a deployed browser/API connection.
- Email verification does not change role, administrator verification status, or marketplace verified badges. There is currently no account email-change endpoint. A future email-change implementation must reset `account:email_verified` and `account:email_verified_at`, invalidate the old OTP row, and require a new code for the new address.

## UI and modified files

Profile now has a themed Account security card with the registered address, amber unverified or green verified indicator, and verified date. Its responsive dialog masks the recipient, focuses a six-digit input, accepts paste, shows loading and safe errors, and disables resend during a 60-second countdown. Identity or business verification remains in a separate section. Light and dark mode widget tests cover the dialog.

Modified: `backend/app.py`, `backend/.env.example`, `backend/test_email_verification.py`, `lib/features/auth/services/auth_service.dart`, `lib/features/dashboard/screens/account_page.dart`, new `lib/features/dashboard/widgets/email_verification_dialog.dart`, `test/email_verification_test.dart`, and the documentation files listed below.

## Testing and limitations

All 37 backend tests and 23 Flutter widget tests passed; Flutter analysis found no issues, and the web release build succeeded. Backend tests cover mocked SMTP acceptance and failure, successful and incorrect code use, expiration, resend invalidation, cooldown, five-attempt blocking, rate-limit counters, unauthenticated access, older account defaults, and cross-account rejection. A real local HBase probe confirmed atomic compare-and-put on OTP and rate rows and removed both temporary rows. Flutter widget tests cover light and dark mobile dialogs and the separate Profile statuses. The complete results are also recorded in `TESTING_REPORT.md`.

The authorized recipient received the Gmail message, and the newest code was redeemed successfully against the live backend. Multi-worker load testing, a full browser walkthrough, and an email-change flow were not performed. The current system's login session is still memory-only in Flutter Web; refreshing the browser requires login again, after which HBase status is returned.

## Manual test after configuration

1. Start HBase and REST; confirm both new tables with `describe`, and check `http://127.0.0.1:5000/api/health/hbase` after starting Flask.
2. Sign in as a farmer, buyer, or hauler. Open Profile > Account security and press **Verify Email Address**.
3. Check the dedicated account's sent mail and the user's inbox. Enter the received code within five minutes. Confirm **Email Verified** and its date.
4. Log out and back in. Confirm the status persists, and that administrator identity verification remains unchanged.
5. Request a code for a separate unverified test account; verify cooldown, wrong-code limits, expiration, resend, and previous-code invalidation without sharing codes in logs or screenshots.

## Live Gmail configuration update — 2026-12-03

The ignored `backend/.env` already contained a non-placeholder Flask secret, a separate OTP HMAC secret of at least 32 characters, and matching Gmail sender/login addresses. No secret was overwritten or printed. `SMTP_HOST=smtp.gmail.com` and `SMTP_PORT=587` were confirmed. A direct Gmail connection, STARTTLS handshake, and SMTP authentication passed. The existing Flask process had been started before SMTP configuration was loaded, so the first application request returned the safe configuration 503. Restarting only that Flask process resolved it; both backend and HBase health returned 200.

An authorized farmer test account was registered and logged in. The real `/api/email-verification/request` call returned 202 after SMTP acceptance, an immediate duplicate returned 429 with `retry_after`, and status remained unverified until the newest delivered code was redeemed. The recipient confirmed receipt by supplying that code locally. The account password is stored only in the Git-ignored `backend/.email_test_account` file for local test login. The code is never recorded in this report. The received code verified successfully; a fresh login and status request confirmed the verified flag persisted.

HBase in Ubuntu had an HMaster and RESTServer. Read-only schema checks confirmed existing `app_email_otps` (`data`, TTL 300) and `app_email_rate_limits` (`data`, TTL 86400); no tables or rows were recreated or deleted. The Windows Flask process can reach the configured HBase REST URL. Backend tests now total 39, including separate safe-error tests for SMTP authentication and network failures. All 26 Flutter widget tests, analysis, and the web build passed. Profile now uses a green-gradient verification action, and the dialog animates its sending indicator and message changes. Live browser rendering and multi-worker stress remain unverified. API checks confirmed inbox-code redemption, one-time use, and persistence after a fresh login.

Current modified files: `.gitignore`, `backend/test_email_verification.py`, `test/email_verification_test.dart`, `lib/features/dashboard/screens/account_page.dart`, `lib/features/dashboard/widgets/email_verification_dialog.dart`, and the seven updated docs. `backend/.env` was inspected and preserved.

## Screenshot recommendations

- Account security before verification — “Registered email and separate unverified status.”
- OTP dialog on desktop and phone — “Masked recipient, code entry, and resend countdown.”
- Email message — “Branded CocoMart code email” (hide the actual code and addresses in public documentation).
- Account security after verification — “Persisted verified status and date.”
- Identity section beside email status — “Email ownership and administrator review remain separate.”
