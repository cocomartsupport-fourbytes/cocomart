import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:copramart/features/marketplace/services/device_location.dart';
import 'package:copramart/features/marketplace/widgets/map_canvas.dart';

class LocationPickerPage extends StatefulWidget {
  const LocationPickerPage({super.key, required this.role, this.initial});
  final String role;
  final Map<String, dynamic>? initial;
  @override
  State<LocationPickerPage> createState() => _LocationPickerPageState();
}

class _LocationPickerPageState extends State<LocationPickerPage> {
  final map = MapController();
  final latitude = TextEditingController();
  final longitude = TextEditingController();
  final description = TextEditingController();
  LatLng? selected;
  LatLng? device;
  double? accuracy;
  bool locating = false;
  bool confirmExact = false;
  String visibility = 'private';
  String type = '';
  String source = 'manual';
  String? message;

  Map<String, String> get types => switch (widget.role) {
    'buyer' => {'coprahan': 'Coprahan', 'buying_station': 'Buying station',
      'business': 'Trading location'},
    'hauler' => {'service_base': 'Service base', 'contact_point': 'Contact point'},
    _ => {'farm': 'Approximate farm area', 'selling_point': 'Selling point',
      'pickup_point': 'Public pickup point'},
  };

  @override
  void initState() {
    super.initState();
    final initial = widget.initial ?? {};
    final lat = double.tryParse('${initial['latitude'] ?? ''}');
    final lon = double.tryParse('${initial['longitude'] ?? ''}');
    if (lat != null && lon != null && lat.abs() <= 85 && lon.abs() <= 180) {
      selected = LatLng(lat, lon);
      latitude.text = '$lat';
      longitude.text = '$lon';
    }
    visibility = {'private', 'approximate', 'exact'}.contains(initial['visibility'])
      ? initial['visibility'] as String : 'private';
    type = types.containsKey(initial['type']) ? initial['type'] as String : types.keys.first;
    description.text = '${initial['description'] ?? ''}';
  }

  @override
  void dispose() {
    map.dispose(); latitude.dispose(); longitude.dispose(); description.dispose();
    super.dispose();
  }

  void select(LatLng point, {bool fromDevice = false}) {
    setState(() { selected = point; source = fromDevice ? 'device' : 'manual'; message = null; });
    latitude.text = point.latitude.toStringAsFixed(6);
    longitude.text = point.longitude.toStringAsFixed(6);
    map.move(point, 14);
  }

  void selectManual() {
    final lat = double.tryParse(latitude.text.trim());
    final lon = double.tryParse(longitude.text.trim());
    if (lat == null || lon == null || !lat.isFinite || !lon.isFinite ||
        lat.abs() > 85 || lon.abs() > 180) {
      setState(() => message = 'Enter valid latitude and longitude.');
      return;
    }
    select(LatLng(lat, lon));
  }

