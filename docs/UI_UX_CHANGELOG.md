# UI/UX changelog

Previously the home page and farmer marketplace displayed sample records, hauling was an empty page, and branding was inconsistent. The routed marketplace now has search, unit filters where relevant, role based posting, status text, loading/error/empty states, and edit/remove confirmation. The home hero has a forest to emerald gradient and links based on account role. The product list labels prices as farmer posted asking prices.

Theme colors use green surfaces and a deep green dark palette. A theme toggle appears in home navigation, profile, and admin; the web choice is saved locally. Auth form fields now use theme colors. Mobile uses a role-based navigation bar, and the desktop sidebar scrolls at shorter heights. Tests found and fixed dropdown and dialog overflows. A browser-level contrast review remains untested.

The location page now shows an OpenStreetMap tile view for listings with approximate coordinates, role-specific pins, zoom controls, a manually entered nearby origin, and straight-line distance labels. The map keeps attribution visible. Listings without coordinates remain in the marketplace but cannot appear as pins.

Suggested screenshots: login/registration, home by role, product list and editor, demand list, hauling list, price summary and earnings estimator, map pin details, profile verification and report status, admin review queues, and light/dark variants. Capture actual database records or honest empty states, never fabricated transactions.

## Premium marketplace redesign — 2026-12-02

Previous condition: The desktop home had a plain sidebar, broad blank space, a small gradient hero, and shortcut cards without a live market overview. Other routed pages mainly used default headings and cards.

Implemented: The home follows the supplied reference composition: fixed forest-to-emerald sidebar with lime active item, compact greeting and search, coconut image hero, tinted live-data summary cards, quick actions, and separate recent product, demand, and hauling sections. The generated photograph at assets/images/coconut_hero.png is decorative hero imagery, not a listing photo. A reusable BrandPageHeader styles product, demand, hauling, price, map, profile, and admin routes. Login and registration share the coconut imagery on desktop. Central theme tokens define the green, mint, lime, light, and dark palette.

Interaction and layout: Desktop keeps the sidebar fixed while content scrolls. Smaller screens use bottom navigation, stacked content, and wrapping cards. Search chooses a category and pre-fills its marketplace filter. The farmer hero opens the real product editor. Recent-item View details opens the matching filtered marketplace page. Theme choice remains stored in the browser. Home has loading, retry, and empty states. Counts come from authenticated listing API responses; no sample numbers from the reference were copied.

Limits: Listings have no image field or upload API, so recent cards use icons and text. There is no notification API, so no bell was added. A true nearby count needs user location and reliable coordinates; the home labels the combined open count “Market opportunities.” There is no dedicated listing detail route. Custom font assets, elaborate animations, and full browser contrast/device review remain outstanding.

Changed UI files: lib/core/theme/app_theme.dart, lib/core/theme/brand_page_header.dart, lib/features/dashboard/screens/{dashboard_view,home_page,account_page}.dart, lib/features/auth/widgets/auth_components.dart, lib/features/marketplace/screens/{live_listings_page,price_tools_page,locations_page}.dart, lib/features/admin/screens/admin_page.dart, lib/main.dart, pubspec.yaml, assets/images/coconut_hero.png, and test/widget_test.dart.

Screenshot recommendations: Desktop home — “Live CocoMart market summary”; phone home — “Compact navigation and stacked market sections”; light and dark home — “Persisted theme variants”; login/registration — “Branded account entry”; product/demand/hauling — “Live records and role actions”; prices — “Farmer asking price references”; map — “Approximate location pins”; profile — “Verification and report status”; admin — “Review queues and actual counts.” Capture real records or honest empty states.
Marketplace record cards now use themed icon blocks, prominent price or capacity details, status chips, verification markers, and wrapping owner/report actions. Existing listing edit, remove, and report tests still pass.

## Password visibility — 2026-12-03

Sign-in and registration password fields now start hidden and include an accessible Show password / Hide password eye button. Toggling preserves the typed value and uses the same themed input control on phone and desktop layouts.

## Sign-in keyboard submission — 2026-12-03

Pressing Enter while typing the sign-in password now submits the form on the first press. The password input uses Done, the eye button returns focus to the input after a click, and an in-progress sign-in ignores repeated submissions. The eye button still controls visibility by click or keyboard activation when it is explicitly focused.
