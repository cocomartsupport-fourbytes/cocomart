# CocoMart remote access implementation report

Updated 2026-12-04.

## Initial condition and findings

- Flutter used one central `AuthService.baseUrl`, but its Web default was `http://localhost:5000` and Android default was emulator-only `http://10.0.2.2:5000`; the prior phone APK used `http://192.168.1.16:5001`. Those addresses cannot serve remote HTTPS users.
- Flask development listeners used ports 5000 (localhost) and 5001 (LAN). HBase REST runs in WSL and the backend's ignored `.env` points to its current private WSL IP. Only Flask talks to HBase.
- Tailscale 1.106.3 is installed and connected on Windows. Host IPv4 is `100.83.37.27`, MagicDNS is `katrinabaculi.tail3c2206.ts.net`. No Serve config existed initially. The first `tailscale serve --bg` attempt required owner approval; after approval, Serve began proxying the private HTTPS origin to `127.0.0.1:5002`.
- CORS default allowed only local browser origins. A single Web/API origin avoids cross-origin calls and mixed-content errors. Assets are bundled locally; map tiles use the public HTTPS OpenStreetMap tile URL. The app has no uploaded image or document endpoint to rewrite or expose.
- Tokens were signed, one-hour sessions kept in memory. Android Internet permission already existed. Backend role checks, password hashes, OTP rate protection, and account verification were already present.

## Changes

- Flask serves the `build/web` files with an index fallback for Web navigation and protects unknown `/api` paths from returning HTML. The same localhost-only Waitress service at **127.0.0.1:5002** handles Web and API. HBase is not forwarded.
- Web defaults to its own origin; `API_BASE_URL` still overrides it for local Flutter dev, Android emulator/LAN builds, Tailscale Android, and future HTTPS deployments.
- Added platform secure storage for the signed session token. On startup the app validates a saved token using `/api/me`; invalid/expired sessions are cleared. Android Auto Backup is disabled for encrypted storage. Web storage needs HTTPS or localhost. CocoMart authentication and role checks remain server-enforced.
- Network error messages now mention internet, Tailscale, host availability, and retry. Existing server errors remain sanitized.
- Added `scripts/start_cocomart.ps1`, `stop_cocomart.ps1`, and `check_cocomart_status.ps1`. Startup checks the built Web files, starts only its dedicated port, validates API/HBase health, and attempts private Serve only if no configuration exists. Stop targets its recorded process only.
- Added Waitress and `flutter_secure_storage` dependencies. No existing HBase table or account data was migrated or rewritten.

## Actual checks

- Backend tests: 59 passed, including Web index refresh and API route isolation.
- Flutter tests: 34 passed. Final `flutter analyze` found no issues. Flutter Web and an Android debug APK with the private HTTPS API URL built successfully.
- Local Waitress `http://127.0.0.1:5002/api/health/hbase` returned HTTP 200 `{"status":"ok"}`; `/` returned HTTP 200 with `Server: waitress`.
- The start/stop/status scripts ran successfully. After restart, local `/`, `/admin`, and `/flutter_bootstrap.js` returned HTTP 200; `/api/health/hbase` returned HTTP 200; unauthenticated `/api/admin/users` returned HTTP 401.
- Tailscale Serve status confirms `https://katrinabaculi.tail3c2206.ts.net` is tailnet-only and proxies to `http://127.0.0.1:5002`. Host-side requests through that HTTPS URL returned HTTP 200 for `/`, `/admin`, `/flutter_bootstrap.js`, `/api/health`, and `/api/health/hbase`; anonymous `/api/admin/users` returned HTTP 401. These verify the private HTTPS endpoint from the host, **not** access from another network.
- Android SDK `adb devices` found no attached device. Phone installation, mobile-data behavior, and a second laptop request remain untested.

## Remaining limits

The Windows host, WSL/HBase, Waitress, and Tailscale must stay online. WSL IP changes may require updating the ignored backend `.env`. In-process auth attempt counters are not shared across multiple backend processes; the dedicated Waitress service is one process. Secure storage does not extend the server token's one-hour lifetime. The optional offline Android build has separate data and does not sync. Physical device role-by-role and interruption tests remain outstanding. No photo upload, protected document upload, or notification endpoint exists to validate remotely.

Suggested evidence screenshots after real remote verification: Tailscale Serve status showing private HTTPS, laptop Web login and admin dashboard with redacted accounts, phone on mobile data showing Tailscale connected and a real marketplace listing, and an API health response. Do not present local host responses as remote access evidence.
