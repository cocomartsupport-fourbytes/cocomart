# CocoMart setup guide

## Requirements

Flutter SDK with Dart, Python 3, Apache HBase with REST Stargate, and a browser. Install Python packages with `pip install -r backend/requirements.txt` and Flutter packages with `flutter pub get`.

## Database

Start HBase and Stargate locally. In HBase shell, create tables if absent:

```text
create 'app_users', 'account'
create 'app_listings', 'data'
create 'app_reports', 'data'
create 'app_email_otps', {NAME => 'data', TTL => 300}
create 'app_email_rate_limits', {NAME => 'data', TTL => 86400}
```

Existing `app_users` rows remain unchanged; older rows use defaults for new account, identity, and email verification status cells. The two email tables were created in the local development HBase instance on 2026-12-03, so do not run their `create` commands there again. Check their TTL values with `describe 'app_email_otps'` and `describe 'app_email_rate_limits'`. Do not recreate or drop an existing table. Check `http://127.0.0.1:8080/version` before launching Flask.

## Backend

Create `backend/.env` from `backend/.env.example`. Replace the placeholder with a random `FLASK_SECRET_KEY` of at least 32 characters and set local `HBASE_REST_URL`; never commit the values. For email verification, configure `SMTP_HOST=smtp.gmail.com`, `SMTP_PORT=587`, `SMTP_USER`, `SMTP_PASS`, `SMTP_FROM_NAME`, `SMTP_FROM_EMAIL`, and a separate `OTP_HMAC_SECRET` of at least 32 characters. Use a dedicated Gmail account with 2-Step Verification and an App Password, if available for that account; do not put these secrets in Flutter. See [EMAIL_VERIFICATION_IMPLEMENTATION_REPORT.md](EMAIL_VERIFICATION_IMPLEMENTATION_REPORT.md) for exact steps and limitations. From `backend`, run `python app.py`. The backend listens on `127.0.0.1:5000`. Check `/api/health` and `/api/health/hbase`. The latter checks all five required HBase tables.

## Frontend

From the repository root, run `flutter pub get`, then `flutter run -d chrome --web-port 5150 --web-hostname localhost`. Open `http://localhost:5150`. Flask also accepts a random local port chosen by `flutter run`; for a deployed site, set `CORS_ORIGINS` to an explicit comma-separated list of allowed origins. The Flutter API address defaults to `http://localhost:5000` and may be changed with `--dart-define=API_BASE_URL=...`.

For the map, listing owners may enter a public approximate barangay center latitude and longitude. Both values are optional; the server rounds them to two decimal places. Map tiles come from `https://tile.openstreetmap.org` and require internet access. The web app displays attribution and a licence link. The tile service is best-effort and subject to the [OpenStreetMap tile usage policy](https://operations.osmfoundation.org/policies/tiles/); this setup is intended for a small demonstration, not large-scale traffic.

## Verification commands

From the root in PowerShell: `$env:CI='true'; flutter analyze --no-pub`, `flutter test --no-pub`, and `flutter build web --no-pub`. Backend tests require a test-only secret, for example `$env:FLASK_SECRET_KEY='test-only-secret-key-for-local-tests'; backend\.venv\Scripts\python.exe -m unittest discover -s backend -p 'test_*.py'`. These tests mock HBase and do not prove persistence.

## Troubleshooting

- A 503 or empty request error usually means Stargate or a required HBase table is unavailable.
- If registration works but posting fails, check that `app_listings` exists with a `data` family. Reports need `app_reports` with a `data` family.
- If sign-in says it cannot reach the backend, check that Flask is running on port 5000 and `/api/health/hbase` returns `{"status":"ok"}`. HBase REST alone is insufficient: the HBase master and all five tables must also be available. Restart Flask after changing `CORS_ORIGINS`. Browser origins outside local `localhost` or `127.0.0.1` require an explicit `CORS_ORIGINS` entry.
- If email verification reports that it is not configured, check the seven SMTP/HMAC settings in the ignored `backend/.env` and restart Flask. If sending fails, check Gmail App Password eligibility and SMTP connectivity; the API never returns the password or code. On 2026-12-03, Gmail authentication and application SMTP acceptance succeeded after restarting Flask; the authorized recipient later received and redeemed a real code, and verified status persisted after a fresh login.
- A refresh returns to login by design; browser storage saves only the theme preference.
- If map tiles fail, check internet access and the browser's network panel. Listings without coordinates have no map pin. Distances are straight-line estimates, not driving routes.
- In PowerShell, run `$env:CI='true'; dart analyze lib test` if the local sandbox blocks Dart telemetry file writes.

## Gmail configuration and live test — 2026-12-03

The existing `backend/.env` is already configured and ignored. If you need to replace the sending Gmail account or App Password, edit `backend/.env` locally: line 6 `SMTP_USER`, line 7 `SMTP_PASS`, and line 8 `SMTP_FROM_EMAIL`. Keep `SMTP_USER` and `SMTP_FROM_EMAIL` as the same Gmail address. Lines 4–5 are Gmail host and port; line 9 is the sender name; line 10 is the separate OTP HMAC secret. Do not put a password, secret, or received code in chat or Flutter source. Google requires 2-Step Verification for App Passwords: visit https://myaccount.google.com/security, enable it, then visit https://myaccount.google.com/apppasswords and create an app password for this local backend. Paste it into `SMTP_PASS` in the ignored file. Google may withhold the option for some account policies.

Restart Flask after an `.env` edit: stop the Flask process in its terminal with Ctrl+C, then from the repository root run `cd backend; .\.venv\Scripts\python.exe app.py`. In another PowerShell terminal, from the repository root run `flutter run -d chrome --web-port 5150 --web-hostname localhost`. The Flask API is `http://127.0.0.1:5000`; check `/api/health` and `/api/health/hbase` before using Profile. HBase runs in Ubuntu; use `wsl.exe -d Ubuntu -- jps -l` and `wsl.exe -d Ubuntu -- curl http://127.0.0.1:8080/version` to check it. Do not recreate existing tables.

The authorized local test account login is in Git-ignored `backend/.email_test_account`. The authorized test account was verified through the live API. To view it, log in with the local test account credentials and open Profile > Account security; a full browser walkthrough is still pending. The code expires after five minutes and resend has a 60-second cooldown. If the pending code expires, request another code from Profile. Delete the local test credential file when you no longer need that account, after arranging another way to access it. An HTTP 202 send result means SMTP accepted the email; confirm actual receipt in the authorized inbox.

