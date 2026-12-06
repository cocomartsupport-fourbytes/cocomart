# Weekly accomplishment report

**Activity:** CocoMart final audit, corrective implementation, and verification  
**Date:** 2026-12-02

## Objectives and accomplishments

We audited the Flutter, Flask, and HBase code, its routes, API permissions, forms, marketplace data, reports, theme, and documentation. The live listing flows remained in place, and six unused sample marketplace files were removed. Backend checks cover ownership and role restrictions for product, demand, and hauling records.

We fixed layout overflow in desktop navigation, price filters, and report dialogs; a map initialization error; and dialog text controller disposal during animations. We added form validation for verification and reports, improved dark-mode form contrast, and added an approximate map with manual coordinates, role-specific pins, OpenStreetMap tiles, and straight-line distance labels. A negotiable hauling rate can now be left blank. Edited listings clear stale optional values.

Security work included process-local authentication attempt limits, stronger secret configuration, verification reset after role changes, and continued server-side permission checks. The backend now rejects incomplete coordinates and rounds accepted coordinates to two decimals.

Verification results: 27 backend unit tests passed, 20 Flutter tests passed, `flutter analyze --no-pub` found no issues, and `flutter build web --no-pub` succeeded. Tests use mocked API/HBase data where needed.

## Problems and solutions

Flutter initially could not create its SDK lockfile in the workspace sandbox; SDK access was granted for test and build commands. HBase health responded locally; create/edit/delete persistence was not retested, so an end-to-end browser and persistence test could not be performed. Map tiles and theme persistence were not checked in a live browser. Text-based verification is limited evidence of legitimacy.

## Remaining priorities

1. Test the full browser flow and persistence using the now-created `app_listings` and `app_reports` tables.
2. Verify map tile loading and role-specific pins in a browser using consented approximate coordinates.
3. Add secure verification document review and optional report evidence uploads.
4. Add image uploads, profile editing, demand expiration, richer analytics, exports, and audit logs.

**Screenshot suggestions and captions:** Login (CocoMart access), role home (relevant actions), product list (real asking prices), product editor (unit and optional map position), demand list (buyer requirements), hauling list (rate basis), price/earnings page (asking-price references and estimates), map (approximate pins and straight-line distance), profile (verification/report statuses), and admin screen (review queues and actual counts). Use actual records or honest empty states. No team member contribution is attributed here.

## Premium UI/UX redesign update — 2026-12-02

Implemented: Reworked the home from the supplied reference image with a forest green desktop sidebar, lime selection, compact greeting and category search, coconut photo hero, live summary cards, quick actions, and separate recent product, buyer demand, and hauling sections. Added a shared branded header to marketplace, price/earnings, map, profile, and admin pages; refreshed login/registration imagery and centralized both theme palettes. The farmer hero opens the real create form, category search opens filtered listings, and recent-item actions open matching records.

Improved and fixed: Replaced home-only shortcuts with API-backed counts and recent data. Added loading, retry, and empty states. Adjusted the admin widget test for the taller header and added a test for live home data. Reference sample counts and listing photos were not copied into the app.

Tested: 27 backend tests and 20 Flutter widget tests passed; Flutter analysis found no issues; release web build completed. Widget tests cover selected phone and desktop widths and controlled market responses. A full browser walkthrough with live HBase records, device image-cropping review, map tile loading, and visual contrast review were not completed in this pass.

Remaining: Product photo upload, verified nearby counts, dedicated listing details, notifications, custom font assets, richer motion, and secure verification documents need further work. External OpenStreetMap availability affects map tiles. Local login and data access depend on Flask/HBase processes running.

Suggested screenshots and captions: (1) Desktop home — “Live CocoMart market activity and role actions”; (2) phone home — “Stacked content and bottom navigation”; (3) light/dark comparison — “Consistent green themes”; (4) login and registration — “Branded account entry”; (5) farmer marketplace — “Real product availability and asking prices”; (6) buyer demands — “Buyer requirements separate from farmer prices”; (7) hauling — “Available transport offers”; (8) price and earnings — “Posted prices and estimate”; (9) map — “Approximate market locations”; (10) profile — “Verification and report status”; (11) admin — “Actual totals and review queues.” Use real records or truthful empty states.
The farmer, buyer demand, and hauling list cards now have clearer listing details, status chips, and responsive action placement; existing interaction tests passed.

## Email verification update — 2026-12-03

Implemented an email ownership check separate from administrator identity review. New accounts start unverified and can register or log in normally. The Profile Account security card shows email status and date, and a responsive modal requests, verifies, and resends six-digit codes. The Flask API sends branded plain-text/HTML mail through Gmail STARTTLS when configured. HBase stores a keyed digest and one-time state in a five-minute TTL table and shared account/IP rate counters in a one-day TTL table. The two tables were created in the local HBase instance without changing existing user records.

Improved security with 60-second resend cooldown, five wrong attempts per code, HBase conditional mutations, per-account and per-IP limits, and safe SMTP/DB error responses. Email verification never grants an administrator-reviewed badge or changes roles.

