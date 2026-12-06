# GPS location implementation

## Previous state

The old Locations & Map screen placed listing pins on manually loaded OpenStreetMap tiles and accepted typed search coordinates. It did not request the current device position, save a separate marketplace pin, or provide public sharing controls.

## Current implementation

Flutter uses `geolocator` for a one-time foreground position request on Android and compatible HTTPS browsers. Before requesting permission, the app explains its purpose. It handles disabled services, denied or blocked permission, timeouts, and other failures with a manual map/coordinate fallback. The blue map dot is the current device; the red pin is the separately selected marketplace location. An accuracy circle and the reported accuracy in meters appear when available. Browser positions may be network estimates, not GPS fixes.

The reusable `LocationPickerPage` lets a farmer, buyer, or hauling provider tap the map, enter coordinates, move the pin, choose its purpose, add a description, and choose private, approximate, or exact sharing. Exact sharing requires explicit confirmation that the point is a public business or pickup point. Registration sends the selected location with the existing pending email OTP; an account is still created only after verification. Profile editing uses owner-only location APIs to save or remove the pin. Province, municipality, and barangay remain manually entered; no administrative place dataset or reverse geocoder is bundled.

Flask stores optional `account:marketplace_latitude`, `account:marketplace_longitude`, `account:location_visibility`, `account:location_type`, `account:location_description`, `account:location_source`, `account:location_accuracy`, and `account:location_updated_at` qualifiers in `app_users`. Owner-only `GET/PUT/DELETE /api/locations/me` manage the pin; `GET /api/locations/public` returns sanitized shared pins. No HBase table migration or backfill is required. Existing `profile_latitude` and `profile_longitude` are now excluded from public profile responses. Approximate public coordinates are rounded to two decimal places on the server; private coordinates never enter public profile or nearby responses. Exact coordinates are public only after explicit confirmation. A user can remove the saved marketplace location.

For approximate pins, the API omits the free-text location description as well as rounding coordinates, because that text could contain an exact address. A farmer's farm pin cannot be made exact; an explicitly confirmed public selling or pickup point can. Android declares coarse and fine foreground location permissions plus Internet; it declares no background location permission. Web geolocation requires browser permission and a secure context, supplied by Tailscale HTTPS or localhost development. Flutter/Dart owns permissions and map UI; Flask owns authorization and HBase persistence.

Automated tests cover location validation, sharing, registration persistence, and public/private separation. See `LOCATION_MAPPING_TESTING_REPORT.md`. No physical Android GPS or browser permission run is claimed.

## Mapping UI follow-up — 5 December 2026

Explore Nearby now uses a separate search-location page. A user can detect this device, tap the map, drag the red search pin, or open advanced manual coordinates. Municipality and barangay are optional existing filters; province is a user-entered label because no province lookup or reverse geocoder is present. The search point remains separate from the saved marketplace pin and is never published automatically. The GPS status is compact, with accuracy available in a tooltip and manual selection after permission failure. The existing registration/profile privacy choices and Flask validation remain in force.
