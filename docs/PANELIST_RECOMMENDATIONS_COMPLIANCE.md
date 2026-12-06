# Panelist recommendations compliance

| Panelist Recommendation | Implemented Solution | Related Module | Implementation Status | Evidence |
| --- | --- | --- | --- | --- |
| Include location and mapping | Foreground GPS/browser location, consent-based marketplace pins, HBase-backed nearby search, interactive OpenStreetMap markers, distance sorting and directions | Listings and locations | Partially Implemented | `backend/app.py`, `lib/features/marketplace/screens/locations_page.dart`, map tests; tile/browser and live HBase checks pending |
| Include legitimacy and security measures | Password hashes, signed tokens, server role/owner checks, text-based admin verification, suspension, listing reports, process-local auth limits | Authentication, verification, and reports | Partially Implemented | Backend and widget tests pass; secure document review and token revocation remain |

Mapping now includes foreground device location and manual selection. Geocoding, road routes, and independent coordinate verification remain unavailable. Verification is a review of user-entered text, not strong identity proof. A verified label means administrative review only.

## Email security addition — 2026-12-03

The legitimacy/security recommendation now has a separate email ownership check: registered users can verify control of their inbox through a short-lived OTP. The existing administrator review remains the only source of the marketplace verified badge. HBase persists both statuses separately. Backend and Flutter tests pass, and local HBase conditional writes were checked. Gmail SMTP now authenticates and accepted one application verification message; the authorized recipient received and redeemed the newest code; a fresh login retained verified status. Email verification does not establish identity or business legitimacy.

The 2026-12-03 live check adds evidence that the configured Gmail sender and backend path can issue a verification message and enforce cooldown. Recipient receipt and redemption were confirmed for one authorized test account through a code saved locally and redeemed against the live API. Even after redemption, this check establishes control of that email inbox at the time of verification, while administrator review remains a separate, limited legitimacy signal.

## Administrator data and presentation check (2026-12-04)

Email ownership still comes only from the existing OTP-backed account field; identity review remains separate. The refreshed admin backend reports 2 email-verified and 5 active accounts among 5 live users, including legacy rows without registration dates. No verification flag or date was fabricated or rewritten. Admin charts use actual backend counts and approximate mapping behavior remains as previously documented. Secure document review, persistent notifications, and physical-device acceptance remain outstanding.

## Current mapping evidence

The panelists'' location recommendation now has code for one-time GPS/browser location, explicitly shared marketplace pins, server-side nearby filtering and distance sorting, role-colored markers, and external Google Maps directions. The implementation remains partially validated until physical phone GPS, browser permissions, tiles, and live multi-role data are checked. There is no real-time vehicle tracking or independent coordinate verification.
