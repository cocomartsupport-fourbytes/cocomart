# Profile management implementation

The previous account page was primarily a settings list. The new Flutter profile presents a cover, avatar, name, role, genuine verification indicators, available membership date, biography, approximate location, and role-specific activity counts. It uses a wide two-column desktop layout and stacked cards on Android.

`account_page.dart` separates public profile information, activity, security, and settings. `edit_profile_page.dart` edits personal, contact, location, role, privacy, and notification fields. Farmers, buyers, hauling providers, and administrators see the fields relevant to their role. Profile completion is calculated from optional applicable fields; it does not imply verification. Registered email remains read-only.

The public page also lists that member's active marketplace records from the existing listings API. It filters by the server-provided owner profile identifier and excludes nonpublic moderation states.

The Flask API adds `GET/PATCH /api/me`, `GET /api/me/stats`, `GET /api/profiles/<id>`, image upload/removal, and image retrieval. New optional `data:` qualifiers in `app_users` hold profile values and image references. Existing rows use empty defaults. `PATCH /api/me` accepts a whitelist and cannot modify role, status, verification, or another account. Public responses omit email, password hashes, security information, and contacts marked private.

Pillow validates and re-encodes JPEG/PNG/WebP images as JPEG, strips metadata, limits size and dimensions, and stores random filenames under ignored `backend/.uploads/profiles`. The backup script copies these files with SHA-256 hashes beside HBase snapshot metadata. Restore the matching photo directory when restoring a snapshot. For a consistent pair, avoid profile uploads or deletions while the backup runs. These snapshots and copies remain on the same host, so an off-host backup is still needed for disaster recovery.

Changing registered email is intentionally unavailable: HBase user row keys and other records reference email. A safe change requires reauthentication, verified ownership of the new address, duplicate checks, coordinated reference updates, session revocation, and previous-address notice. This flow should be designed and tested before enabling editing.

Backend unit tests cover own-account field limits, public contact privacy, and photo validation/re-encoding. See `TESTING_REPORT.md` for current build results. Physical Android usability and image selection still require device testing.
