# CocoMart user manual

## Everyone

Create an account with your real name and role, then sign in. Use the home actions to open a market section. Use the theme button on the home screen or profile to switch light and dark mode. Sign out from the profile or home navigation. A refresh currently signs you out because the session token is held only in memory.

From your profile, select **Request verification** and briefly describe your activity. An administrator can approve or reject it; a rejection reason appears in your profile. Do not enter ID numbers or upload private documents. To flag a listing, select **Report** on its card, choose a concern, and describe it. Your profile shows the status of reports you submitted.

## Farmers

Open **Farmer marketplace** and select **Post listing**. Enter the product, quantity, kg or sack, asking price per chosen unit, and approximate barangay or area. If listing sacks, you may enter estimated kg per sack. Your own cards have Edit and Remove actions. Open **Buyer demands** to see purchasing needs and **Compare hauling** to view transport offers. Listed prices are asking prices, not confirmed sales. Open **Prices and earnings** to compare available farmer asking prices for one product and unit. Enter quantity, price, and selling expenses for two opportunities to estimate earnings; this is not actual profit.

To appear on the map, optionally enter both latitude and longitude for a public approximate barangay center in the listing editor. Do not enter a home address. Open **Locations**, filter listing types, tap a pin for details, or enter your own approximate coordinates and select **Find nearby**. Distances are straight-line estimates.

## Buyers

Browse **Farmer marketplace** and search by product, owner, or area. Open **Buyer demands** and select **Post listing** to describe the product and quantity you need. An offered price is optional. Edit or close your own demand from its card. You may add an approximate purchasing-area center for a map pin.

## Hauling providers

Open **My hauling services**, select **Post listing**, and enter vehicle name, carrying capacity, rate basis, and approximate service area. A rate is optional when marked negotiable. You may add approximate coordinates for the service area. Update availability or remove the listing when it no longer applies. The app does not book trips.

## Administrators

Sign in with an administrator account to review registered accounts, pending verification requests, and user reports. Approve or reject verification requests; include a reason when rejecting. Set reports under review, resolved, or dismissed with a private note. Suspend or reactivate accounts, change roles, and see actual user/listing/report totals. CSV/PDF exports and audit logs are not available yet.

## Important limits

Contact details entered on a listing are public to signed-in users; use a business contact when possible. Coordinates are rounded to two decimals but are supplied by users and may be wrong. Map tiles require internet access. There are no road routes, payments, or transaction guarantees. HBase must be running for account and listing data to persist.

# Registration and email confirmation

Enter an email inbox you can access and a strong password. The registration form checks the address format, and CocoMart reports if the address is already registered. Select **Send verification code**, then enter the six-digit code delivered to your inbox. The account is created only after the correct code is entered within five minutes. A correctly formatted address alone does not establish that the inbox exists. Existing accounts created before this registration change can still verify their email in **Profile → Account Security**.

New passwords need 12–128 characters, including an uppercase letter, a lowercase letter, a number, and a symbol. Spaces are not accepted. The app and server both reject weaker passwords.

In the standalone Android offline build, create a new account on the phone and use it without internet. Email confirmation is unavailable offline. Phone accounts and listings are stored only on that phone and do not appear in the web app. See `docs/ANDROID_OFFLINE_TEST_GUIDE.md`.