Verification: 37 backend tests passed, 23 Flutter widget tests passed, Flutter analysis found no issues, and the web build succeeded. Temporary live HBase probes confirmed atomic OTP and rate-row writes and were removed. SMTP credentials were absent, so no real message or inbox delivery was tested. A full browser walkthrough, concurrent multi-worker stress test, and email-change workflow remain outstanding.

Suggested screenshots and captions: Profile before verification — “Email ownership and identity review are separate”; OTP dialog — “Masked recipient and resend countdown”; branded message — “CocoMart verification email” (redact the code); Profile after verification — “Persisted email status and date.”

Password usability update (2026-12-03): Added show/hide controls to sign-in and registration without changing validation or backend authentication. Verified with a new widget test, 24 passing Flutter tests in total, clean analysis, and a successful web build.

Sign-in keyboard follow-up (2026-12-03): Fixed Enter on the password field so it submits sign-in on the first press instead of activating the visibility button. Prevented duplicate requests while sign-in is pending. A focused widget test covers the Done action, physical Enter, validation, password visibility, and repeat submission. All 25 Flutter tests passed, analysis was clean, and the web build succeeded. Live browser and backend sign-in remain untested for this change.

Social sign-in follow-up (2026-12-06): Replaced immediate social account creation with restricted onboarding, privacy acknowledgment, provider-ID lookup, and OTP for email claims that are not authoritative. Social-only accounts no longer receive generated passwords. Added HBase provider-ID uniqueness claims, password-confirmed linking/unlinking, and Google/Meta setup guides with the actual Android debug fingerprints. Google and Meta developer credentials are not present locally, so live provider tests remain pending.

Gmail SMTP follow-up (2026-12-03): Inspected and preserved the private configuration; confirmed Gmail STARTTLS and SMTP authentication; restarted a stale Flask process so it loaded the configured settings. Confirmed the existing HBase OTP and rate-limit tables and their TTLs without changing records. Registered an authorized farmer test account, logged in while unverified, sent one real application verification email (HTTP 202 after SMTP acceptance), and observed duplicate-request cooldown (HTTP 429). Improved the Profile action with a green gradient and animated the OTP dialog sending state. Added separate safe-error tests for SMTP authentication and network failures. All 39 backend tests and 26 Flutter tests passed; analysis and web build succeeded. The authorized recipient received the newest Gmail code; live redemption succeeded, reuse was rejected, and a fresh login still showed verified status. A full browser walkthrough and multi-worker load test remain pending. Suggested screenshots: “Account security before email verification”; “OTP dialog and resend timer”; “Received branded email with code redacted”; “Verified status after a fresh login” only after that status is actually observed.

## Administrator accuracy and layout update (2026-12-04)

Replaced the stale local Web Flask process, confirmed the existing HBase email and account status cells, and verified live dashboard totals without changing records. Added newest-cell decoding, legacy status and undated-registration handling, readable admin API errors, page-specific retry, a grouped collapsible desktop sidebar, a full-width user table, mobile details, and real-data charts. 51 backend and 33 Flutter tests passed; analysis and Web/Android debug builds passed. Suggested screenshots: actual-count dashboard, expanded/collapsed sidebar, account status table, phone cards/details, verification filters, and error/Retry state, with account identifiers redacted.

## Remote access update — 2026-12-04

Prepared one-origin Web/API hosting through a localhost-only Waitress service, configured Android for the host's Tailscale HTTPS name, added secure session storage and startup scripts, and kept HBase private in WSL. Tailscale Serve/HTTPS was enabled and host-side HTTPS Web/API checks passed. Actual cross-network access from a second device remains to be tested. See [REMOTE_ACCESS_IMPLEMENTATION_REPORT.md](REMOTE_ACCESS_IMPLEMENTATION_REPORT.md).

## 5 December 2026 update

Added a shared notification header and screen, private/public profile views, image handling, role-specific information, a five-step registration flow, technology audit, and implementation reports. HBase continues to hold shared data. Added profile security tests and backup of uploaded photos. Device usability still needs real phone testing.

## GPS and nearby work — 5 December 2026

Implemented Flutter map/GPS screens and location picker, owner-controlled HBase profile location, authenticated Flask nearby search, administrator location review, directions links, and location privacy notice. Added automated location tests and setup/testing reports. Device and browser GPS demonstrations remain for manual acceptance.

Mapping redesign follow-up (5 December 2026): Replaced the technical Explore Nearby layout with a retained desktop sidebar, compact green welcome header, organized filters, larger map, scrolling result cards, Android results sheet, explicit Search This Area, draggable search pin, and helpful empty state. A read-only HBase count found three active accounts but zero shared pins and zero eligible listings; no fake records were added. Added recent sorting using real API timestamps and guarded approximate listings from exact saved pickup descriptions. Final checks: 79 backend and 36 Flutter tests passed; Flutter analysis clean. Build results and remaining device/browser tests are in `LOCATION_MAPPING_TESTING_REPORT.md`. Screenshot suggestions: desktop sidebar plus map/results, mobile sheet expanded/collapsed, manual picker with red pin, advanced filters, Search This Area, and honest empty state; redact private coordinates.
