# Social authentication implementation — 6 December 2026

## What was there

The login and registration pages already showed Google and Facebook options. Their handlers existed but were disabled because the Flutter build had empty `GOOGLE_CLIENT_ID`, `FACEBOOK_APP_ID`, and `FACEBOOK_CLIENT_TOKEN` values. The local `backend/.env` also has no `GOOGLE_CLIENT_ID`, `FACEBOOK_APP_ID`, or `FACEBOOK_APP_SECRET`. Provider developer apps cannot be created from repository code alone. The old backend immediately created new social users after role selection and stored a generated password hash; it did not complete profile/privacy onboarding.

## Current flow

- Google: `google_sign_in` uses the Android account flow or the official GIS-rendered Web button. Flutter sends its ID token over the existing HTTPS API. Flask uses `google-auth` to verify signature, issuer, audience, and expiration. The Web OAuth client ID is the accepted audience.
- Facebook: `flutter_facebook_auth` uses the Android Meta SDK or Web JavaScript SDK. Flutter sends the access token. Flask verifies token validity, App ID, expiry and user ID using Meta `/debug_token`, then calls `/me` with an App Secret proof. Only `email` and `public_profile` are requested.
- Existing account: Flask looks up the verified provider subject, checks account status and role, and issues the existing versioned CocoMart session. Administrator social login is blocked.
- New account: `/api/social-auth` returns a signed ten-minute **onboarding token**, not a full session. The user chooses Farmer, Buyer or Hauler, sees provider name/email/photo where available, can add contact/location and role details, and acknowledges the privacy notice. `/api/social-register/complete` validates all supplied fields on Flask. No CocoMart password is required or generated.
- Email ownership: an authoritative verified Gmail/Workspace claim can finish immediately. For Facebook, missing Facebook email, or a Google address for which Google is not authoritative, CocoMart sends its existing six-digit Gmail OTP; `/api/social-register/verify` creates the account only after code confirmation.
- Existing password account: the signed-in owner can connect a provider from Profile after reentering the CocoMart password and proving the provider identity. Email strings never silently merge accounts. Administrator linking is blocked. Profile displays available methods and permits password-confirmed unlinking while a password remains.
- Social-only account: it can use the existing email-code password recovery workflow to establish a password. Until then, it cannot disconnect its final sign-in method.

## HBase and sessions

Existing account rows remain in `app_users`, keyed by the hash of normalized email. New account qualifiers include `social_google_sub`, `social_facebook_id`, link dates, and privacy acknowledgment. A social-only account has an empty `password_hash`, and password login rejects it. Provider IDs are not inferred from email on return. Identity index rows prefixed `social-` use the existing `account` column family and HBase compare-and-put to guard against concurrent links across Flask processes. Legacy linked accounts are found by a scan; no destructive migration is needed. The OTP table stores pending social email verification for five minutes. Provider access tokens and passwords are not stored in HBase.

The existing signed session version, server logout, account suspension, role checks, password reset, manual registration, and administrator identity review remain separate. Google/Facebook sign-in does not set an administrator verification badge. The connected-method endpoints are `/api/me/auth-methods`, `/api/me/social-link`, and `/api/me/social-unlink`.

## Platform and limitations

The Android package is `com.example.copramart`. The shared online APK uses the private Tailscale HTTPS URL; the standalone offline mode hides social sign-in. Web uses the SDK-rendered Google button and the Meta JavaScript SDK. The private `ts.net` hostname has **not** been accepted or rejected by provider dashboards in this session. Google and Meta credentials are missing locally, so live provider sign-in remains untested and the default build keeps the buttons unavailable. Domain ownership, privacy-policy reachability, app review, and authorized tester settings must be completed in the provider dashboards. See the [Google guide](GOOGLE_SIGN_IN_SETUP_GUIDE.md), [Facebook guide](FACEBOOK_LOGIN_SETUP_GUIDE.md), and [testing report](SOCIAL_AUTHENTICATION_TESTING_REPORT.md).
