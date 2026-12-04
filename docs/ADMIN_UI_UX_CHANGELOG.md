# Administrator UI and UX changelog

Updated 2026-12-04. The attached redesign brief contained no screenshot image files, so the comparison below is based on the project UI and responsive widget tests.

| Area | Previous interface | Current interface |
| --- | --- | --- |
| Navigation | One long scrolling administrator page, then a narrow five-item desktop rail | Five primary destinations on phone and a grouped, collapsible forest-green desktop sidebar with dedicated marketplace and monitoring pages |
| Dashboard | Basic total users/listings/reports and narrow, equal-weight cards | Full-width grouped metric cards, green welcome banner, actual role donut and monthly registration bars, attention links, recent audit events, and an undated legacy-account note |
| Users | Narrow stacked cards and direct role dropdown | Full-width sortable, paginated desktop table; mobile profile cards; name/email/ID search, status filters, clear filters, action menu, and full-screen phone details |
| Verification | Approve/reject buttons | Under-review, correction, and revocation actions, with reason entry for adverse decisions |
| Marketplace | Combined marketplace section in More | Dedicated farmer, buyer, and hauling screens on desktop and linked secondary phone pages, with search, report counts, and reasoned deactivate/restore actions |
| Reports | Basic complaint decision cards | Dedicated Reports section with review, resolve, and dismiss actions and private findings |
| Activity | No administrator action history | Dedicated searchable activity view plus recent events on the dashboard |
| System health | No dependency display | Admin-only API, HBase, email configuration state, and last check time in More |
| Profile | Display-only name and email status | Name edit and current-password-checked password change |
| Header | Basic title and action icons | Desktop breadcrumb and page title, functional search shortcut to Users, refresh, profile, theme, and logout actions |
| Status display | Plain account/verification text | Separate labeled, tinted email, identity, and account status pills in tables and phone cards |
| Theme choice | Saved on Web only | Saved on Web and Android; Android uses private app preferences |

The interface uses the existing centralized CocoMart green theme, layered light/dark surfaces, gradient headers, and themed Material controls. Charts use only returned backend counts. Failed requests display readable errors and a functional Retry action; section requests load when the section opens. Widget tests covered a 390-pixel phone layout, a 900-pixel intermediate layout, and a 1440-pixel collapsible desktop sidebar and table. Physical-device and live-browser visual review remain outstanding. Secure document preview, announcements, notification inbox, and CSV/PDF controls remain absent because their backing features are not implemented.

Suggested screenshots: dashboard with actual values and undated note; expanded and collapsed desktop sidebar; desktop user table with email and identity states in separate columns; phone user cards and full-screen detail; verification status chips; dedicated listing moderation page; readable error/Retry state. Redact account emails and IDs in shared screenshots.
