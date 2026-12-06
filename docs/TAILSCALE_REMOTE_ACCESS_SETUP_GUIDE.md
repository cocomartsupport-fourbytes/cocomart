# CocoMart private remote access

Updated 2026-12-04. The Windows host is signed in to Tailscale as `katrinabaculi.tail3c2206.ts.net` (`100.83.37.27`). The private Web and API origin is **https://katrinabaculi.tail3c2206.ts.net**. Tailscale Serve is enabled and proxies HTTPS port 443 to `http://127.0.0.1:5002`. HTTPS Web, assets, API/HBase health, and anonymous admin rejection were verified from the host. A separate-device/mobile-data check remains.

## Host setup in VS Code PowerShell

1. Keep Windows, WSL Ubuntu, HBase master, and HBase REST running. `backend/.env` must retain the working `HBASE_REST_URL`, Flask secret, Gmail SMTP settings, and OTP secret. The WSL address may change after a restart; update only `HBASE_REST_URL` if `/api/health/hbase` fails. Never expose HBase port 8080 through Serve.
2. From `C:\Users\katri\copramart`, run:

   ```powershell
   backend\.venv\Scripts\python.exe -m pip install -r backend\requirements.txt
   flutter pub get
   flutter build web
   powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\start_cocomart.ps1
   powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\check_cocomart_status.ps1
   ```

3. Confirm `tailscale serve status` maps HTTPS port 443 to `http://127.0.0.1:5002`, then open the private URL from another authorized device. If setting up a different tailnet and Tailscale prints an approval URL, its owner must enable HTTPS certificates/Serve first. Tailscale notes that enabling HTTPS publishes device and tailnet names in the certificate transparency ledger.

Tailscale is installed at `C:\Program Files\Tailscale\tailscale.exe` on this host. If it is not installed on another host, follow the [official Windows installation guide](https://tailscale.com/docs/install/windows). The full CLI path works in PowerShell:

```powershell
& 'C:\Program Files\Tailscale\tailscale.exe' status
& 'C:\Program Files\Tailscale\tailscale.exe' ip -4
& 'C:\Program Files\Tailscale\tailscale.exe' serve status
```

`start_cocomart.ps1` starts a non-debug Waitress server on **127.0.0.1:5002**. It serves the built Flutter Web files and Flask `/api` from one origin. It configures private Tailscale Serve only when there is no existing Serve configuration. It never uses Funnel. The legacy local development Flask listeners on 5000/5001 are separate. `stop_cocomart.ps1` stops only its recorded server process and leaves any Serve configuration intact:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\stop_cocomart.ps1
```

If Serve was created only for CocoMart and you want to remove that proxy, run `& 'C:\Program Files\Tailscale\tailscale.exe' serve off` after checking `serve status` for other services. Do not open router ports or disable Windows Firewall.

## Android phone on another network

Build the APK against the private HTTPS hostname:

```powershell
flutter build apk --debug --dart-define=PHONE_OFFLINE=false --dart-define=API_BASE_URL=https://katrinabaculi.tail3c2206.ts.net
```

The APK is `build\app\outputs\flutter-apk\app-debug.apk`. Transfer it to the phone and open it to install; Android may prompt to allow installs from the file manager. [Install Tailscale on Android](https://tailscale.com/docs/install/android), sign in to this tailnet, accept the VPN prompt, and keep it connected. Open `https://katrinabaculi.tail3c2206.ts.net/api/health/hbase` in the phone browser first; it should show `{"status":"ok"}`. Then open CocoMart and sign in. Farmer, buyer, hauler, and admin roles all use the same Flask/HBase data; CocoMart login and server-side role permissions still apply.

To test on **mobile data**, keep the Windows host online on its Wi-Fi, turn off the phone's Wi-Fi, keep Tailscale connected over mobile data, test the HTTPS health URL in the phone browser, then test login and a read-only marketplace view in CocoMart. A successful local request from the Windows host is not a substitute for this test.

## Another laptop and team access

Install Tailscale on the laptop, sign in to the authorized tailnet, and open `https://katrinabaculi.tail3c2206.ts.net` in a browser. A page refresh should return the Web app, and `/api/health/hbase` should return OK. Each user still needs a CocoMart account. In the Tailscale admin console, an owner/admin can use **Users → Invite external users** to invite teammates as Members, then restrict access with tailnet access controls as needed. See [Tailscale's invitation guide](https://tailscale.com/docs/features/sharing/how-to/invite-any-user). Do not share one Tailscale identity across people.

## Troubleshooting

- `serve status` says no configuration: approve HTTPS/Serve and rerun the start script. Check [Tailscale Serve documentation](https://tailscale.com/docs/features/tailscale-serve).
- 502 or connection refused: run `check_cocomart_status.ps1`; restart the Waitress service if port 5002 is down.
- API/HBase unavailable: check `wsl.exe -d Ubuntu -- jps -l` and `wsl.exe -d Ubuntu -- curl http://127.0.0.1:8080/version`; verify the current WSL address matches `HBASE_REST_URL` in the ignored `.env`.
- Phone cannot open the private URL: confirm the phone is signed in to the same tailnet and Tailscale VPN is connected. Confirm the host computer, HBase, and Waitress are running. An APK alone cannot start the host database.
- Browser mixed-content error: rebuild Web with the private HTTPS API address. The built Web app uses its HTTPS page origin; a local Flutter Web dev server defaults to the local API on port 5002, or you can use the **CocoMart Web (local API)** VS Code launch option.
- Email code not arriving: check backend SMTP settings and logs; the code is sent by Flask, not by the phone. Registration does not create an account until the code is redeemed.

The phone's offline SQLite mode is a separate optional build with separate fresh data; this guide uses shared online HBase mode.

## Profile image access

The Flutter client uses its configured HTTPS API base for profile images. Keep Tailscale Serve pointed to the updated Flask server and restart that server after deploying this change. The phone must connect to the tailnet for both API records and images. Uploaded images are in `backend/.uploads/profiles`; include them with HBase snapshots when backing up.