  Future<void> useDevice() async {
    final approved = await showDialog<bool>(context: context, builder: (dialog) =>
      AlertDialog(title: const Text('Use this device’s location?'),
        content: const Text('CocoMart will ask for foreground location permission to center this map. Your device position is not published or saved unless you choose it as a marketplace pin and confirm sharing.'),
        actions: [TextButton(onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Continue'))]));
    if (approved != true || !mounted) return;
    setState(() { locating = true; message = null; });
    try {
      final position = await const DeviceLocationService().getCurrent();
      if (!mounted) return;
      setState(() { device = LatLng(position.latitude, position.longitude);
        accuracy = position.accuracyMeters;
        message = 'Device location found (±${accuracy!.toStringAsFixed(0)} m). ${position.precise ? 'Precise permission reported.' : 'May be approximate.'} Tap “Use device point as pin” only if this is your marketplace location.'; });
      map.move(device!, 14);
    } on DeviceLocationException catch (error) {
      if (mounted) setState(() => message = error.message);
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  void confirm() {
    if (selected == null) {
      setState(() => message = 'Tap the map or enter coordinates to drop a pin.');
      return;
    }
    if (visibility == 'exact' && !confirmExact) {
      setState(() => message = 'Confirm that this is a public business or pickup point.');
      return;
    }
    if (visibility == 'exact' && widget.role == 'farmer' && type == 'farm') {
      setState(() => message = 'Choose a public selling or pickup point for exact sharing.');
      return;
    }
    Navigator.pop(context, <String, dynamic>{
      'latitude': selected!.latitude.toStringAsFixed(6),
      'longitude': selected!.longitude.toStringAsFixed(6),
      'visibility': visibility, 'type': type,
      'description': description.text.trim(), 'source': source,
      'accuracy_m': source == 'device' && accuracy != null ? accuracy!.toStringAsFixed(1) : '',
      'confirm_exact': visibility == 'exact' && confirmExact,
    });
  }

  @override
  Widget build(BuildContext context) {
    final desktop = MediaQuery.sizeOf(context).width >= 900;
    final controls = ListView(padding: const EdgeInsets.all(14), children: [
      Text('Marketplace location', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 6),
      const Text('Blue is this device. Red is your selected marketplace pin. Tap the map to move the red pin.'),
      const SizedBox(height: 10),
      FilledButton.tonalIcon(onPressed: locating ? null : useDevice,
        icon: const Icon(Icons.my_location), label: const Text('Use my current location')),
      if (locating) const LinearProgressIndicator(),
      if (device != null) TextButton(onPressed: () => select(device!, fromDevice: true),
        child: const Text('Use device point as marketplace pin')),
      const SizedBox(height: 12),
      TextField(controller: latitude, keyboardType: const TextInputType.numberWithOptions(
        decimal: true, signed: true), decoration: const InputDecoration(
          labelText: 'Latitude', border: OutlineInputBorder())),
      const SizedBox(height: 8),
      TextField(controller: longitude, keyboardType: const TextInputType.numberWithOptions(
        decimal: true, signed: true), decoration: const InputDecoration(
          labelText: 'Longitude', border: OutlineInputBorder())),
      TextButton(onPressed: selectManual, child: const Text('Set pin from coordinates')),
      if (selected != null) Text('Selected: ${selected!.latitude.toStringAsFixed(6)}, ${selected!.longitude.toStringAsFixed(6)}'),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(initialValue: type,
        decoration: const InputDecoration(labelText: 'Location purpose'),
        items: [for (final entry in types.entries) DropdownMenuItem(
          value: entry.key, child: Text(entry.value))],
        onChanged: (value) { if (value != null) setState(() => type = value); }),
      const SizedBox(height: 8),
      TextField(controller: description, maxLength: 160,
        decoration: const InputDecoration(labelText: 'Location description (optional)',
          hintText: 'e.g. collection point near the market')),
      DropdownButtonFormField<String>(initialValue: visibility,
        decoration: const InputDecoration(labelText: 'Who can see this pin?'),
        items: const [
          DropdownMenuItem(value: 'private', child: Text('Private — only me')),
          DropdownMenuItem(value: 'approximate', child: Text('Approximate area')),
          DropdownMenuItem(value: 'exact', child: Text('Exact public business / pickup point')),
        ], onChanged: (value) { if (value != null) { setState(() {
          visibility = value; confirmExact = false;
        }); } }),
      if (visibility == 'approximate') const Text('Other users see coordinates rounded to about a kilometer.'),
      if (visibility == 'exact' && widget.role == 'farmer' && type == 'farm')
        const Text('Choose a public selling or pickup point to share exact coordinates.'),
      if (visibility == 'exact') CheckboxListTile(value: confirmExact,
        onChanged: (value) => setState(() => confirmExact = value ?? false),
        title: const Text('I confirm this is a public business or pickup point, not my private home.')),
      if (message != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(message!, style: TextStyle(color: Theme.of(context).colorScheme.primary))),
      const SizedBox(height: 10),
      FilledButton.icon(onPressed: confirm, icon: const Icon(Icons.check),
        label: const Text('Confirm marketplace location')),
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
    ]);
    final mapView = MapCanvas(controller: map,
      initialCenter: selected ?? const LatLng(12.8797, 121.7740),
      initialZoom: selected == null ? 5 : 13, devicePoint: device,
      accuracyMeters: accuracy, selectedPoint: selected,
      onTap: select, onDragSelected: select);
    return Scaffold(appBar: AppBar(title: const Text('Choose marketplace location')),
      body: SafeArea(child: desktop ? Row(children: [
        Expanded(flex: 3, child: Padding(padding: const EdgeInsets.all(16), child: mapView)),
        SizedBox(width: 390, child: controls),
      ]) : Column(children: [
        SizedBox(height: MediaQuery.sizeOf(context).height * 0.43,
          child: Padding(padding: const EdgeInsets.all(8), child: mapView)),
        Expanded(child: controls),
      ])));
  }
}
