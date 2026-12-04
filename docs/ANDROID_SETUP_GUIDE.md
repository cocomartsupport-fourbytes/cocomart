# CocoMart Android setup

For the shared online database over Tailscale, follow [TAILSCALE_REMOTE_ACCESS_SETUP_GUIDE.md](TAILSCALE_REMOTE_ACCESS_SETUP_GUIDE.md). Build the APK with `--dart-define=API_BASE_URL=https://katrinabaculi.tail3c2206.ts.net`, install Tailscale on the phone, join the authorized tailnet, then install `build/app/outputs/flutter-apk/app-debug.apk`. The host computer and HBase must stay online. For a standalone fresh-data phone test, see [ANDROID_OFFLINE_TEST_GUIDE.md](ANDROID_OFFLINE_TEST_GUIDE.md).
