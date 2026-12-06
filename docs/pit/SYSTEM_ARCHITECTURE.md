# Actual CocoMart architecture

```mermaid
flowchart LR
  A[Android Flutter app] -->|Private HTTPS via Tailscale Serve| F[Flask API]
  W[Desktop Flutter Web] -->|Same origin or private HTTPS| F
  F -->|Local Stargate REST| H[(Apache HBase 2.5.15)]
  F -->|TLS SMTP for verification/reset codes| G[Gmail SMTP]
  H --> U[Users, listings, reports, notifications, OTP/rate and audit tables]
```

Flutter shares `lib/` across Android and Web. The app calls Flask JSON endpoints, never HBase directly. Flask validates tokens, role, ownership and input before HBase operations. HBase REST is reachable from the host backend; the private tailnet URL proxies the Flask web/API service on port 5002. A device needs both Internet connectivity and a connected Tailscale session for that online configuration. The phone-local test mode uses separate on-device data and does not synchronize with HBase.

Registration stores pending OTP state in `app_email_otps`; only successful Gmail code confirmation creates a user row. Password reset uses another OTP purpose. A signed one-hour token includes a session version checked against the current user row. Password changes, resets, role changes, suspension and logout rotate that version. The backend stores only password hashes and HMAC OTP digests.

Social authentication (6 December 2026): Google ID tokens and Facebook access tokens are verified by Flask before a session or short-lived onboarding token is issued. Social-only HBase user rows have an empty password hash. Provider-subject indexes live as `social-` rows in `app_users` and use HBase compare-and-put to prevent cross-process duplicate associations. Unverified provider email uses the existing OTP table before account creation. Administrator social login is disabled. No provider tokens or secrets are stored in HBase; Meta App Secret stays in `backend/.env`. Live provider setup is pending.

The administrator's functions use the same authenticated API with role checks. Reports and incidents go to `app_reports`; administrative and selected security events go to `app_admin_audit`. Notifications use `app_notifications`. HBase is the authority for shared online state. Cross-table operations are not atomic; callers must account for partial failures. Native snapshots remain in HBase storage unless separately exported.

## Profile and notification extension

Flutter/Dart remains the Android and desktop Web client. Flask adds own-account profile, public profile, image, statistics, and bulk notification endpoints; HBase `app_users` stores optional profile qualifiers and `app_notifications` remains the shared notification store. Re-encoded public images live in ignored `backend/.uploads/profiles`, with random names referenced by HBase. The backup script copies these into the matching local backup set. Email-based user row keys currently block a safe direct email edit.

## Location architecture extension

Android/Web Flutter geolocator obtains the requesting device/browser position. The authenticated POST `/api/nearby` sends the transient origin to Flask without putting coordinates in the URL; Flask reads `app_users` and `app_listings` from HBase, applies visibility/active-status rules, computes Haversine distance, and returns only eligible results. `app_users` gained optional marketplace-location qualifiers in the existing account family. No new table or backfill is required. Tile images come from a configurable HTTPS provider and do not pass through Flask.
