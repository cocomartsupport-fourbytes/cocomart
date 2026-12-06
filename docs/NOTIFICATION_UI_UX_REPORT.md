# Notification interface

The primary Notifications control moved from Account Security to the shared header beside search, before theme and avatar controls. Farmer, buyer, hauling, and admin views use the same `NotificationBell` component. The badge uses the API's unread count rather than a fixed value. The bell has an accessibility label and loading state.

Desktop opens a panel with All and Unread filters, category icons, description, relative time, unread state, mark-all action, loading/empty/retry states, and a link to the full screen. Android opens a dedicated full-width screen with filters and pull-to-refresh. Tapping a record marks it read and routes only where a known destination exists.

Flask serves the signed-in recipient's notifications and a complete unread count. Individual and bulk read operations are recipient-scoped. Profile preferences can suppress routine marketplace and report messages; critical security/account notices remain available. The account page now links to preferences rather than using Notifications as a security item.

Backend tests cover recipient privacy. Cross-device synchronization uses the shared HBase notification table and requires an active connection. See `TESTING_REPORT.md` for current checks.
