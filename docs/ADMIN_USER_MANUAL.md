# CocoMart administrator user manual

## Sign in and navigation

Use the administrator account provisioned by the backend script. Enter its email and password on the regular sign-in page; CocoMart routes an admin account to the management center. The phone shows Home, Users, Verify, Reports, and More along the bottom. Desktop has a collapsible green sidebar with dedicated marketplace and monitoring pages. The top bar has Refresh, Profile, theme toggle, and Logout.

## Daily review

1. **Dashboard:** Review counts computed from saved users, listings, and reports. Tap a Needs your attention item to open its queue. Role bars describe registered accounts, not sales.
2. **Users:** Search by name, email, or user ID; filter by role, account status, identity status, or email status. Desktop uses a sortable, paginated table; phone uses cards. Open the action menu for Details, which is full screen on a phone. The detail view shows email verification date when available, account ID, and related listing/report counts. Suspending or reactivating requires a reason. Role changes among farmer, buyer, and hauler require a choice and confirmation and reset identity approval. Use `create_admin.py` to provision administrators.
3. **Verify:** Open a pending request, review the submitted text, then mark under review, approve, reject, or request correction. Rejection and correction need a reason. Revoke an approved status from the Users section with a reason. Email verification is separate; it requires the existing Gmail code.
4. **Reports:** Read complaint details. Mark under review, resolved, or dismissed and enter private findings. A report alone does not automatically suspend an account.
5. **More:** Open separate farmer, buyer, hauling, mapping, analytics, activity, or system-health screens. Deactivate or restore a listing with a recorded reason. Email configuration status does not prove a message can be delivered.
6. **Profile:** Edit your displayed name, change your password by entering the current one, and use the existing email verification action if needed. A password change invalidates prior sessions. Log out when finished.

Only information actually stored in HBase appears. Current verification applications contain text; protected document upload and preview are not yet available. Announcements, CSV/PDF export, and a read/unread notification center are not implemented, so no controls for them are shown.
