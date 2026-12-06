# Facebook Login: CocoMart developer setup

Only the CocoMart app owner does this setup. CocoMart uses the maintained `flutter_facebook_auth` package. Android opens the native Meta login flow; Web uses the Facebook JavaScript SDK. Flask checks the access token with Meta's `/debug_token`, confirms the App ID and user ID, then obtains the profile directly from Graph API with an App Secret proof. CocoMart requests `public_profile` and `email` only. If Meta omits email, the new user enters one and confirms it with CocoMart's existing Gmail OTP before the account is created.

## Values from this project

| Item | Actual value |
| --- | --- |
| Android package | `com.example.copramart` |
| Android MainActivity | `com.example.copramart.MainActivity` |
| Current debug key hash | `eEvVnUM8FiF1RgGRy2LMC4upS7U=` |
| Current release key hash | Same as debug only while release uses the debug key. Use the final release/Play signing certificate before publishing. |
| Website URL to try | `https://katrinabaculi.tail3c2206.ts.net/` |
| Web JS SDK allowed domain to try | `katrinabaculi.tail3c2206.ts.net` |
| Local development | `localhost` (the app's chosen port must be allowed in Meta settings) |
| Android callback scheme | `fb<your Meta App ID>`; AndroidManifest already contains the corresponding CustomTab activity. |
| App-hosted Web OAuth redirect URL | None in the current JavaScript SDK popup flow. Do not enter a guessed callback URL. |

The key hash was computed from this computer's `C:\Users\katri\.android\debug.keystore` on 6 December 2026. Recompute it whenever the signing key changes. Meta and Google use different fingerprint formats.

## Meta for Developers

1. Open [Meta for Developers](https://developers.facebook.com/apps/) and create a consumer app with the **Facebook Login** use case. Copy the **App ID** and **Client Token** from app settings. Copy the **App Secret** directly into `backend/.env`; never put it in a Flutter build or chat.
2. Add an Android platform. Enter package `com.example.copramart`, class `com.example.copramart.MainActivity`, and the debug key hash above. Configure the release key hash separately if you later change signing.
3. Add a Website platform. Try `https://katrinabaculi.tail3c2206.ts.net/`. In Facebook Login settings enable **Login with the JavaScript SDK** and add `katrinabaculi.tail3c2206.ts.net` to **Allowed Domains for the JavaScript SDK**. Follow any exact redirect URI requirements shown by the dashboard; the current app does not host a Facebook redirect handler.
4. Keep permissions to `public_profile` and `email`. While the Meta app is in development mode, assign each test Facebook account an allowed app role. For public use, satisfy Meta's publishing and review requirements applicable to the permissions and use case.
5. Enter a valid privacy policy URL and data deletion instructions/contact information in Meta app settings. CocoMart currently has an in-app privacy screen; confirm whether Meta accepts the private Tailscale page for these required URLs. A reviewer outside your tailnet may be unable to open it.
6. Add `FACEBOOK_APP_ID=<App ID>` and `FACEBOOK_APP_SECRET=<App Secret>` to `backend/.env`. Set `$env:FACEBOOK_APP_ID` and `$env:FACEBOOK_CLIENT_TOKEN` in the PowerShell session used for Android builds. Pass the same public values as Flutter `--dart-define` values. Restart Flask and rebuild Web and APK.

The `ts.net` private hostname may be rejected by Meta domain validation or inaccessible to reviewers. A working Tailscale health endpoint is insufficient proof of OAuth compatibility. Test the exact dashboard fields and a real provider login. If Meta rejects the private domain, keep CocoMart private and ask for approval before moving any Web auth endpoint to a domain you control. Do not enable Tailscale Funnel or expose HBase.

Sources: [Flutter Facebook Auth setup](https://pub.dev/packages/flutter_facebook_auth), [Meta app dashboard](https://developers.facebook.com/apps/), [Meta Facebook Login documentation](https://developers.facebook.com/docs/facebook-login/).
