# Registration redesign

The previous registration presented account information in one form. The Flutter flow now has five steps: account details, role selection, essential contact and role information, location, and review. Each step retains entered values when navigating backward. The review omits the password and requires privacy and terms acknowledgement. Public admin registration remains unavailable.

Step one validates first and last name, email, matching passwords, and the existing strong password policy. Role cards explain farmer, buyer, and hauling provider choices. Optional farm, business, service, and location details can be completed later. The existing email OTP flow remains the final account creation gate; Flask validates the profile payload and stores it with the pending OTP record until verification. It writes profile fields only when creating the user row.

The UI has progress guidance, password visibility, responsive desktop width, and Android keyboard handling. The backend continues to reject duplicate emails and invalid role or password values. The user enters province, municipality, and barangay manually, with optional validated approximate map coordinates; a vetted dependent location dataset and visual point picker have not been integrated. No background location permission is requested.

Backend registration and OTP tests are part of the regression suite. Flutter widget tests cover navigation and validation. See `TESTING_REPORT.md` for the current test result; physical phone entry is still a manual check.
