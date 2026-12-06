# Location and mapping testing report

| Test ID | Platform | Feature | Expected Result | Actual Result | Status |
|---|---|---|---|---|
| LOC-01 | Flask unit | Private vs shared coordinates | Private omitted; approximate rounded | Assertions pass | Passed automated |
| LOC-02 | Flask unit | Exact pin consent and ownership | No exact sharing without confirmation; writes own row | Assertions pass | Passed automated |
| LOC-03 | Flask unit | Nearby filtering and ordering | Active eligible results nearest first | Assertions pass | Passed automated |
| LOC-04 | Flask unit | Invalid radius and Haversine | Invalid rejected; known distance near 111.2 km | Assertions pass | Passed automated |
| LOC-05 | Flask unit | Legacy/public profile privacy | Private and legacy coordinates omitted | Assertions pass | Passed automated |
| LOC-06 | Flask unit | Administrator access | Regular user denied location review | Assertions pass | Passed automated |
| LOC-07 | Flask unit | Registration location | Private role pin persists only after OTP | Assertions pass | Passed automated |
| LOC-08 | Flutter widget | Manual search | API results appear after selecting search point | Assertions pass | Passed automated |
| LOC-09 | Flutter widget | Phone viewport | Explore Nearby renders without layout exception | Assertions pass | Passed automated |
| LOC-10 | Android phone | GPS, approximate/precise permission, disabled services | Device-specific checks | No physical device run | Pending manual |
| LOC-11 | Desktop browser | HTTPS geolocation and permission denial | Browser-specific checks | No browser permission run | Pending manual |
| LOC-12 | Android/Web | Map tiles and external Google Maps app | Provider and OS integration | No physical/browser navigation run | Pending manual |

Backend suite after the redesign: **79 passed**. Flutter widget suite: **36 passed**. `flutter analyze` reported no issues. Flutter Web release and Android debug builds completed successfully. After restarting Waitress, local HBase/Web health endpoints returned HTTP 200 and unauthenticated nearby returned HTTP 401. Tailscale Serve still maps the private HTTPS host to port 5002; second-device access was not verified in this pass. Tests use fictional coordinates only in memory; none were inserted into live HBase tables. Automated tests do not establish real GPS accuracy.

| Test ID | Platform | Feature | Actual Result | Status |
|---|---|---|---|---|
| MAP-UI-01 | Flutter widget | Desktop sidebar and map header | Branded sidebar and heading render without overflow at 1400×900 | Passed automated |
| MAP-UI-02 | Flutter widget | Manual search picker | Advanced coordinates create a search point and load server results | Passed automated |
| MAP-UI-03 | Flutter widget | Search This Area | Pan reveals action and explicit tap starts search | Passed automated |
| MAP-UI-04 | Flutter widget | Category, radius, clear filters | Request body changes to selected values and resets | Passed automated |
| MAP-UI-05 | Flutter widget | Empty results | Helpful empty state and recovery actions render | Passed automated |
| MAP-UI-06 | Flutter widget | Phone viewport | Map and results sheet render at 390×844 | Passed automated |
| MAP-UI-07 | Flask unit | Approximate listing privacy | Exact account description omitted from approximate listing response | Passed automated |
| MAP-UI-08 | Read-only HBase diagnostic | Zero results | 3 active accounts, 0 shared pins, 0 eligible listings | Observed |
| MAP-UI-09 | Physical Android | GPS permission, pin dragging, directions | No physical device run | Pending manual |
| MAP-UI-10 | Browser | HTTPS permission, live tiles and directions | No browser walkthrough | Pending manual |

Final redesign builds: `flutter build web --release` and `flutter build apk --debug` both passed on 5 December 2026. Artifacts: `build/web` and `build/app/outputs/flutter-apk/app-debug.apk`.
