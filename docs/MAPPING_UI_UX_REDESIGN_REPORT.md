# Explore Nearby UI/UX redesign — 5 December 2026

## Previous UI and changes

The previous page opened without the desktop dashboard sidebar, placed filters in several tall rows, exposed latitude and longitude on the main page, showed a small results list, and used a plain zero-results message. The redesigned desktop page keeps the branded 250 px sidebar and global controls, adds a compact green gradient introduction, groups category chips and filters, places a 340 px independently scrolling results panel on the left, and gives the remaining area to the map. Android keeps the map in the main view with a draggable results sheet, compact app bar, search, horizontal category chips, and touch-sized floating controls. Both layouts use theme colors and preserve OpenStreetMap attribution.

`LocationsPage` remains connected to the existing authenticated `/api/nearby` endpoint. Map pans only reveal **Search this area**; they do not request data until the user taps it. Radius, category, verified, name, municipality, and barangay filters send real backend parameters. The list can sort the returned records by nearest or their actual `updated_at` field. Nearby cards show only returned listing/account data, role icons or public profile images, verification state, distance, and relevant price/quantity/capacity/rate fields. A card or marker centers and highlights its matching pin and opens details with profile/listing/directions actions. Buyer, farmer, hauler, device, and search pins remain visually distinct. Map attribution and tile failure information are retained.

The new search-location page supports device detection, map tapping, dragging the selected red pin, optional area labels, and advanced manual coordinates. Its search point stays in page memory and is never saved as a marketplace pin. Province is an optional label only: no reverse geocoder or province lookup dataset is available. Municipality and barangay are sent to the existing backend filters. Location status uses plain language and keeps accuracy in a tooltip. GPS errors offer manual selection. The saved registration/profile pin and privacy controls are unchanged.

## Why the current map is empty

A read-only aggregate HBase check on 5 December 2026 found **3 active accounts, 0 active shared marketplace pins, 0 eligible active product/demand/hauling listings, and 0 eligible listing coordinates**. The backend correctly returned no candidates; widening a radius or clearing filters cannot create a result. The UI now explains the empty state and offers a new search point, wider radius, and filter actions. No account, coordinate, listing, or verification flag was fabricated. To see a real result, an eligible user must publish an allowed shared marketplace pin or listing and meet the role-specific nearby rules.

## Files and privacy

Main edits: `lib/features/marketplace/screens/locations_page.dart`, `search_location_page.dart`, `location_picker_page.dart`, `widgets/map_canvas.dart`, `lib/features/dashboard/widgets/coco_sidebar.dart`, `backend/app.py`, `backend/test_locations.py`, `test/marketplace_test.dart`. The read-only aggregate diagnostic is `backend/diagnose_nearby.py`.

The backend still excludes private and suspended accounts, requires eligible listing status, rounds approximate coordinates, and enforces role/admin permissions. A precise saved pickup description is no longer attached to a farmer listing shown at an approximate listing point. The API now includes public profile-photo identifiers and real update times for card images and sorting. Directions still warn before opening an approximate destination. No background location tracking or automatic device-position publication was added.

## Verification and limits

Final checks: 79 backend tests and 36 Flutter tests passed; `flutter analyze` found no issues; Web release and Android debug builds succeeded. The desktop and phone widget layouts, manual search, filters, empty state, and Search This Area were exercised with test data. Physical Android GPS, browser permission flow, tile loading, external directions, and drag behavior on a real touch screen still require manual acceptance. No screenshots were captured in this pass.
