# CocoMart system overview

CocoMart is a local Flutter Web marketplace for coconut and copra farmers, buyers, and hauling providers. It helps users publish asking prices, purchasing needs, and transport offers. It does not process sales or bookings.

## Users and modules

| Role | Current functions |
| --- | --- |
| Farmer | Register, sign in, post and manage products, browse demands and hauling, compare asking prices, estimate earnings, use map |
| Buyer | Register, sign in, browse products, post and manage demands, use map |
| Hauling provider | Register, sign in, post and manage services |
| Administrator | Review accounts, verification requests and reports; change roles and account status; view actual counts |

Flutter calls an authenticated Flask API. Flask stores accounts in HBase `app_users`, listings in `app_listings`, and complaints in `app_reports` through Stargate. Tokens are signed and held in browser memory. Product prices are farmer asking prices, demand prices are optional buyer offers, and hauling rates retain their stated basis. Optional approximate coordinates are rounded server-side to two decimals; the map uses OpenStreetMap tiles and straight-line distances. Coordinates and area labels are user supplied, not independently verified.

Verification is a text statement reviewed by an administrator; it is not secure document-based identity proof. Reports are tied to listings, and administrative notes are hidden from ordinary users. HBase and external tile availability are runtime dependencies.

The system excludes payments, bookings, delivery tracking, transaction prices, and official market feeds.
