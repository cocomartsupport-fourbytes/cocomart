import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

class MarketplacePin {
  const MarketplacePin({required this.id, required this.point, required this.role, required this.label,
    required this.onPressed});
  final String id;
  final LatLng point;
  final String role;
  final String label;
  final VoidCallback onPressed;
}

class MapCanvas extends StatefulWidget {
  const MapCanvas({super.key, required this.controller, required this.initialCenter,
    this.initialZoom = 10, this.pins = const [], this.devicePoint,
    this.accuracyMeters, this.selectedPoint, this.onTap, this.highlightedPinId,
    this.onPositionChanged, this.onDragSelected});
  final MapController controller;
  final LatLng initialCenter;
  final double initialZoom;
  final List<MarketplacePin> pins;
  final LatLng? devicePoint;
  final double? accuracyMeters;
  final LatLng? selectedPoint;
  final ValueChanged<LatLng>? onTap;
  final String? highlightedPinId;
  final void Function(MapCamera camera, bool hasGesture)? onPositionChanged;
  final ValueChanged<LatLng>? onDragSelected;
  @override
  State<MapCanvas> createState() => _MapCanvasState();
}

class _MapCanvasState extends State<MapCanvas> {
  bool tilesFailed = false;
  static const tileUrl = String.fromEnvironment('MAP_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png');

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(18), child: Stack(children: [
      FlutterMap(mapController: widget.controller,
        options: MapOptions(initialCenter: widget.initialCenter,
          initialZoom: widget.initialZoom, minZoom: 3, maxZoom: 18,
          onTap: (_, point) => widget.onTap?.call(point),
          onPositionChanged: widget.onPositionChanged),
        children: [
          TileLayer(urlTemplate: tileUrl,
            userAgentPackageName: 'CocoMart/1.0 (com.example.copramart)',
            errorTileCallback: (_, _, _) {
              if (!tilesFailed) { WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => tilesFailed = true);
              }); }
            }),
          if (widget.devicePoint != null && widget.accuracyMeters != null &&
              widget.accuracyMeters! > 0)
            CircleLayer(circles: [CircleMarker(point: widget.devicePoint!,
              radius: widget.accuracyMeters!.clamp(10, 5000).toDouble(),
              useRadiusInMeter: true, color: Colors.blue.withValues(alpha: 0.12),
              borderColor: Colors.blue, borderStrokeWidth: 1)]),
          MarkerLayer(markers: [
            for (final pin in widget.pins) Marker(point: pin.point, width: 54, height: 62,
              child: Tooltip(message: pin.label, child: InkWell(onTap: pin.onPressed,
                borderRadius: BorderRadius.circular(26), child: Column(children: [
                  AnimatedContainer(duration: const Duration(milliseconds: 180),
                    width: widget.highlightedPinId == pin.id ? 48 : 42,
                    height: widget.highlightedPinId == pin.id ? 48 : 42,
                    decoration: BoxDecoration(shape: BoxShape.circle,
                      color: switch (pin.role) {
                        'buyer' => Colors.blue.shade700,
                        'hauler' => Colors.deepOrange,
                        _ => Colors.green.shade700,
                      }, border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [BoxShadow(color: Color(0x55000000),
                        blurRadius: 9, offset: Offset(0, 3))]),
                    child: Icon(switch (pin.role) {
                      'buyer' => Icons.storefront, 'hauler' => Icons.local_shipping,
                      _ => Icons.eco,
                    }, color: Colors.white, size: 22)),
                  Icon(Icons.arrow_drop_down, size: 18, color: switch (pin.role) {
                    'buyer' => Colors.blue.shade700,
                    'hauler' => Colors.deepOrange,
                    _ => Colors.green.shade700,
                  }),
                ])))),
            if (widget.selectedPoint != null) Marker(point: widget.selectedPoint!,
              width: 46, height: 46, child: GestureDetector(
                onPanUpdate: widget.onDragSelected == null ? null : (details) {
                  final camera = widget.controller.camera;
                  final current = camera.latLngToScreenOffset(widget.selectedPoint!);
                  widget.onDragSelected!(camera.screenOffsetToLatLng(current + details.delta));
                }, child: const Icon(Icons.place, color: Colors.red, size: 42))),
            if (widget.devicePoint != null) Marker(point: widget.devicePoint!,
              width: 32, height: 32, child: const Icon(Icons.my_location,
                color: Colors.blue, size: 30)),
          ]),
        ]),
      if (tilesFailed) Positioned(top: 8, left: 8, right: 8,
        child: Card(child: Padding(padding: const EdgeInsets.all(8),
          child: Text('Map tiles are unavailable. Pins and nearby results can still be used.',
            style: Theme.of(context).textTheme.bodySmall)))),
      Positioned(right: 8, bottom: 8, child: DecoratedBox(
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(6)),
        child: TextButton(onPressed: () => launchUrl(
          Uri.parse('https://www.openstreetmap.org/copyright'),
          mode: LaunchMode.externalApplication),
          child: const Text('© OpenStreetMap contributors',
            style: TextStyle(fontSize: 11))))),
    ]));
}
