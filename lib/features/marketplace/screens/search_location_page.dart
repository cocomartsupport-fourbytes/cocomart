import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:copramart/features/marketplace/services/device_location.dart';
import 'package:copramart/features/marketplace/widgets/map_canvas.dart';

class SearchLocationSelection {
  const SearchLocationSelection(this.point, this.municipality, this.barangay,
    this.description);
  final LatLng point;
  final String municipality, barangay, description;
}

/// A search point is kept in page memory; confirming it never updates a profile.
class SearchLocationPage extends StatefulWidget {
  const SearchLocationPage({super.key, this.initial, this.municipality = '',
    this.barangay = ''});
  final LatLng? initial;
  final String municipality, barangay;

  @override
  State<SearchLocationPage> createState() => _SearchLocationPageState();
}

class _SearchLocationPageState extends State<SearchLocationPage> {
  final map = MapController();
  final latitude = TextEditingController();
  final longitude = TextEditingController();
  final province = TextEditingController();
  final municipality = TextEditingController();
  final barangay = TextEditingController();
  final description = TextEditingController();
  LatLng? selected, device;
  double? accuracy;
  bool locating = false;
  String? message;

  @override
  void initState() {
    super.initState();
    selected = widget.initial;
    municipality.text = widget.municipality;
    barangay.text = widget.barangay;
    if (selected != null) {
      latitude.text = selected!.latitude.toStringAsFixed(6);
      longitude.text = selected!.longitude.toStringAsFixed(6);
    }
  }

  @override
  void dispose() {
    map.dispose(); latitude.dispose(); longitude.dispose(); province.dispose();
    municipality.dispose(); barangay.dispose(); description.dispose();
    super.dispose();
  }

  void choose(LatLng point) {
    setState(() { selected = point; message = null; });
    latitude.text = point.latitude.toStringAsFixed(6);
    longitude.text = point.longitude.toStringAsFixed(6);
    map.move(point, 14);
  }

  Future<void> locate() async {
    setState(() { locating = true; message = null; });
    try {
      final position = await const DeviceLocationService().getCurrent();
      if (!mounted) return;
      final point = LatLng(position.latitude, position.longitude);
      setState(() { device = point; accuracy = position.accuracyMeters; });
      choose(point);
    } on DeviceLocationException catch (e) {
      if (mounted) setState(() => message = e.message);
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  void manual() {
    final lat = double.tryParse(latitude.text.trim());
    final lon = double.tryParse(longitude.text.trim());
    if (lat == null || lon == null || !lat.isFinite || !lon.isFinite ||
        lat.abs() > 85 || lon.abs() > 180) {
      setState(() => message = 'Enter valid coordinates, or tap the map.');
      return;
    }
    choose(LatLng(lat, lon));
  }

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 850;
    final controls = ListView(padding: const EdgeInsets.all(16), children: [
      Text('Choose a search area', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 6),
      const Text('Tap the map, drag the red pin, or detect this device. This search point is never published to your profile.'),
      const SizedBox(height: 14),
      FilledButton.tonalIcon(onPressed: locating ? null : locate,
        icon: const Icon(Icons.my_location), label: const Text('Use my current location')),
      if (locating) const LinearProgressIndicator(),
      if (accuracy != null) Padding(padding: const EdgeInsets.only(top: 8),
        child: Text('Device accuracy: about ${accuracy!.round()} meters')),
      const SizedBox(height: 12),
      TextField(controller: province, maxLength: 80,
        decoration: const InputDecoration(labelText: 'Province (optional)',
          helperText: 'Area label only; select a map point to search')),
      TextField(controller: municipality, maxLength: 80,
        decoration: const InputDecoration(labelText: 'Municipality or city (optional)')),
      TextField(controller: barangay, maxLength: 80,
        decoration: const InputDecoration(labelText: 'Barangay (optional)')),
      TextField(controller: description, maxLength: 120,
        decoration: const InputDecoration(labelText: 'Search point description (optional)')),
      ExpansionTile(title: const Text('Advanced coordinates'), children: [
        TextField(controller: latitude, keyboardType: const TextInputType.numberWithOptions(
          decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Latitude')),
        TextField(controller: longitude, keyboardType: const TextInputType.numberWithOptions(
          decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Longitude')),
        TextButton(onPressed: manual, child: const Text('Set point from coordinates')),
      ]),
      if (message != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(message!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
      const SizedBox(height: 12),
      FilledButton.icon(onPressed: selected == null ? null : () => Navigator.pop(context,
        SearchLocationSelection(selected!, municipality.text.trim(),
          barangay.text.trim(), description.text.trim())),
        icon: const Icon(Icons.check), label: const Text('Search this location')),
    ]);
    final mapView = MapCanvas(controller: map,
      initialCenter: selected ?? const LatLng(12.8797, 121.7740),
      initialZoom: selected == null ? 5 : 13, selectedPoint: selected,
      devicePoint: device, accuracyMeters: accuracy, onTap: choose,
      onDragSelected: choose);
    return Scaffold(appBar: AppBar(title: const Text('Choose search location')),
      body: SafeArea(child: desktop ? Row(children: [
        Expanded(child: Padding(padding: const EdgeInsets.all(12), child: mapView)),
        SizedBox(width: 360, child: controls),
      ]) : Column(children: [
        Expanded(flex: 5, child: Padding(padding: const EdgeInsets.all(8), child: mapView)),
        Expanded(flex: 6, child: controls),
      ])));
  }
}
