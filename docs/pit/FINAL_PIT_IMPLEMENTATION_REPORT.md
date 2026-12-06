# CocoMart final PIT implementation report

**Project:** CocoMart Android and desktop Web marketplace. **Objective:** connect farmers, buyers and hauling providers while providing account legitimacy, administrator oversight and safe shared data. **Assessment date:** 5 December 2026.

## Initial condition and completed improvements

The existing Flutter/Flask/HBase system already had role dashboards, listing CRUD, Gmail verification, administrator controls and Tailscale remote configuration. This PIT pass found no password recovery, a logout that only removed the local token, no in-app notifications or separate security incident form, and no tested backup procedure. Changes added purpose-separated reset OTPs, token revocation on logout, account audit events, HBase notifications, security concern submission, administrator security center, privacy notice, API security headers, and a snapshot/clone backup script. Existing HBase user records and the unrelated `students` table were preserved.

## Requirements outcome

The official [45-entry matrix](REQUIREMENTS_TRACEABILITY_MATRIX.md) has **14 Completed implementation** and **31 Partially Implemented** entries: Flutter 3/8 completed, functional 4/9, database 2/8 and security 5/20. The remaining 15 security items were considered individually in [SECURITY_REQUIREMENTS_COMPLIANCE.md](SECURITY_REQUIREMENTS_COMPLIANCE.md). Separately, the listed test scenarios have **6 Passed**, **38 Partially Tested**, and **1 Untested** results. The major unfinished work is physical Android and desktop flow verification, stronger monitoring, controlled document intake if required, formal policy approval, idempotent data writes, and off-host backup/recovery.

## Architecture and platform work

Flutter shares Android/Web screens. Flask validates API requests and stores shared online data in seven HBase app tables. Gmail SMTP sends email verification and reset codes; HBase stores only HMAC digests. The configured Tailscale HTTPS name privately proxies the host Flask service. The online APK and Web build point to that name. Phone-local test mode remains separate and unsynchronized. New notification UI, registration privacy acknowledgment, administrator security center, and the existing green theme are included in both builds. The coconut launcher icon from prior development remains in the Android/Web assets.

## Actual testing and backup

Backend unit tests: **78 passed**. Flutter widget tests: **35 passed**, including a local Web development-port regression test. `flutter analyze`: **no issues**. Flutter Web release and Android debug builds: **passed after the GPS changes**. Seven HBase native snapshots were created on 5 December 2026, an app snapshot was cloned, and a separate synthetic snapshot clone yielded the expected row value. No physical Android installation, four-role live run, off-host recovery, browser screenshot or dependency vulnerability audit was performed in this pass. See [MOBILE_AND_DESKTOP_TESTING_REPORT.md](MOBILE_AND_DESKTOP_TESTING_REPORT.md) and [BACKUP_AND_RECOVERY_GUIDE.md](BACKUP_AND_RECOVERY_GUIDE.md).

## Remaining recommendations

Install the new APK and exercise all four roles with Tailscale connected. Run a live password reset and notification/reports workflow. Export verified snapshots to protected off-host storage and schedule the backup script. Have the project team approve privacy language and retention, review the older Flutter packages reported by `flutter pub outdated`, and perform a responsive device review. The Python `pip-audit` found no known installed advisories on 5 December 2026. Do not present partial features as fully tested in the PIT defense.

## December interface extension

The app includes a global notification bell and desktop/mobile notification views, a responsive editable profile with private/public separation and optional photos, and five-step registration with existing email OTP. See the new implementation reports in `docs/` and current results in `docs/TESTING_REPORT.md`. Physical phone review remains.
