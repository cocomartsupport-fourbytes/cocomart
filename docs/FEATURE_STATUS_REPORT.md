# Feature status report

| Module | Feature | Previous Status | Current Status | Testing Status | Remarks |
| --- | --- | --- | --- | --- | --- |
| Authentication | Register/login/logout | Completed | Partially Implemented | Backend and form widget tests passed | Live HBase login, expiry, and logout in browser untested; no revocation |
| Roles | Hauler and listing permissions | Not Implemented | Partially Implemented | Backend authorization and navigation tests passed | Live role changes untested |
| Products | Stored CRUD and search | Not Implemented | Partially Implemented | API and widget tests passed | Live HBase persistence and photos untested |
| Buyer demands | Stored CRUD | Not Implemented | Partially Implemented | Shared API validation tested; browser flow untested | No expiration date |
| Hauling | Stored CRUD and negotiable rate | Not Implemented | Partially Implemented | API validation tested; browser flow untested | No booking |
| Price comparison | Farmer asking price summary | Not Implemented | Partially Implemented | Widget test passed | Exact product and unit only; no sack conversion |
| Earnings | Two opportunity estimate | Not Implemented | Partially Implemented | Source analysis passed; calculation UI not directly tested | Excludes production costs |
| Mapping | Approximate pins and straight-line distance | Not Implemented | Partially Implemented | Coordinate and widget tests passed | Foreground GPS added; tiles and real-device behavior need manual verification |
| Verification | Text request, decision, badge | Not Implemented | Partially Implemented | API and admin dialog tests passed | No document review; text alone is weak evidence |
| Reports | Listing complaint and decision | Not Implemented | Partially Implemented | API and dialog tests passed | No evidence upload |
| Admin | Counts, account status, review queues | Partially Implemented | Partially Implemented | API and widget tests passed | No filters, exports, audit log |
| Theme | Light/dark toggle | Not Implemented | Partially Implemented | Brightness widget test passed | Web persistence and full visual contrast not browser-tested |

All current statuses reflect implementation scope and test limits. A successful web build does not establish live HBase persistence.


## Redesign status — 2026-12-02

| Area | Implemented in this update | Remaining limit |
| --- | --- | --- |
| Home and navigation | Responsive green sidebar, hero, role-specific quick actions, mobile bottom navigation | No notification center or collapsible desktop sidebar |
| Market summaries | Live API counts for owned active listings, open demands, available hauling, and combined open opportunities | Combined opportunities are not a distance-based nearby count |
| Recent activity | Live product, demand, and hauling sections with verification, price/quantity, location, date, and filtered View details navigation | No product photo storage or dedicated detail route |
| Search and posting | Category chooser opens a filtered marketplace; farmer hero opens the existing create form | Search filters the fetched category list on the client |
| Shared look | Central light/dark palette, reusable branded page header across marketplace, price, map, profile, admin; branded auth image | No custom font asset, advanced animations, or full browser contrast audit |
| Data safety | No reference-image sample figures or fake marketplace records added | Live persistence still needs a browser session with real accounts |

## Email verification status — 2026-12-03

| Module | Implementation | Testing | Limit |
| --- | --- | --- | --- |
| Email ownership | HBase-persisted unverified/verified flag and UTC date, independent from admin identity review | Backend and Profile widget tests passed | Live Gmail receipt and code redemption passed for one authorized account |
| OTP request/resend | Authenticated six-digit code through Gmail STARTTLS, 60-second cooldown | Mock SMTP template and failure tests; local HBase CAS probe passed | Dedicated Gmail account must be configured |
| OTP verification | HMAC digest, five-minute expiry, five attempts, one-time conditional use | Correct, wrong, expired, resent, consumed, and cross-account tests passed | No multi-worker load test |
| Abuse protection | HBase-backed per-account and per-IP counters, TTL tables | Counter and CAS tests passed | Reverse proxy must provide trustworthy client IP |
| Profile experience | Separate email and identity status, OTP modal, resend countdown, light/dark support | Light/dark mobile and Profile widget tests passed | Desktop browser visual review outstanding |

Existing unverified users can still log in and verify in Profile. New online users must confirm the emailed code before an account is created. No email-change route exists; any future route must reset email verification and invalidate old OTP state.

## Registration safeguards — 2026-12-03

The online registration form reports valid address syntax, rejects duplicate addresses, and sends a six-digit code. Flask creates a new account only after code confirmation; a pending challenge alone cannot sign in. New passwords must be 12–128 characters and contain uppercase, lowercase, a number, and a symbol, with no spaces. The rule is enforced in Flutter, Flask, and local Android registration; existing accounts can still log in with their current passwords. Offline phone registration cannot verify email because it has no SMTP connection.

## Standalone Android test — 2026-12-03

