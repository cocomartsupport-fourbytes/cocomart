import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:copramart/core/theme/theme_controller.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/dashboard/widgets/coco_sidebar.dart';
import 'package:copramart/features/dashboard/widgets/notification_bell.dart';
import 'package:copramart/features/marketplace/screens/search_location_page.dart';
import 'package:copramart/features/marketplace/services/device_location.dart';
import 'package:copramart/features/marketplace/widgets/map_canvas.dart';

class LocationsPage extends StatefulWidget {
  const LocationsPage({super.key, required this.auth});
  final AuthService auth;
  @override
  State<LocationsPage> createState() => _LocationsPageState();
}

class _LocationsPageState extends State<LocationsPage> {
  static const forest = Color(0xFF064E3B);
  static const emerald = Color(0xFF16A34A);
  static const lime = Color(0xFFA3E635);
  final map = MapController();
  final query = TextEditingController();
  final municipality = TextEditingController();
  final barangay = TextEditingController();
  LatLng? origin, device, mapCenter;
  double? accuracy;
  String category = 'all', sortBy = 'nearest';
  String? error, selectedId;
  int radius = 10, total = 0, searchEpoch = 0;
  bool verified = false, loading = false, locating = false, mapMoved = false;
  List<Map<String, dynamic>> results = [];

