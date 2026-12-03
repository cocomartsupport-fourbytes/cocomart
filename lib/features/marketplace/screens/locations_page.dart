import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:copramart/core/theme/brand_page_header.dart';
import 'package:copramart/features/auth/services/auth_service.dart';
import 'package:copramart/features/marketplace/models/map_math.dart';
import 'package:copramart/features/marketplace/utils/open_link_stub.dart' if (dart.library.js_interop) 'package:copramart/features/marketplace/utils/open_link_web.dart' as links;

class LocationsPage extends StatefulWidget {
  const LocationsPage({super.key, required this.auth});
  final AuthService auth;
  @override
  State<LocationsPage> createState() => _LocationsPageState();
}

class _LocationsPageState extends State<LocationsPage> {
  late Future<Map<String, dynamic>> data;
  final latitude = TextEditingController();
  final longitude = TextEditingController();
  MapPoint? origin;
  String role = 'all';
  String? error;
  int zoomAdjustment = 0;

  @override
  void initState() {
    super.initState();
    data = widget.auth.request('/api/listings', authorized: true);
  }

  void refresh() {
    final next = widget.auth.request('/api/listings', authorized: true);
    setState(() { data = next; });
  }

  @override
  void dispose() {
    latitude.dispose();
    longitude.dispose();
    super.dispose();
  }

  void setOrigin() {
    final lat = double.tryParse(latitude.text.trim());
    final lon = double.tryParse(longitude.text.trim());
    if (lat == null || lon == null || !lat.isFinite || !lon.isFinite || lat.abs() > 85 || lon.abs() > 180) {
      setState(() => error = 'Enter a valid approximate latitude and longitude.');
      return;
    }
    setState(() { origin = MapPoint(lat, lon); error = null; });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nearby map'), actions: [IconButton(onPressed: refresh, tooltip: 'Refresh map', icon: const Icon(Icons.refresh))]),
    body: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1050), child: FutureBuilder<Map<String, dynamic>>(
      future: data,
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: ListTile(title: Text('Could not load listings: ${snapshot.error}'), trailing: TextButton(onPressed: refresh, child: const Text('Retry'))));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final all = (snapshot.data!['listings'] as List).cast<Map<String, dynamic>>();
        final located = all.where((item) => listingPoint(item) != null && (role == 'all' || item['type'] == role)).toList();
        located.sort((a, b) {
          if (origin == null) return ('${a['title']}').compareTo('${b['title']}');
          return straightLineKm(origin!, listingPoint(a)!).compareTo(straightLineKm(origin!, listingPoint(b)!));
        });
        return ListView(padding: const EdgeInsets.all(20), children: [
          const BrandPageHeader(title: 'Locations & map', subtitle: 'Explore market activity using approximate locations supplied by listing owners.', icon: Icons.location_on_outlined),
          const SizedBox(height: 20),
          Text('Nearby opportunities', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text('Map pins use approximate coordinates provided by listing owners. No exact residential position or road route is shown.'),
          const SizedBox(height: 16),
          Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.end, children: [
            SizedBox(width: 180, child: TextField(controller: latitude, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Your approximate latitude'))),
            SizedBox(width: 180, child: TextField(controller: longitude, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Your approximate longitude'))),
            FilledButton(onPressed: setOrigin, child: const Text('Find nearby')),
            SizedBox(width: 180, child: DropdownButtonFormField<String>(isExpanded: true, initialValue: role, decoration: const InputDecoration(labelText: 'Show'), items: const [
              DropdownMenuItem(value: 'all', child: Text('All listings')),
              DropdownMenuItem(value: 'product', child: Text('Farmers')),
              DropdownMenuItem(value: 'demand', child: Text('Buyers')),
              DropdownMenuItem(value: 'hauling', child: Text('Hauling')),
            ], onChanged: (value) => setState(() => role = value!))),
          ]),
          if (error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          const SizedBox(height: 16),
          if (located.isEmpty) const Card(child: ListTile(leading: Icon(Icons.location_off_outlined), title: Text('No mapped listings yet'), subtitle: Text('Listing owners can add approximate barangay center coordinates in the listing editor.')))
          else Column(children: [
            Row(children: [const Expanded(child: Text('Use zoom controls and tap a pin for details.')),
              IconButton(onPressed: () => setState(() => zoomAdjustment = math.max(-5, zoomAdjustment - 1)), tooltip: 'Zoom out', icon: const Icon(Icons.remove)),
              IconButton(onPressed: () => setState(() => zoomAdjustment = math.min(5, zoomAdjustment + 1)), tooltip: 'Zoom in', icon: const Icon(Icons.add))]),
            _ListingMap(listings: located, zoomAdjustment: zoomAdjustment),
            const SizedBox(height: 8),
            const Text('Straight-line distance only; road distance may differ.'),
          ]),
          const SizedBox(height: 16),
          for (final item in located) Card(child: ListTile(
            leading: Icon(switch (item['type']) { 'product' => Icons.eco_outlined, 'demand' => Icons.shopping_bag_outlined, _ => Icons.local_shipping_outlined }),
            title: Text('${item['title']} · ${item['owner_name']}'),
            subtitle: Text('${item['location']} · ${item['type']}${origin == null ? '' : ' · ${straightLineKm(origin!, listingPoint(item)!).toStringAsFixed(1)} km straight-line'}'),
          )),
          const SizedBox(height: 16),
          if (all.length > located.length) Text('${all.length - located.length} listing(s) have no coordinates or are hidden by this filter.'),
        ]);
      },
    ))),
  );
}

