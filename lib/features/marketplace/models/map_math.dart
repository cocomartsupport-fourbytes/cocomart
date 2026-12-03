import 'dart:math' as math;

class MapPoint {
  const MapPoint(this.latitude, this.longitude);
  final double latitude;
  final double longitude;
}

MapPoint? listingPoint(Map<String, dynamic> item) {
  final lat = double.tryParse('${item['latitude'] ?? ''}');
  final lon = double.tryParse('${item['longitude'] ?? ''}');
  if (lat == null || lon == null || !lat.isFinite || !lon.isFinite || lat.abs() > 85 || lon.abs() > 180) return null;
  return MapPoint(lat, lon);
}

double tileX(double longitude, int zoom) => (longitude + 180) / 360 * math.pow(2, zoom);
double tileY(double latitude, int zoom) {
  final radians = latitude * math.pi / 180;
  return (1 - math.log(math.tan(radians) + 1 / math.cos(radians)) / math.pi) / 2 * math.pow(2, zoom);
}

double straightLineKm(MapPoint first, MapPoint second) {
  final lat1 = first.latitude * math.pi / 180;
  final lat2 = second.latitude * math.pi / 180;
  final deltaLat = (second.latitude - first.latitude) * math.pi / 180;
  final deltaLon = (second.longitude - first.longitude) * math.pi / 180;
  final a = math.pow(math.sin(deltaLat / 2), 2) + math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(deltaLon / 2), 2);
  return 6371 * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}
