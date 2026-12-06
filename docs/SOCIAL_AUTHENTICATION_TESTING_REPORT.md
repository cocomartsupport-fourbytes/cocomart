# Social authentication testing — 6 December 2026

## Automated checks

| Check | Result | Scope |
| --- | --- | --- |
| Python backend suite | 92 passed | Includes mocked provider verification, first-time onboarding, passwordless account creation, role/privacy restrictions, returning subject lookup, existing-email conflict, password-confirmed linking, final-method unlink protection, missing Facebook email OTP start, and HBase index conflict. |
| Flutter analyzer | No issues | Static analysis of Android/Web Dart code and social UI. |
| Flutter widget suite | 42 passed | Includes registration, password, profile, listing, role and the new privacy/OTP dialog behavior. Provider SDK windows are not simulated. |
| Web release build | Passed | Built without provider IDs, so social options remain unavailable. |
| Android debug build | Passed | Uses private Tailscale URL; built without provider IDs. |

## Live checks still required

No Google OAuth Web client, Android client, Meta App ID, Meta Client Token or Meta App Secret was found in the local configuration on 6 December 2026. No Google/Meta developer dashboard was accessible. Therefore **no live Google or Facebook login was performed** on Android or Web. Automated tests use mocked provider responses and cannot prove that provider dashboards accept the private `ts.net` origin, Android package/key hashes, Meta privacy URLs, or reviewer/tester status. No physical phone was connected during this pass.

After the app owner completes the dashboard steps, perform a real login on Android and Web for each provider, a new Farmer/Buyer/Hauler account, a returning account, an existing password account link, a missing Facebook email with OTP, cancellation, a suspended account, unlinking, logout, and password recovery. Confirm light/dark readability and Tailscale access on the phone. Keep any provider token, password, OTP or App Secret out of screenshots and reports.