class _ListingMap extends StatelessWidget {
  const _ListingMap({required this.listings, required this.zoomAdjustment});
  final List<Map<String, dynamic>> listings;
  final int zoomAdjustment;

  @override
  Widget build(BuildContext context) {
    final points = listings.map((item) => listingPoint(item)!).toList();
    var baseZoom = 12;
    for (var z = 12; z >= 3; z--) {
      final xs = points.map((p) => tileX(p.longitude, z)).toList();
      final ys = points.map((p) => tileY(p.latitude, z)).toList();
      if ((xs.reduce(math.max) - xs.reduce(math.min)) <= 3.8 && (ys.reduce(math.max) - ys.reduce(math.min)) <= 1.8) { baseZoom = z; break; }
    }
    final zoom = (baseZoom + zoomAdjustment).clamp(3, 17);
    final centerX = points.map((p) => tileX(p.longitude, zoom)).reduce((a, b) => a + b) / points.length;
    final centerY = points.map((p) => tileY(p.latitude, zoom)).reduce((a, b) => a + b) / points.length;
    final startX = centerX.floor() - 2;
    final startY = centerY.floor() - 1;
    final tileCount = 1 << zoom;
    return LayoutBuilder(builder: (context, bounds) {
      final width = bounds.maxWidth;
      const height = 420.0;
      final shiftX = width / 2 - (centerX - startX) * 256;
      final shiftY = height / 2 - (centerY - startY) * 256;
      return SizedBox(height: height, child: ClipRRect(borderRadius: BorderRadius.circular(16), child: Stack(children: [
        Container(color: Theme.of(context).colorScheme.surfaceContainerHighest),
        for (var row = 0; row < 3; row++) for (var col = 0; col < 5; col++)
          if (startY + row >= 0 && startY + row < tileCount)
            Positioned(left: shiftX + col * 256, top: shiftY + row * 256, width: 256, height: 256,
              child: Image.network('https://tile.openstreetmap.org/$zoom/${(startX + col) % tileCount}/${startY + row}.png',
                fit: BoxFit.fill, errorBuilder: (_, _, _) => ColoredBox(color: Theme.of(context).colorScheme.surfaceContainerHighest))),
        for (var index = 0; index < listings.length; index++)
          Positioned(left: shiftX + (tileX(points[index].longitude, zoom) - startX) * 256 - 18,
            top: shiftY + (tileY(points[index].latitude, zoom) - startY) * 256 - 36,
            child: IconButton.filled(
              tooltip: '${listings[index]['title']} · ${listings[index]['location']}',
              onPressed: () => showDialog<void>(context: context, builder: (context) => AlertDialog(
                title: Text(listings[index]['title'] ?? 'Listing'),
                content: Text('${listings[index]['owner_name']} · ${listings[index]['location']}\n${listings[index]['type']} · ${listings[index]['status']}'),
                actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
              )),
              icon: Icon(switch (listings[index]['type']) { 'product' => Icons.eco, 'demand' => Icons.shopping_bag, _ => Icons.local_shipping }))),
        Positioned(right: 4, bottom: 4, child: DecoratedBox(
          decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(4)),
          child: TextButton(onPressed: () {
            const url = 'https://www.openstreetmap.org/copyright';
            if (!links.openExternalLink(url)) {
              showDialog<void>(context: context, builder: (context) => AlertDialog(
                title: const Text('OpenStreetMap licence'), content: const SelectableText(url),
                actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))]));
            }
          }, child: const Text('© OpenStreetMap contributors', style: TextStyle(fontSize: 11))),
        )),
      ])));
    });
  }
}
