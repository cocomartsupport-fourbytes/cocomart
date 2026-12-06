# Security audit report

Date: 5 December 2026. Initial audit found authenticated password change but no forgot-password flow, local-only logout, no in-app incident form or notification storage, and no recorded HBase backup test. Existing strengths included email verification before online account creation, strong password policy, signed tokens, server role checks and private Tailscale HTTPS configuration.

| Finding | Severity | Affected module/root cause | Change and regression evidence | Residual risk |
|---|---|---|---|---|
| No self-service recovery | High | Auth lacked reset endpoints | Purpose-separated one-time reset code; expiry/replay/invalidation tests passed | Live SMTP reset still needs manual check |
| Logout left token valid until expiry | High | Client cleared token only | `/api/logout` rotates `session_version`; old-token test passed | Offline mode differs and is phone-local |
| No independent incident reporting | Medium | Reports required a listing ID | Security incident endpoint/form/admin queue; backend test passed | Evidence attachment and categories limited |
| Limited account event review | Medium | Admin view showed only general audit | Security center filters events/incidents and flags repeated failed sign-ins | Rule untested manually; other patterns and response tracking absent |
| No backup evidence | High | No repeatable script/manifest | Seven native snapshots and isolated clone check completed | Same-host storage; no off-host restore test |
| Incomplete privacy notice | Medium | No in-app safety explanation | Notice linked from signup/profile; widget test passed | Team policy approval required |
| API hardening gaps | Medium | Missing common response headers | `nosniff`, frame, referrer and API no-store headers added; backend tests pass | Independent web security review pending |

Controls to maintain: keep `.env` out of Git; rotate exposed secrets; keep HBase REST bound to trusted host networking; preserve Tailscale access rules and application auth; review audit events; run backups and export them off-host; update Flutter, Python, Android and HBase dependencies after testing. Do not enable public web exposure solely for remote access.

The Python virtual environment was checked with `pip-audit` on 5 December 2026 and returned "No known vulnerabilities found." `flutter pub outdated` reported an older direct `cupertino_icons` version and several older transitive packages; no blind upgrade was made. A package version check is not a vulnerability assessment for Flutter. There was no independent penetration test, live phone security test or off-host disaster recovery test in this pass. The security center shows historical records; it does not classify an event as malicious automatically.
# Social authentication audit addendum — 6 December 2026

The earlier generated-password social registration path was replaced by a restricted onboarding token and passwordless HBase user rows. Google ID tokens are verified with `google-auth`; Facebook access tokens are checked through Meta and bound to the configured App ID. Provider subjects, not email strings, identify returning users. Facebook and non-authoritative Google email claims require a CocoMart OTP before account creation. Linking and unlinking require the existing CocoMart password, and administrator social login is disabled. HBase compare-and-put guards provider-index uniqueness across Flask processes. Remaining risks: provider dashboards and real device/browser sign-in have not been configured or exercised; the private `ts.net` hostname may fail provider domain rules. No provider secret is in Flutter or the repository.

