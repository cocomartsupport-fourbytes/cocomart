# Functional requirements

| ID | Function | Current behavior | Status / remaining work |
|---|---|---|---|
| FUNCTION-01 | Registration | Farmer, buyer and hauler choose role, strong password and email OTP before online account creation. | Completed in code; live SMTP check on target network pending. |
| FUNCTION-02 | Login | Signed token, current account lookup and suspension check. | Completed in code; four-role phone run pending. |
| FUNCTION-03 | Dashboards | Role marketplace dashboard and HBase-derived administrator counts. | Partial; manual zero-state/role layout check pending. |
| FUNCTION-04 | Profiles | Name, email verification, password, administrator legitimacy review and own reports. | Partial; optional controlled contact/location profile fields absent. |
| FUNCTION-05 | CRUD | Farmer products, buyer demands and hauling offers can be created, read, edited and deleted according to role/ownership. | Completed in code; device flow pending. |
| FUNCTION-06 | Search/filter | Listing query and administrator role/status filters. | Partial; large-data pagination and full filter review pending. |
| FUNCTION-07 | Notifications | In-app notification table, per-user list and read action; admin status, verification, moderation and report updates generate notices. | Partial; event coverage, UI and delivery failure monitoring need expansion. |
| FUNCTION-08 | Reports | Listing complaints, security concern form, administrator review, summary charts. | Partial; date range/export and optional evidence not present. |
| FUNCTION-09 | Logout | Server token version rotation and client storage clear. | Completed in code; manual browser back check pending. |

All online roles share Flask/HBase. The phone-local test mode has its own data and does not synchronize. An online phone requires Tailscale connected, the host computer and API running, and reachability to its tailnet HTTPS name. The administrator reviews concerns through the existing report queue and new security center.