Android now defaults to the shared Flask/HBase backend, the same source of data used by Flutter Web. The optional `PHONE_OFFLINE=true` build uses a fresh on-device SQLite database for standalone testing. Local farmer, buyer, and hauler accounts, listings, reports, and device administrator review stay on that phone and do not sync to Web. Passwords in this optional mode use salted PBKDF2 hashes; Gmail email verification requires internet and is disabled there. Public registration excludes admin in both modes. See the administrator testing report for current test results. No physical phone was connected for installation testing.

## Live Gmail status — 2026-12-03

Gmail SMTP port 587, STARTTLS, and authentication passed with the existing private configuration. A real verification request from an authorized, initially unverified farmer test account returned 202 after SMTP acceptance; a duplicate was blocked with HTTP 429 and `retry_after`. The recipient supplied the newest inbox code locally; the live account verified successfully and remained verified after a fresh login. The HBase OTP and rate-limit tables exist with their intended TTLs, and Flask/HBase health passed after Flask was restarted to load SMTP settings. Automated coverage: 39 backend tests and 26 Flutter tests. The Profile verification action now has a green gradient and animated dialog states. No email-change flow or live browser end-to-end result is claimed.

## Administrator follow-up (2026-12-04)

The shared online Android and Web admin builds now use refreshed Flask processes. Live current-code totals were 5 registered users including 2 administrators, 5 active, 2 email verified, and 4 undated legacy accounts. The desktop admin area has a collapsible sidebar, sortable/paginated user table, and dedicated marketplace/monitoring screens; phones keep five primary destinations and open secondary screens from More. No phone or browser end-to-end acceptance test was performed. Consult ADMIN_FEATURE_STATUS_REPORT.md for current limits.

## Private Tailscale access — 2026-12-04

Code and startup tooling for private HTTPS Web and Android access are implemented. A local Waitress service on port 5002 serves the built Web app and API, and Tailscale Serve proxies it over HTTPS. Host-side requests to the private URL passed; access from a second device or phone on mobile data remains untested. HBase stays in WSL behind Flask. See [TAILSCALE_REMOTE_ACCESS_SETUP_GUIDE.md](TAILSCALE_REMOTE_ACCESS_SETUP_GUIDE.md).

## December 2026 extension

Implemented in code: shared header notifications and bulk read, responsive private profile editing, sanitized public profiles, photo/cover upload, role-specific fields, and five-step registration with OTP. Physical Android and cross-device checks remain; registered email change and dependent location selectors remain unavailable. See the three new implementation reports.

## Nearby discovery update

Implemented in code: foreground device/browser location, manual map pin and coordinate search, owner-controlled marketplace location with private/approximate/exact visibility, nearby buyers/farmers/haulers from eligible HBase records, radius/category/area/verification filters, and directions links. Physical GPS, browser permission, and tile loading remain untested. See `GPS_LOCATION_IMPLEMENTATION_REPORT.md` and `NEARBY_MARKETPLACE_IMPLEMENTATION_REPORT.md`.

Mapping UI follow-up (5 December 2026): Explore Nearby now has the desktop sidebar, compact green header, grouped filters, map-first phone layout, independently scrolling desktop results, manual search picker, Search This Area, recent/nearest sorting, improved cards, and actionable empty state. Read-only HBase counts show 3 active accounts but no shared pins or eligible active listings, so current zero results are expected. Backend privacy and authorization remain enforced. See `MAPPING_UI_UX_REDESIGN_REPORT.md`; physical device and browser acceptance remain pending.

## Listing management and social sign-in — 6 December 2026

Farmers, buyers, and haulers can post their role's listing, filter to **My listings**, edit and save their own listing, and delete it after a **No / Yes** confirmation. The API enforces owner permissions for edits and deletes. Automated backend and Flutter tests cover all three roles and cancellation before deletion. Listing photos are not part of the listing editor yet.

Google and Facebook sign-in and same-email account linking are implemented for the shared online app. The server validates provider tokens and rejects automatic linking to an existing email account. Provider credentials are not configured, so the buttons are disabled in the default build and real provider sign-in is not yet tested. See [SOCIAL_SIGN_IN_SETUP_GUIDE.md](SOCIAL_SIGN_IN_SETUP_GUIDE.md).

Follow-up (6 December 2026): First-time social users now receive a short-lived onboarding token, choose a public role, complete a profile, and accept the privacy notice. Non-authoritative or missing provider email requires CocoMart's OTP before HBase account creation. Social-only accounts have no generated password. Existing owners must confirm their CocoMart password to link or unlink a provider; administrators cannot use social login. Automated tests pass, but provider credentials and live Google/Meta sign-in remain unconfigured. The private `ts.net` domain still needs provider-dashboard validation.
