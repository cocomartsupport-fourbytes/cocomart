# CocoMart administrator setup guide

## Backend and HBase

Use the existing Flask/HBase environment described in `SETUP_GUIDE.md`. Keep secrets in ignored `backend/.env`; do not put SMTP, HBase, OTP, or Flask secrets in Flutter. Before running the new administrator code, create only the missing audit table from `backend`:

```powershell
.\.venv\Scripts\python.exe migrate_admin_audit.py
```

The migration checks `app_admin_audit` first and creates it only when absent, with the `data` family. Equivalent HBase shell command for a separate installation, after checking that the table is absent: `create 'app_admin_audit', 'data'`. Do not recreate or drop existing user, listing, report, or OTP tables. Existing user rows need no migration; missing `created_at` and `session_version` cells use safe defaults. Check `/api/health/hbase` after startup.

Start Flask from `backend` with `python app.py`. The default is `127.0.0.1:5000` for local Web and Android emulator use. For a trusted same-Wi-Fi phone demonstration, set `FLASK_HOST=0.0.0.0` and `FLASK_PORT=5000` in the shell before starting Flask, and use the computer's current LAN address in the Android build. Do not make HBase REST reachable from the phone. For access across different networks, deploy Flask behind authorized HTTPS hosting or a private VPN; the computer/WSL service must remain online unless you host the backend elsewhere.

## Provision the administrator

From `backend`, run:

```powershell
.\.venv\Scripts\python.exe create_admin.py --email you@example.com
```

The script prompts privately for a strong password. It does not contain a default administrator email or password. To reset an existing administrator password while retaining its profile and email verification fields, add `--reset`; this invalidates prior sessions. Public registration does not offer the admin role, and the role-change API does not grant admin.

## Remove an obsolete administrator

From `backend`, run a read-only preflight first:

```powershell
.\.venv\Scripts\python.exe remove_admin.py --email copramart@gmail.com
```

If it passes, add `--permanent` to delete the account. The script asks you to type the exact email, checks that another active administrator remains, refuses accounts linked to listings or reports, and confirms the row disappeared. This permanent deletion leaves existing audit history intact. To block sign-in without deleting the record, sign in as another administrator and use **Users → Administrators → Actions → Suspend account**.

## Flutter builds

Desktop Web uses the configured Flask URL, defaulting to `http://localhost:5000`:

```powershell
flutter run -d chrome --web-port 5150
flutter build web
```

Android now defaults to the shared backend. For the emulator, `10.0.2.2:5000` is used when no URL is supplied. For a physical phone on a trusted local network, build with its reachable backend address:

```powershell
flutter build apk --debug --dart-define=PHONE_OFFLINE=false --dart-define=API_BASE_URL=http://<computer-LAN-IP>:5000
```

The APK is `build/app/outputs/flutter-apk/app-debug.apk`. The current test APK was built for `http://192.168.1.16:5001`, the computer's Wi-Fi address when built. Updated Flask processes now serve Web on port 5000 and the phone build on port 5001; both passed `/api/health/hbase`. If the computer's address changes, rebuild the APK with the new `API_BASE_URL`. Install with a file transfer or `adb install -r build/app/outputs/flutter-apk/app-debug.apk` after USB debugging is enabled. A physical phone test requires the phone and backend to reach each other; installing the APK does not start Flask or HBase. Debug/profile Android builds permit local HTTP; use HTTPS for a deployed release. The optional separate-data phone test is described in `ANDROID_OFFLINE_TEST_GUIDE.md` and is not the shared-backend default.

If login cannot reach Flask, check the URL, Windows firewall and network profile, Flask listening address, and `/api/health/hbase`. If administrator actions return 503, confirm the audit table exists and HBase REST is reachable. If email verification cannot send, check backend-only SMTP settings. No credentials belong in screenshots or reports.
