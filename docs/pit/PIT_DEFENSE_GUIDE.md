# CocoMart PIT defense guide

**What is CocoMart?** A marketplace where farmers list coconut products, buyers post demand, and hauling providers advertise transport. Administrators review users, reports and listings.

**Why Flutter?** One Dart frontend builds Android and desktop Web interfaces with shared logic and role-specific layouts.

**Why HBase and Flask?** HBase is the required persistent NoSQL database. Flask translates authenticated JSON requests into HBase REST operations, validates data and enforces ownership. The app never connects to HBase directly. HBase lacks relational foreign keys and cross-row transactions, so the API checks references and still has consistency limits.

**How does remote access work?** Tailscale Serve exposes Flask over a private tailnet HTTPS address. The phone needs Internet and an active Tailscale connection; the computer and HBase/Flask services must stay on. Tailscale does not replace CocoMart login or role checks.

**How are identity and roles verified?** Gmail sends an expiring six-digit code proving control of the address before online account creation. It does not prove the user's business identity; administrators separately review verification requests. Flask checks the current role on protected operations.

**How are the 20 security requirements addressed?** Authentication, identity, roles, owner access, credential recovery, confidentiality, modification protection, least privilege, secure transmission, logout, audit, monitoring, threat safeguards, updates, safe errors, backups, recovery, incidents, privacy responsibilities and revocation are each assessed in [SECURITY_REQUIREMENTS_COMPLIANCE.md](SECURITY_REQUIREMENTS_COMPLIANCE.md). Five have completed code implementation; fifteen remain partial. Avoid saying they are all fully tested.

**How do backups and recovery work?** The script snapshots seven app tables and verifies HBase lists them. It cloned one snapshot into a new isolated table successfully. The snapshots share the host storage; off-host export and full disaster recovery are still needed. A live restore would replace data and was not attempted.

**Do Android and desktop share data?** Yes in the online configuration: both use the same Flask/HBase backend. The optional phone-local mode has its own test data and does not share it.

**What can administrators do?** Review users, identity requests, marketplace listings, complaints and security incidents; change access; inspect activity and actual HBase summary counts. They cannot infer that a valid email means a legitimate farmer.

**What are the present limits?** The host must remain online, physical device end-to-end testing is pending, backup exports are not off-host, monitoring has no automated detection rules, and formal privacy language awaits project-team approval. The matrix states each partial requirement and next action.

## December update

Flutter/Dart own Android and Web UI, navigation, forms, themes, notifications, profiles, and interactions. Flask handles trusted API operations, authentication, authorization, OTP/email, and HBase. Client-side secrets or direct HBase access would weaken security. Demonstrate the new header, profile privacy, registration steps, and real records. The technology audit does not claim instructor approval.
