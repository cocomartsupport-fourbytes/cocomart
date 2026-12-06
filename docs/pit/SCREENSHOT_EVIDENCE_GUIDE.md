# Screenshot evidence guide

No screenshots below were captured in this PIT pass. Use authorized test accounts, hide email addresses where unnecessary, and never show passwords, OTPs, tokens, SMTP configuration or private report details.

| Figure | Title | Role/platform | Requirement | Demonstrates | Suggested caption | Captured? |
|---|---|---|---|---|---|---|
| 1 | Registration strength and notice | Farmer/Android | FUNCTION-01, SECURITY-19 | Password validation and privacy acknowledgment | Registration requires a strong password and notice acknowledgment | No |
| 2 | Email ownership code | Farmer/Android | SECURITY-02 | Code entry and expiration message | Email ownership is confirmed before account creation | No |
| 3 | Password recovery | Buyer/Android | SECURITY-05 | Reset request and code form | A separate expiring email code enables recovery | No |
| 4 | Role dashboard | Hauler/Android | FUNCTION-03, FLUTTER-03 | Mobile layout and navigation | Hauling dashboard on a phone | No |
| 5 | Farmer product editor | Farmer/Android | FUNCTION-05, DATABASE-04 | Required fields and validation | Farmer creates a product listing | No |
| 6 | Buyer demand search | Buyer/Web | FUNCTION-06 | Search/filter result | Buyer locates relevant marketplace entries | No |
| 7 | Notifications | Farmer/Android | FUNCTION-07 | Recipient list and read state | In-app account updates | No |
| 8 | Security concern form | Buyer/Android | SECURITY-18 | Form and confirmation | User reports suspicious activity | No |
| 9 | Admin security center | Admin/Web | SECURITY-11, SECURITY-12 | Audit events and incidents | Administrator reviews security events | No |
| 10 | Admin identity review | Admin/Web | SECURITY-02, SECURITY-20 | Review decision | Identity/business review remains separate from email ownership | No |
| 11 | Analytics | Admin/Web | FUNCTION-08, DATABASE-07 | Actual HBase counts | Administrator analytics reflect saved records | No |
| 12 | Backup manifest and clone | Developer/desktop | SECURITY-16, SECURITY-17 | Redacted snapshot names and isolated table | HBase snapshot and isolated recovery check | No |
| 13 | Private tailnet health | Developer/phone browser | SECURITY-09 | HTTPS host health with Tailscale connected | Private remote backend is reachable | No |
| 14 | Logged out route | Any/Android and Web | SECURITY-10 | Login screen after logout/back | Ended session cannot reopen protected content | No |

## New screens to capture

Capture desktop header order and notification panel; Android bell and notification page; private profile on both sizes; edit form and photo preview; public profile with private contact hidden; all registration steps and OTP; full-width home hero; and dark mode. Use test records and redact contacts. No screenshot is claimed captured here.

## Location screenshots to capture

On a real Android phone: permission explainer, Android approximate/precise choice, blue device dot with accuracy, manual fallback, selected red marketplace pin and visibility confirmation, nearby category/radius results, marker detail and external directions. On desktop Web: HTTPS permission prompt, wide map/results layout, filter states, public profile with rounded area, admin location review. Redact precise private coordinates and contact details. No such screenshot is claimed as captured in this pass.

For the 5 December mapping redesign, capture: (1) desktop sidebar, green header, nearby cards, and large map — “CocoMart marketplace discovery”; (2) mobile map with collapsed and expanded results sheet — “Map-first nearby search”; (3) search picker with the red selected pin — “Manual search location”; (4) Search This Area after a pan — “Explicit area search”; (5) advanced filters — “Verified, radius, municipality, and barangay choices”; (6) honest zero-results state — “No eligible shared locations yet.” The live database currently has no eligible map records, so do not stage a fake populated view. No screenshot is claimed captured.