  @override
  void initState() {
    super.initState();
    if (!AuthService.isOffline) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) useDevice();
      });
    }
  }

  @override
  void dispose() {
    map.dispose(); query.dispose(); municipality.dispose(); barangay.dispose();
    super.dispose();
  }

  Future<void> useDevice() async {
    final approved = await showDialog<bool>(context: context, builder: (dialog) =>
      AlertDialog(title: const Text('Find markets near this device?'),
        content: const Text('CocoMart uses your location for this search only. It is not saved to your profile or shared with other users.'),
        actions: [TextButton(onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Choose on map instead')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Use my location'))]));
    if (approved != true || !mounted) return;
    setState(() { locating = true; error = null; });
    try {
      final position = await const DeviceLocationService().getCurrent();
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() { device = point; origin = point;
        accuracy = position.accuracyMeters; mapMoved = false; });
      map.move(point, 13);
      await searchNearby();
    } on DeviceLocationException catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  Future<void> chooseLocation() async {
    final chosen = await Navigator.of(context).push<SearchLocationSelection>(
      MaterialPageRoute(builder: (_) => SearchLocationPage(initial: origin,
        municipality: municipality.text, barangay: barangay.text)));
    if (!mounted || chosen == null) return;
    setState(() { origin = chosen.point; mapMoved = false; error = null;
      municipality.text = chosen.municipality;
      barangay.text = chosen.barangay; });
    map.move(chosen.point, 13);
    searchNearby();
  }

  void searchThisArea() {
    setState(() { origin = mapCenter ?? map.camera.center;
      mapMoved = false; selectedId = null; });
    searchNearby();
  }

  void clearFilters() {
    setState(() { category = 'all'; radius = 10; verified = false;
      sortBy = 'nearest'; query.clear(); municipality.clear(); barangay.clear(); });
    searchNearby();
  }

  Future<void> searchNearby() async {
    if (origin == null || AuthService.isOffline) return;
    final epoch = ++searchEpoch;
    setState(() { loading = true; error = null; });
    try {
      final data = await widget.auth.request('/api/nearby', authorized: true,
        body: {'latitude': '${origin!.latitude}', 'longitude': '${origin!.longitude}',
          'radius_km': '$radius', 'category': category, 'q': query.text.trim(),
          'municipality': municipality.text.trim(),
          'barangay': barangay.text.trim(), 'verified': '$verified'});
      if (!mounted || epoch != searchEpoch) return;
      setState(() { results = (data['results'] as List).cast<Map<String, dynamic>>();
        total = data['total'] as int? ?? results.length; selectedId = null; });
    } on AuthException catch (e) {
      if (mounted && epoch == searchEpoch) setState(() => error = e.message);
    } finally {
      if (mounted && epoch == searchEpoch) setState(() => loading = false);
    }
  }

  List<Map<String, dynamic>> get sortedResults {
    final sorted = [...results];
    if (sortBy == 'recent') {
      sorted.sort((a, b) => '${b['updated_at'] ?? ''}'.compareTo(
        '${a['updated_at'] ?? ''}'));
    }
    return sorted;
  }

  int get filterCount => (category != 'all' ? 1 : 0) + (radius != 10 ? 1 : 0) +
    (verified ? 1 : 0) + (municipality.text.isNotEmpty ? 1 : 0) +
    (barangay.text.isNotEmpty ? 1 : 0);

  String distance(Map<String, dynamic> item) {
    final km = (item['distance_km'] as num).toDouble();
    return km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(1)} km';
  }

  String roleLabel(Map<String, dynamic> item) => switch (item['role']) {
    'buyer' => 'Coprahan / Buyer',
    'hauler' => 'Hauling Service',
    _ => 'Farmer / Seller',
  };

  Color roleColor(Map<String, dynamic> item) => switch (item['role']) {
    'buyer' => Colors.blue.shade700,
    'hauler' => Colors.deepOrange,
    _ => emerald,
  };

  IconData roleIcon(Map<String, dynamic> item) => switch (item['role']) {
    'buyer' => Icons.storefront_rounded,
    'hauler' => Icons.local_shipping_rounded,
    _ => Icons.eco_rounded,
  };

  Future<void> directions(Map<String, dynamic> item) async {
    if (item['visibility'] != 'exact') {
      final accepted = await showDialog<bool>(context: context, builder: (dialog) =>
        AlertDialog(title: const Text('Approximate area only'),
          content: const Text('This pin is an approximate area, not a confirmed pickup point. Ask the owner for the exact destination before travel.'),
          actions: [TextButton(onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Open approximate area'))]));
      if (accepted != true) return;
    }
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1', 'destination': '${item['latitude']},${item['longitude']}',
      'travelmode': 'driving',
    });
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open Google Maps.')));
    }
  }

  void selectResult(Map<String, dynamic> item) {
    setState(() => selectedId = '${item['id']}');
    map.move(LatLng((item['latitude'] as num).toDouble(),
      (item['longitude'] as num).toDouble()), 15);
  }

  void openDetails(Map<String, dynamic> item) {
    selectResult(item);
    showModalBottomSheet<void>(context: context, isScrollControlled: true,
      showDragHandle: true, builder: (sheet) => SafeArea(child: Padding(
        padding: const EdgeInsets.all(20), child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item['name']?.toString() ?? 'Marketplace member',
                style: Theme.of(sheet).textTheme.titleLarge),
              Text('${roleLabel(item)} · ${distance(item)} straight-line'),
              if ((item['title'] ?? '').toString().isNotEmpty) Text('${item['title']}'),
              if ((item['quantity'] ?? '').toString().isNotEmpty)
                Text('Quantity: ${item['quantity']} ${item['unit'] ?? ''}'),
              if ((item['price'] ?? '').toString().isNotEmpty)
                Text('Listed price: ₱${item['price']}'),
              if ((item['rate'] ?? '').toString().isNotEmpty)
                Text('Hauling rate: ₱${item['rate']} per ${item['rate_basis']}'),
              if ((item['capacity'] ?? '').toString().isNotEmpty)
                Text('Carrying capacity: ${item['capacity']} kg'),
              if ((item['vehicle_types'] ?? '').toString().isNotEmpty)
                Text('Vehicle: ${item['vehicle_types']}'),
              if ((item['service_areas'] ?? '').toString().isNotEmpty)
                Text('Service areas: ${item['service_areas']}'),
              Text(item['verification_status'] == 'verified'
                ? 'Verified by administrator' : 'Not administrator verified'),
              if ((item['location_description'] ?? '').toString().isNotEmpty)
                Text('${item['location_description']}'),
              Text(item['visibility'] == 'exact'
                ? 'Public business or pickup point' : 'Approximate area'),
              if ((item['contact_number'] ?? '').toString().isNotEmpty)
                SelectableText('Public contact: ${item['contact_number']}'),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton.icon(onPressed: () {
                  Navigator.pop(sheet);
                  Navigator.of(context).pushNamed('/public-profile',
                    arguments: item['profile_id']);
                }, icon: const Icon(Icons.person_outline),
                  label: const Text('View profile')),
                if ((item['listing_id'] ?? '').toString().isNotEmpty)
                  OutlinedButton.icon(onPressed: () {
                    Navigator.pop(sheet);
                    Navigator.of(context).pushNamed(switch (item['role']) {
                      'buyer' => '/demands', 'hauler' => '/hauling', _ => '/farmers',
                    }, arguments: {'query': item['title']});
                  }, icon: const Icon(Icons.list), label: const Text('View listings')),
                FilledButton.icon(onPressed: () { Navigator.pop(sheet); directions(item); },
                  icon: const Icon(Icons.directions), label: const Text('Directions')),
              ]),
            ])))));
  }

  Widget searchBox() => TextField(controller: query,
    textInputAction: TextInputAction.search, onSubmitted: (_) => searchNearby(),
    decoration: InputDecoration(prefixIcon: const Icon(Icons.search),
      hintText: 'Search places, products or services', isDense: true,
      suffixIcon: IconButton(onPressed: searchNearby, tooltip: 'Search',
        icon: const Icon(Icons.arrow_forward_rounded))));

  Widget categories() => SingleChildScrollView(scrollDirection: Axis.horizontal,
    child: Row(children: [for (final (value, label, icon) in [
      ('all', 'All Places', Icons.grid_view_rounded),
      ('buyer', 'Coprahans / Buyers', Icons.storefront_rounded),
      ('farmer', 'Farmers / Sellers', Icons.eco_rounded),
      ('hauler', 'Hauling Services', Icons.local_shipping_rounded),
    ]) Padding(padding: const EdgeInsets.only(right: 7), child: ChoiceChip(
      avatar: Icon(icon, size: 18, color: category == value ? forest :
        Theme.of(context).colorScheme.primary),
      label: Text(label), selected: category == value, selectedColor: lime,
      onSelected: (_) { setState(() => category = value); searchNearby(); }))]));

  Future<void> advancedFilters() async {
    var draftRadius = radius;
    var draftVerified = verified;
    var draftCategory = category;
    final draftMunicipality = TextEditingController(text: municipality.text);
    final draftBarangay = TextEditingController(text: barangay.text);
    await showModalBottomSheet<void>(context: context, isScrollControlled: true,
      showDragHandle: true, builder: (sheet) => StatefulBuilder(builder: (sheet, update) =>
        SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(20, 4, 20,
          MediaQuery.viewInsetsOf(sheet).bottom + 20), child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text('Advanced filters',
                style: Theme.of(sheet).textTheme.titleLarge)),
                IconButton(onPressed: () => Navigator.pop(sheet), tooltip: 'Close',
                  icon: const Icon(Icons.close))]),
              Text('$filterCount currently applied'),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(initialValue: draftCategory,
                decoration: const InputDecoration(labelText: 'Marketplace category'),
                items: const [DropdownMenuItem(value: 'all', child: Text('All Places')),
                  DropdownMenuItem(value: 'buyer', child: Text('Coprahans / Buyers')),
                  DropdownMenuItem(value: 'farmer', child: Text('Farmers / Sellers')),
                  DropdownMenuItem(value: 'hauler', child: Text('Hauling Services'))],
                onChanged: (value) { if (value != null) update(() => draftCategory = value); }),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(initialValue: draftRadius,
                decoration: const InputDecoration(labelText: 'Search radius'),
                items: [1, 5, 10, 20, 50].map((value) => DropdownMenuItem(
                  value: value, child: Text('$value km'))).toList(),
                onChanged: (value) { if (value != null) update(() => draftRadius = value); }),
              SwitchListTile(contentPadding: EdgeInsets.zero, value: draftVerified,
                title: const Text('Verified accounts only'),
                onChanged: (value) => update(() => draftVerified = value)),
              TextField(controller: draftMunicipality,
                decoration: const InputDecoration(labelText: 'Municipality or city')),
              const SizedBox(height: 10),
              TextField(controller: draftBarangay,
                decoration: const InputDecoration(labelText: 'Barangay')),
              const SizedBox(height: 18),
              Row(children: [TextButton(onPressed: () {
                Navigator.pop(sheet); clearFilters();
              }, child: const Text('Reset filters')),
                const Spacer(), FilledButton(onPressed: () {
                  setState(() { category = draftCategory; radius = draftRadius;
                    verified = draftVerified;
                    municipality.text = draftMunicipality.text.trim();
                    barangay.text = draftBarangay.text.trim(); });
                  Navigator.pop(sheet); searchNearby();
                }, child: const Text('Apply filters'))]),
            ]))))));
    draftMunicipality.dispose(); draftBarangay.dispose();
  }

  Widget toolbar() => Column(crossAxisAlignment: CrossAxisAlignment.start,
    children: [categories(), const SizedBox(height: 7),
      Wrap(spacing: 8, runSpacing: 5, crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ActionChip(avatar: const Icon(Icons.radar, size: 18),
            label: Text('$radius km radius'), onPressed: advancedFilters),
          if (verified) InputChip(label: const Text('Verified only'),
            onDeleted: () { setState(() => verified = false); searchNearby(); }),
          if (municipality.text.isNotEmpty) InputChip(label: Text(municipality.text),
            onDeleted: () { setState(municipality.clear); searchNearby(); }),
          if (barangay.text.isNotEmpty) InputChip(label: Text(barangay.text),
            onDeleted: () { setState(barangay.clear); searchNearby(); }),
          OutlinedButton.icon(onPressed: chooseLocation,
            icon: const Icon(Icons.place_outlined), label: const Text('Choose on map')),
          OutlinedButton.icon(onPressed: advancedFilters, icon: const Icon(Icons.tune),
            label: Text(filterCount == 0 ? 'Filters' : 'Filters ($filterCount)')),
          if (filterCount > 0 || query.text.isNotEmpty)
            TextButton(onPressed: clearFilters, child: const Text('Clear filters')),
        ]),
    ]);

  Widget status() {
    final label = locating ? 'Locating your device…' : device != null && origin == device
      ? accuracy != null && accuracy! > 100
        ? 'Approximate location detected' : 'Current location detected'
      : origin != null ? 'Manual search location selected'
      : error?.contains('services') == true ? 'Location services disabled'
      : error?.contains('permission') == true ? 'Location permission required'
      : error != null ? 'Unable to detect location' : 'Choose a search location';
    return Tooltip(message: accuracy == null ? label :
      '$label — device accuracy about ${accuracy!.round()} meters',
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(device != null && origin == device ? Icons.my_location : Icons.place,
          size: 17, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 6), Text(label, style: const TextStyle(fontSize: 12)),
        if (locating) const Padding(padding: EdgeInsets.only(left: 8),
          child: SizedBox(width: 14, height: 14,
            child: CircularProgressIndicator(strokeWidth: 2))),
      ]));
  }

  Widget banner({required bool desktop}) => Container(
    width: double.infinity, padding: EdgeInsets.symmetric(
      horizontal: desktop ? 20 : 16, vertical: desktop ? 14 : 12),
    decoration: BoxDecoration(borderRadius: BorderRadius.circular(20),
      gradient: const LinearGradient(colors: [forest, emerald])),
    child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12, runSpacing: 8, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('COCOMART NEARBY', style: TextStyle(color: lime,
            fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.4)),
          Text('Explore your local market', style: TextStyle(color: Colors.white,
            fontSize: desktop ? 23 : 19, fontWeight: FontWeight.w800)),
          const Text('Find nearby coprahans, farmers, and hauling services.',
            style: TextStyle(color: Color(0xFFE1F8E8), fontSize: 12)),
        ]),
        FilledButton.icon(onPressed: locating ? null : useDevice,
          style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: forest),
          icon: const Icon(Icons.my_location), label: const Text('Use my current location')),
      ]));

  Widget mapView() => Stack(children: [
    MapCanvas(controller: map, initialCenter: origin ?? const LatLng(12.8797, 121.7740),
      initialZoom: origin == null ? 5 : 12, devicePoint: device,
      accuracyMeters: accuracy, selectedPoint: origin,
      highlightedPinId: selectedId,
      onTap: (_) => setState(() { mapCenter = map.camera.center; mapMoved = true; }),
      onPositionChanged: (camera, gesture) {
        mapCenter = camera.center;
        if (gesture && !mapMoved) setState(() => mapMoved = true);
      },
      pins: [for (final item in results) MarketplacePin(id: '${item['id']}',
        point: LatLng((item['latitude'] as num).toDouble(),
          (item['longitude'] as num).toDouble()),
        role: item['role'] as String, label: item['name'] as String,
        onPressed: () => openDetails(item))]),
    Positioned(right: 12, top: 12, child: Column(children: [
      _MapControl(Icons.add, 'Zoom in', () => map.move(map.camera.center,
        (map.camera.zoom + 1).clamp(3, 18).toDouble())),
      const SizedBox(height: 7),
      _MapControl(Icons.remove, 'Zoom out', () => map.move(map.camera.center,
        (map.camera.zoom - 1).clamp(3, 18).toDouble())),
      const SizedBox(height: 7),
      _MapControl(Icons.my_location, 'Recenter on current location',
        device == null ? null : () => map.move(device!, 13)),
    ])),
    if (mapMoved) Positioned(top: 12, left: 12, child: FilledButton.icon(
      onPressed: searchThisArea, icon: const Icon(Icons.search),
      label: const Text('Search this area'))),
    Positioned(left: 12, bottom: 34, child: Material(elevation: 3,
      borderRadius: BorderRadius.circular(12), color: Theme.of(context).colorScheme.surface,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.circle, size: 11, color: Colors.blue), Text(' Buyer  ', style: TextStyle(fontSize: 11)),
          Icon(Icons.circle, size: 11, color: emerald), Text(' Farmer  ', style: TextStyle(fontSize: 11)),
          Icon(Icons.circle, size: 11, color: Colors.deepOrange), Text(' Hauler', style: TextStyle(fontSize: 11)),
        ])))),
  ]);

  Widget resultCard(Map<String, dynamic> item) {
    final selected = selectedId == '${item['id']}';
    final verifiedItem = item['verification_status'] == 'verified';
    final title = '${item['title'] ?? ''}'.trim();
    return Card(color: selected ? Theme.of(context).colorScheme.primaryContainer : null,
      margin: const EdgeInsets.only(bottom: 9),
      child: InkWell(onTap: () => openDetails(item), borderRadius: BorderRadius.circular(18),
        child: Padding(padding: const EdgeInsets.all(12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [CircleAvatar(backgroundColor: roleColor(item),
              backgroundImage: '${item['profile_photo'] ?? ''}'.isEmpty ? null :
                NetworkImage('${AuthService.baseUrl}/api/profile-images/${item['profile_id']}/avatar?v=${item['profile_photo']}'),
              child: '${item['profile_photo'] ?? ''}'.isEmpty ?
                Icon(roleIcon(item), color: Colors.white) : null),
              const SizedBox(width: 10), Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${item['name'] ?? 'Member'}', maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                  Text(roleLabel(item), style: TextStyle(fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant)),
                ])),
              if (verifiedItem) const Tooltip(message: 'Verified by administrator',
                child: Icon(Icons.verified, color: emerald, size: 19)),
            ]),
            if (title.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 9),
              child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700))),
            if ((item['quantity'] ?? '').toString().isNotEmpty)
              Text('${item['quantity']} ${item['unit'] ?? ''} available/needed'),
            if ((item['price'] ?? '').toString().isNotEmpty)
              Text('Listed price: ₱${item['price']}'),
            if ((item['capacity'] ?? '').toString().isNotEmpty)
              Text('Capacity: ${item['capacity']} kg'),
            if ((item['rate'] ?? '').toString().isNotEmpty)
              Text('Rate: ₱${item['rate']} / ${item['rate_basis'] ?? 'trip'}'),
            if ((item['vehicle_types'] ?? '').toString().isNotEmpty)
              Text('Vehicle: ${item['vehicle_types']}'),
            const SizedBox(height: 7),
            Row(children: [Icon(Icons.place_outlined, size: 15,
              color: Theme.of(context).colorScheme.primary), const SizedBox(width: 3),
              Expanded(child: Text([
                if ('${item['barangay'] ?? ''}'.isNotEmpty) '${item['barangay']}',
                if ('${item['municipality'] ?? ''}'.isNotEmpty) '${item['municipality']}',
              ].join(', ').isEmpty ? 'Shared marketplace area' : [
                if ('${item['barangay'] ?? ''}'.isNotEmpty) '${item['barangay']}',
                if ('${item['municipality'] ?? ''}'.isNotEmpty) '${item['municipality']}',
              ].join(', '), maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12))),
              Text(distance(item), style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 5),
            Text(verifiedItem ? 'Administrator verified' : 'Not administrator verified',
              style: TextStyle(fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]))));
  }

  Widget resultList({ScrollController? controller}) => ListView(
    controller: controller, padding: const EdgeInsets.all(12), children: [
      if (controller != null) Center(child: Container(width: 42, height: 4,
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.outline,
          borderRadius: BorderRadius.circular(4)))),
      Row(children: [Expanded(child: Text('Nearby Places',
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800))),
        Text('$total result${total == 1 ? '' : 's'}')]),
      const SizedBox(height: 3),
      Text('Distances are straight-line estimates.', style: TextStyle(fontSize: 11,
        color: Theme.of(context).colorScheme.onSurfaceVariant)),
      const SizedBox(height: 9),
      DropdownButtonFormField<String>(initialValue: sortBy,
        decoration: const InputDecoration(labelText: 'Sort', isDense: true),
        items: const [DropdownMenuItem(value: 'nearest', child: Text('Nearest first')),
          DropdownMenuItem(value: 'recent', child: Text('Recently updated'))],
        onChanged: (value) { if (value != null) setState(() => sortBy = value); }),
      const SizedBox(height: 9),
      if (loading) const LinearProgressIndicator(),
      if (error != null) Card(child: Padding(padding: const EdgeInsets.all(14),
        child: Column(children: [Icon(Icons.wifi_off_rounded,
          color: Theme.of(context).colorScheme.error),
          Text(error!, textAlign: TextAlign.center),
          TextButton(onPressed: searchNearby, child: const Text('Retry search'))]))),
      if (origin == null && !loading) _EmptyPrompt(
        icon: Icons.location_searching, title: 'Where would you like to explore?',
        message: 'Use this device or choose a point on the map to find local markets.',
        actions: [OutlinedButton(onPressed: chooseLocation,
          child: const Text('Choose on map'))]),
      if (origin != null && !loading && error == null && results.isEmpty)
        _EmptyPrompt(icon: Icons.map_outlined, title: 'No nearby listings yet.',
          message: 'No eligible shared marketplace locations match this area and your filters.',
          actions: [
            OutlinedButton(onPressed: clearFilters, child: const Text('Clear filters')),
            OutlinedButton(onPressed: chooseLocation,
              child: const Text('Choose another location')),
            if (radius < 50) TextButton(onPressed: () {
              setState(() => radius = [1, 5, 10, 20, 50].firstWhere((x) => x > radius));
              searchNearby();
            }, child: const Text('Expand search radius')),
            if (verified) TextButton(onPressed: () {
              setState(() => verified = false); searchNearby();
            }, child: const Text('Include unverified')),
          ]),
      for (final item in sortedResults) resultCard(item),
    ]);

  Widget desktopSidebar() => CocoSidebar(items: [
    CocoNavItem('Home', Icons.home_outlined, () => Navigator.of(context).pushNamed('/home')),
    CocoNavItem('Farmer marketplace', Icons.storefront_outlined,
      () => Navigator.of(context).pushNamed('/farmers')),
    CocoNavItem('Buyer demands', Icons.shopping_bag_outlined,
      () => Navigator.of(context).pushNamed('/demands')),
    CocoNavItem('Compare hauling', Icons.local_shipping_outlined,
      () => Navigator.of(context).pushNamed('/hauling')),
    CocoNavItem('Explore Nearby', Icons.location_on_outlined, null, selected: true),
    CocoNavItem('Profile', Icons.person_outline,
      () => Navigator.of(context).pushNamed('/profile')),
  ], onLogout: () async {
    await widget.auth.logoutRemote();
    if (mounted) Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
  });

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 1060;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(appBar: desktop ? null : AppBar(title: const Text('Explore Nearby'),
      actions: [NotificationBell(auth: widget.auth),
        IconButton(onPressed: toggleTheme, tooltip: 'Toggle theme',
          icon: const Icon(Icons.brightness_6_outlined))]),
      body: SafeArea(child: Row(children: [
        if (desktop) SizedBox(width: 250, child: desktopSidebar()),
        Expanded(child: AuthService.isOffline
          ? const Center(child: Text('Nearby discovery needs the shared online CocoMart server.'))
          : Container(color: dark ? const Color(0xFF0B1510) : const Color(0xFFF4F9F5),
            padding: EdgeInsets.all(desktop ? 16 : 8), child: Column(children: [
              if (desktop) Row(children: [
                const Expanded(child: Text('Marketplace discovery',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19))),
                SizedBox(width: 330, child: searchBox()),
                const SizedBox(width: 8), NotificationBell(auth: widget.auth, desktop: true),
                IconButton(onPressed: toggleTheme, tooltip: 'Toggle theme',
                  icon: const Icon(Icons.brightness_6_outlined)),
                IconButton(onPressed: () => Navigator.of(context).pushNamed('/profile'),
                  tooltip: 'Profile', icon: const Icon(Icons.person_outline)),
              ]),
              if (desktop) const SizedBox(height: 10),
              banner(desktop: desktop),
              const SizedBox(height: 8),
              if (!desktop) ...[searchBox(), const SizedBox(height: 5)],
              SizedBox(height: desktop ? 92 : 83,
                child: SingleChildScrollView(child: toolbar())),
              Row(children: [Expanded(child: status()),
                if (error != null && device == null) TextButton(
                  onPressed: chooseLocation, child: const Text('Choose manually'))]),
              if (loading) const LinearProgressIndicator(minHeight: 2),
              const SizedBox(height: 6),
              Expanded(child: desktop ? Row(children: [
                SizedBox(width: 340, child: Material(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias, child: resultList())),
                const SizedBox(width: 10), Expanded(child: mapView()),
              ]) : Stack(children: [
                Positioned.fill(child: mapView()),
                DraggableScrollableSheet(initialChildSize: 0.36,
                  minChildSize: 0.16, maxChildSize: 0.86, snap: true,
                  builder: (context, controller) => Material(
                    elevation: 10, borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(20)), clipBehavior: Clip.antiAlias,
                    child: resultList(controller: controller))),
              ])),
            ]))),
      ])));
  }
}

class _MapControl extends StatelessWidget {
  const _MapControl(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(elevation: 4,
    borderRadius: BorderRadius.circular(14), color: Theme.of(context).colorScheme.surface,
    child: IconButton(onPressed: onTap, tooltip: label, icon: Icon(icon)));
}

class _EmptyPrompt extends StatelessWidget {
  const _EmptyPrompt({required this.icon, required this.title,
    required this.message, required this.actions});
  final IconData icon;
  final String title, message;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 8),
    child: Column(children: [
      Container(width: 74, height: 74, decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(23)),
        child: Icon(icon, size: 36, color: Theme.of(context).colorScheme.primary)),
      const SizedBox(height: 13),
      Text(title, textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 5),
      Text(message, textAlign: TextAlign.center),
      const SizedBox(height: 13),
      Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 5,
        children: actions),
    ]));
}
