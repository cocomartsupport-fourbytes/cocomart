# Profile and registration UI/UX changelog

The brief describes a settings-only account view, notification access inside security, a crowded registration form, and unused space beside the desktop home hero. No current screenshots were attached with this brief, so this assessment is based on the existing widgets and the user's descriptions.

The desktop profile now uses a cover and avatar, activity and about content, and a secondary settings/security column. Android stacks the same information into touch-friendly sections. The edit form groups contact, location, role details, privacy, and preferences. Profile and cover images use green/initial fallbacks and support light and dark themes.

Registration now has five progressive steps, role cards, a review page, and the existing OTP confirmation. The header places search, the shared notification bell, theme, and avatar in order. Desktop uses a notification panel and Android uses a dedicated screen. The home hero expands to use available width while retaining actions and live data.

Key files: `lib/features/dashboard/screens/{account_page,edit_profile_page,public_profile_page,dashboard_view,notifications_page,home_page}.dart`, `lib/features/dashboard/widgets/notification_bell.dart`, `lib/features/auth/screens/register_page.dart`, `lib/features/auth/services/auth_service.dart`, `backend/app.py`, and `scripts/backup_hbase.ps1`.

Recommended evidence: desktop and Android profile header and edit form; all five registration steps and OTP; desktop notification panel and Android notification screen with a real unread item; dark mode; public profile with hidden private contact; full-width home hero. Use test accounts and redact email/contact data in shared screenshots.
