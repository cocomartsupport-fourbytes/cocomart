# CocoMart

CocoMart is a Flutter Web marketplace with a Flask API and Apache HBase storage. Farmers post coconut and copra products, buyers post demands, and hauling providers post services. Users browse real listings from HBase; the app does not process sales, payments, or bookings.

## Local setup

Read [docs/SETUP_GUIDE.md](docs/SETUP_GUIDE.md). The app uses HBase tables `app_users`, `app_listings`, `app_reports`, `app_email_otps`, and `app_email_rate_limits`; the last two support email verification. Set `FLASK_SECRET_KEY` and `HBASE_REST_URL` in the ignored `backend/.env`, start HBase and Stargate, run Flask from `backend`, then run Flutter Web locally. Gmail SMTP and a separate HMAC secret are required for email delivery; see the [email verification report](docs/EMAIL_VERIFICATION_IMPLEMENTATION_REPORT.md). Flask accepts local Flutter origins on any port by default; set `CORS_ORIGINS` for other origins.

The API uses signed one hour tokens held in browser memory. A refresh returns to login. The selected light or dark theme is saved in browser storage. Farmer prices are listed asking prices, not transaction or official prices.

For audit results and known limits, see [docs/FINAL_AUDIT.md](docs/FINAL_AUDIT.md), [docs/FEATURE_STATUS_REPORT.md](docs/FEATURE_STATUS_REPORT.md), and the email verification report. Administrator text review, listing reports, and an approximate listing map are available. Email ownership verification is implemented but real Gmail delivery remains untested until SMTP credentials are configured. Secure document review, image uploads, and a full live browser walkthrough remain open.
