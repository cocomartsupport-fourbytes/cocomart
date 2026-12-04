# CocoMart Android offline test

Build an optional offline debug APK with `flutter build apk --debug --dart-define=PHONE_OFFLINE=true`. On Android it stores new accounts, listings, reports, and local administrator review data in a private SQLite database inside the app. The initial database is empty. Flutter Web still uses Flask and HBase on the computer. Offline Android data is separate and does not sync to Web. The default Android build uses shared Flask/HBase data.

## Install and test

1. Copy `build/app/outputs/flutter-apk/app-debug.apk` to the phone with a USB cable or another file transfer method. Open the APK on the phone and permit installation from the file manager when Android asks. USB debugging users can instead run `adb install -r build/app/outputs/flutter-apk/app-debug.apk` from the repository root.
2. Turn off Wi-Fi and mobile data to verify that the phone does not depend on the computer. Open CocoMart.
3. Create a strong-password local account as a farmer, buyer, or hauling provider, then log in. Create a listing appropriate to that role. Close and reopen the app, log in again, and confirm the listing is still present.
4. To test the local administrator, use **Set up this phone as administrator** before creating any other account. There is no default administrator password. Once the first account is created, this setup option disappears. You can then create regular local accounts and review them as the administrator.

## Limits of this first offline build

- An offline phone cannot send or receive the Gmail verification code. Email addresses stay unverified. The address is used only as the local sign-in name.
- Accounts and data created in the phone build do not appear in the HBase-backed web app. There is no sync or migration in this test build.
- Uninstalling CocoMart or clearing its app data deletes the phone's local database. An update over the existing installation keeps it.
- This is a debug APK for testing, not a signed production release.

The Android phone defaults to shared online mode. For a physical phone, build with `--dart-define=API_BASE_URL=<backend-url>` pointing to a reachable Flask server. That mode requires the server and database to be online.
