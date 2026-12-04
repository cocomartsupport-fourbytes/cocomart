# Panelist recommendations compliance

| Panelist Recommendation | Implemented Solution | Related Module | Implementation Status | Evidence |
| --- | --- | --- | --- | --- |
| Include location and mapping | Optional rounded coordinates, OpenStreetMap pins by listing type, manual nearby origin, straight-line distance | Listings and locations | Partially Implemented | `backend/app.py`, `lib/features/marketplace/screens/locations_page.dart`, map tests; tile/browser and live HBase checks pending |
| Include legitimacy and security measures | Password hashes, signed tokens, server role/owner checks, text-based admin verification, suspension, listing reports, process-local auth limits | Authentication, verification, and reports | Partially Implemented | Backend and widget tests pass; secure document review and token revocation remain |

Mapping is demonstrable with listings that have approximate coordinates, but no device location, geocoding, road routes, or independent coordinate verification exists. Verification is a review of user-entered text, not strong identity proof. A verified label means administrative review only.

## Email security addition — 2026-12-03

The legitimacy/security recommendation now has a separate email ownership check: registered users can verify control of their inbox through a short-lived OTP. The existing administrator review remains the only source of the marketplace verified badge. HBase persists both statuses separately. Backend and Flutter tests pass, and local HBase conditional writes were checked. Gmail SMTP now authenticates and accepted one application verification message; the authorized recipient received and redeemed the newest code; a fresh login retained verified status. Email verification does not establish identity or business legitimacy.

The 2026-12-03 live check adds evidence that the configured Gmail sender and backend path can issue a verification message and enforce cooldown. Recipient receipt and redemption were confirmed for one authorized test account through a code saved locally and redeemed against the live API. Even after redemption, this check establishes control of that email inbox at the time of verification, while administrator review remains a separate, limited legitimacy signal.

## Administrator data and presentation check (2026-12-04)

Email ownership still comes only from the existing OTP-backed account field; identity review remains separate. The refreshed admin backend reports 2 email-verified and 5 active accounts among 5 live users, including legacy rows without registration dates. No verification flag or date was fabricated or rewritten. Admin charts use actual backend counts and approximate mapping behavior remains as previously documented. Secure document review, persistent notifications, and physical-device acceptance remain outstanding.
