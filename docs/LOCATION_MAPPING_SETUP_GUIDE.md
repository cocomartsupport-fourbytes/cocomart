# Location and mapping setup

## Dependencies and permissions

Run `flutter pub get` from the repository root. The project uses `flutter_map`, `geolocator`, `latlong2`, and `url_launcher`. `android/app/src/main/AndroidManifest.xml` declares Internet, `ACCESS_COARSE_LOCATION`, and `ACCESS_FINE_LOCATION`; it does not request background location. Rebuild and reinstall the APK after adding permissions.

## Map tiles

The default tile URL is `https://tile.openstreetmap.org/{z}/{x}/{y}.png`. To change providers at build time, pass `--dart-define=MAP_TILE_URL=https://your-approved-provider/{z}/{x}/{y}.png` to both Web and APK builds. Verify the provider's terms and attribution before switching. The Flutter tile layer identifies CocoMart on native requests and leaves browser Referer handling intact. The app does not bulk download tiles. Browser and flutter_map native caching are used. Public OSM tiles are best effort and require the [official tile policy](https://operations.osmfoundation.org/policies/tiles/).

## Backend and HBase

Install `backend/requirements.txt`, start HBase REST, then restart the existing CocoMart Waitress service with `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\stop_cocomart.ps1` followed by `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\start_cocomart.ps1`. New location qualifiers live in the existing `app_users` column family; no destructive migration is needed. Legacy rows remain valid and have no public marketplace pin until the user chooses one. Run `backend\.venv\Scripts\python.exe -m unittest discover -s backend -p 'test_*.py' -q` to check the API.

## Web and Android

For Web, run `flutter build web --release --dart-define=PHONE_OFFLINE=false`. Browser geolocation needs a secure context: use the existing Tailscale HTTPS address or localhost during development. On the phone, connect Tailscale and install the rebuilt APK. Use `flutter build apk --debug --dart-define=PHONE_OFFLINE=false --dart-define=API_BASE_URL=https://katrinabaculi.tail3c2206.ts.net` to build for the current private host. Test GPS on the phone itself; the server computer's location is never substituted.

If permission is denied, use the map or coordinate fields. If permission is permanently denied, enable location in Android app or browser settings. If map tiles fail, confirm internet access, the tile provider URL, attribution and request policy; CocoMart results may still load. If search fails, confirm the Tailscale connection and `/api/health/hbase`. In Profile, choose a separate marketplace location and its visibility; simply using the device position for search never publishes it.
