# Google sign-in: CocoMart developer setup

Only the CocoMart app owner does this setup. Ordinary users simply tap **Continue with Google**. CocoMart uses the official Flutter `google_sign_in` package and Google Identity Services on Web. It sends a Google ID token to Flask; Flask checks the token signature, issuer, expiry, and audience before creating a CocoMart session. No Gmail, Drive, or contacts scope is requested.

## Values from this project

| Item | Actual value |
| --- | --- |
| Android application ID | `com.example.copramart` |
| Debug signing SHA-1 | `78:4B:D5:9D:43:3C:16:21:75:46:01:91:CB:62:CC:0B:8B:A9:4B:B5` |
| Current release SHA-1 | Same as debug **only because** `android/app/build.gradle.kts` currently signs release with the debug key. Replace this before publishing. |
| Private web origin to try | `https://katrinabaculi.tail3c2206.ts.net` |
| Local web origin | `http://localhost:5150` if using the documented fixed development port |
| Current Google redirect URI | None. The GIS SDK-rendered button returns an ID token through its browser callback. |
| Backend setting | `GOOGLE_CLIENT_ID` in `backend/.env` |
| Flutter build setting | `--dart-define=GOOGLE_CLIENT_ID=<Web client ID>` |

The fingerprint above came from `android/gradlew.bat signingReport` on this computer on 6 December 2026. It changes if the signing key changes. For a future release keystore, run signingReport again after configuring it; for Play App Signing, use the app signing SHA-1 from Play Console.

## Google Cloud Console

1. Open [Google Auth Platform](https://console.cloud.google.com/auth) and create or select a project.
2. On **Branding**, enter CocoMart, a real support email, and the homepage/privacy information Google requires. On **Audience**, choose External for users outside your organization and add tester Google accounts while the app is in testing. On **Data access**, request only the default `openid`, `email`, and `profile` information.
3. On **Clients**, create a **Web application** client. Add `http://localhost:5150` for local development. Try adding `https://katrinabaculi.tail3c2206.ts.net` as an authorized JavaScript origin. No redirect URI is needed for the current GIS callback flow. Copy the Web client ID. This is a public identifier, not a client secret.
4. Create an **Android** client in the same project. Enter package `com.example.copramart` and the debug SHA-1 above. Copying the Android client ID into CocoMart is not required for this ID-token flow; Google's Android configuration must still recognize the package and signing certificate.
5. In `backend/.env`, add `GOOGLE_CLIENT_ID=<Web client ID>`. Never put a Google client secret in Flutter; this flow does not use one. Restart Flask.
6. Build Flutter Web and Android with the same Web client ID as `--dart-define=GOOGLE_CLIENT_ID=...`. Test the SDK-rendered Web button and the Android account picker with an authorized tester account.

Google requires authorized web domains to be verifiable or otherwise permitted under its OAuth policies. The `ts.net` parent domain belongs to Tailscale; a working private HTTPS link **does not prove** Google will accept this origin. Check the exact Google dashboard validation and a real sign-in. If rejected, local `localhost` Web testing and Android may still work after their own client setup. A custom domain you control is a possible future web option, but do not change CocoMart's private deployment or enable public access without approval.

Sources: [Google Web client setup](https://developers.google.com/identity/gsi/web/guides/get-google-api-clientid), [Android signing certificate setup](https://developers.google.com/android/guides/client-auth), [Google domain ownership rules](https://developers.google.com/identity/protocols/oauth2/policies).
