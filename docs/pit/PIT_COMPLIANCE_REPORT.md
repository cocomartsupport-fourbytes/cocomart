# PIT compliance report

Assessment date: 5 December 2026. CocoMart is a Flutter Android/Web marketplace for farmers, buyers, hauling providers and administrators, backed by Flask and Apache HBase. The official 45-entry matrix is [REQUIREMENTS_TRACEABILITY_MATRIX.md](REQUIREMENTS_TRACEABILITY_MATRIX.md); it is the source of counts and file-level evidence.

| Area | Entries | Completed implementation | Partial implementation | Key gap |
|---|---:|---:|---:|---|
| Flutter | 8 | 3 | 5 | Physical device and tablet validation |
| Functions | 9 | 4 | 5 | Full profile, notifications and report export |
| Database | 8 | 2 | 6 | Cross-row consistency and off-host backup |
| Security | 20 | 5 | 15 | Monitoring rules, maintenance audit and policy review |
| **Total** | **45** | **14** | **31** | See matrix |

Implemented this PIT pass: password reset by separate one-time email code; server-side logout/token invalidation; account activity events; in-app HBase notifications; security concern submission and administrator security center; privacy/safety notice; API security headers; seven HBase snapshots and an isolated clone check. Earlier working marketplace, email verification, administrator controls and Tailscale configuration were preserved.

**Verification is counted separately:** the matrix has 6 Passed listed scenarios, 38 Partially Tested, and 1 Untested. The backend suite passed 78 tests, the Flutter suite passed 35, analysis found no issues, and the Web release and Android debug builds passed after the GPS changes. No physical phone, tablet or four-role live remote run is claimed. The HBase clone and synthetic row test do not establish off-host disaster recovery. Compliance remains partial wherever the matrix says so.

The team should prioritize off-host backups, physical device role testing, richer monitoring, formal privacy policy approval and independent security review before a public launch.

## Technology and UI update

Flutter/Dart builds Android and desktop Web and owns forms, navigation, state, and notification/profile/registration interfaces. Flask remains the authoritative REST/security/HBase layer. The [technology audit](FLUTTER_DART_TECHNOLOGY_COMPLIANCE.md) records file-level evidence. This update does not assert instructor approval or physical phone testing.

## Mapping recommendation update

Functional GPS and nearby discovery are implemented in code using Flutter/Dart, Flask, and the existing HBase user/listing tables. Owner-only sharing, approximate-coordinate rounding, and active-record filtering have automated evidence. Physical Android GPS, browser permission behavior, and tile-provider availability still require manual checks; this is not instructor approval.
