# CocoMart social sign-in setup

Google and Facebook sign-in code is implemented for the shared online Web and Android app. The developer dashboards and actual credentials are not configured on this computer, so the buttons remain unavailable in the default build. Ordinary CocoMart users never need developer accounts.

Start with [Google sign-in setup](GOOGLE_SIGN_IN_SETUP_GUIDE.md) and [Facebook Login setup](FACEBOOK_LOGIN_SETUP_GUIDE.md). The actual Android application ID, SHA-1, Facebook key hash, private host, environment file, and dashboard steps are in those guides. The [implementation report](SOCIAL_AUTHENTICATION_IMPLEMENTATION_REPORT.md) explains the security flow and the [testing report](SOCIAL_AUTHENTICATION_TESTING_REPORT.md) separates automated from live provider results.

Keep `GOOGLE_CLIENT_ID`, `FACEBOOK_APP_ID`, and `FACEBOOK_APP_SECRET` in `backend/.env`. The Meta App Secret must stay on the server. Set the public Meta App ID and Client Token in the PowerShell build environment and pass public IDs as Flutter `--dart-define` values. The `backend/.env.example` file contains placeholders. Restart Flask after changing `backend/.env`.

For the current private host, build using public values from the dashboards:

```powershell
$env:GOOGLE_CLIENT_ID = 'WEB_CLIENT_ID_FROM_GOOGLE'
$env:FACEBOOK_APP_ID = 'APP_ID_FROM_META'
$env:FACEBOOK_CLIENT_TOKEN = 'CLIENT_TOKEN_FROM_META'
flutter build web --release --dart-define=GOOGLE_CLIENT_ID=$env:GOOGLE_CLIENT_ID --dart-define=FACEBOOK_APP_ID=$env:FACEBOOK_APP_ID --dart-define=FACEBOOK_CLIENT_TOKEN=$env:FACEBOOK_CLIENT_TOKEN
flutter build apk --debug --dart-define=PHONE_OFFLINE=false --dart-define=API_BASE_URL=https://katrinabaculi.tail3c2206.ts.net --dart-define=GOOGLE_CLIENT_ID=$env:GOOGLE_CLIENT_ID --dart-define=FACEBOOK_APP_ID=$env:FACEBOOK_APP_ID --dart-define=FACEBOOK_CLIENT_TOKEN=$env:FACEBOOK_CLIENT_TOKEN
```

Do not run these example commands with placeholder values. The provider dashboards may reject the private `ts.net` domain, so confirm their domain settings and a real sign-in before claiming Web social login works. Keep Tailscale private; do not expose HBase or enable Funnel to satisfy OAuth configuration.
