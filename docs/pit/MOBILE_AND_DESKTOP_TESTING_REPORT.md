# Android and desktop Web testing

Testing on 5 December 2026:

| Check | Actual result | Limit |
|---|---|---|
| Backend unit suite | 66 tests passed | Mocks do not establish live device behavior |
| Flutter widget suite | 35 tests passed | Includes local Web API-address regression, but not every route |
| `flutter analyze` | No issues found | Static analysis only |
| Flutter Web build | Passed, `build/web` | Browser manual test pending |
| Android debug APK build | Passed, `build/app/outputs/flutter-apk/app-debug.apk` | No physical device install in this pass |
| Responsive UI | Dashboard/admin widget tests passed at selected widths | Tablet, keyboard and long text cases pending |
| Roles | Backend role tests; admin widget tests | Four-role end-to-end phone/Web test pending |
| Network | Final host tailnet HTTPS `/api/health/hbase` returned 200 | Different mobile network and phone HTTPS not confirmed here |
| Theme | Existing widget theme toggle test passed | Full light/dark visual review pending |

The APK uses `PHONE_OFFLINE=false` and `API_BASE_URL=https://katrinabaculi.tail3c2206.ts.net`. The latest Web build uses its own origin when hosted by Flask; a temporary local Flutter development port now falls back to the local API on port 5002. The phone must have the Tailscale app connected to an authorized tailnet, and the Windows host must have HBase REST, Flask and Tailscale Serve running. If this host is off, shared online mode cannot work anywhere. No device screenshot was captured during this pass.

Suggested manual test: install the APK, sign in separately as farmer/buyer/hauler/admin, exercise each role's listing and account paths, read notifications, report an incident, sign out and try browser/back navigation. Repeat in a desktop browser, then switch between mobile data and Wi-Fi while keeping Tailscale connected. Record exact failures and screenshots without passwords or codes.
