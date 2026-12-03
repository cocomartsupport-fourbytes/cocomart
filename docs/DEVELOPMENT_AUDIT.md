# Development audit

The initial codebase used Flutter Web, Flask, and HBase Stargate. Registration, login, logout, protected routes, hashed passwords, basic farmer/buyer roles, and an admin account list were present. Admin role changes were enforced by Flask.

The farmer marketplace and comparison screen used 16 bundled sample records, and the home page highlighted one sample listing. Hauling had an empty placeholder. Locations listed sample municipality names and had no map. Buyer demands, hauler role, persistent listings, verification, user reports, and data driven analytics were absent. The theme was light only. Several UI labels still said Copramart.

## Final audit findings (2026-12-02)

The old sample marketplace screens, model, records, and tests were removed. Routed product, demand, and hauling pages now use API responses. The frontend has no hardcoded live price, transaction, or location records. Widget tests found and fixed dashboard/sidebar, price filter, and report dialog overflows; a map initialization bug; and premature dialog controller disposal.

The API enforces listing ownership, role restrictions, suspended accounts, report privacy, and verification decisions. It validates positive numeric fields, paired approximate coordinates, and request size. A basic in-process login and registration limit was added. Role changes clear prior verification. The backend still uses signed one-hour browser-memory tokens without server-side revocation; registration locking and rate limits are process-local. HBase listing, user, and report reads are full table scans without pagination.

The new map uses optional user-supplied coordinates rounded to two decimal places, OpenStreetMap tiles, role-specific pins, and straight-line distances. It has no device geolocation, route distance, or independently verified barangay centers. Secure identity document review, image upload, profile editing, listing expiration, audit logs, and CSV/PDF reports remain absent.

HBase Stargate and Flask were not running during this audit. Backend tests mock database access; Flutter tests use controlled API responses. Persistence after restart and browser interaction with live services remain untested. The web build, static analysis, and widget tests completed successfully.
