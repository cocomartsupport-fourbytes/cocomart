# Administrator feature status

Updated 2026-12-04. Android and Web use the shared Flutter UI. Android defaults to the shared Flask/HBase backend; the optional offline build has separate data and is outside the shared-data result below. The Web backend on port 5000 and phone backend on port 5001 were refreshed to the current code.

| Module | Feature | Previous Status | Current Status | Android Status | Desktop Status | Testing Status | Remarks |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Authentication | Admin login, role routing, logout | Partially Implemented | Partially Implemented | Built; device untested | Available; browser untested | Backend/widget tests | Token is held in memory; no secure persisted session |
| Theme | Light/dark selection | Partially Implemented | Completed in code | Android preference bridge built; device untested | Web local storage available | Flutter tests and Android/Web builds | System choice remains the startup default until a saved preference loads |
| Provisioning | Backend-controlled admin creation | Partially Implemented | Completed | Backend operation | Backend operation | Script source reviewed | Requires `--email` and strong entered password |
| Profile | Name and password change | Not Implemented | Partially Implemented | Built; device untested | Built; browser untested | Password backend test | Password change revokes old tokens; name flow not live tested |
| Dashboard | Actual status counts and role charts | Partially Implemented | Partially Implemented | Built; device untested | Built; browser untested | Live summary check and widget tests | Actual role donut, monthly bars, recent activity; no date-range filter |
| Users | Search, filters, table/cards, detail, suspension | Partially Implemented | Partially Implemented | Built; device untested | Built; browser untested | Backend and responsive widget tests | Sortable paginated desktop table; no location or activity-date filter |
| Verification | Approve, reject, review, correction, revoke | Partially Implemented | Partially Implemented | Built; device untested | Built; browser untested | Backend/widget tests | Text submissions only; no protected documents |
| Listings | Monitoring and reasoned deactivation/restoration | Not Implemented | Partially Implemented | Built; device untested | Built; browser untested | Backend moderation test | No images or demand expiry |
| Complaints | Decisions and private findings | Partially Implemented | Partially Implemented | Built; device untested | Built; browser untested | Backend/widget tests | No evidence uploads or notification delivery |
| Activity | HBase administrator audit trail | Not Implemented | Partially Implemented | Built; device untested | Built; browser untested | Mocked write test; live schema check | Cross-table action/audit writes are not atomic |
| Mapping | Existing saved-coordinate map | Partially Implemented | Partially Implemented | Built; device untested | Built; browser untested | Earlier widget tests | No device location, route distance, or admin-specific coverage report |
| Analytics | Monthly registration and category counts | Not Implemented | Partially Implemented | Built; device untested | Built; browser untested | Backend aggregate test | Distribution bars and undated count; no CSV/PDF export |
| System health | API, HBase, and email configuration state | Not Implemented | Partially Implemented | Built; device untested | Built; browser untested | Backend access/state test; live HBase check | Email status checks configuration, not a live SMTP send |
| Announcements | Publish/unpublish | Not Implemented | Not Implemented | Not Implemented | Not Implemented | Untested | No backend table or UI |
| Notifications | Persistent read/unread center | Not Implemented | Not Implemented | Not Implemented | Not Implemented | Untested | Attention links use live counts only |
| Categories | Admin product category management | Not Implemented | Not Implemented | Not Implemented | Not Implemented | Untested | Current listings use free-text titles |
