import 'dart:math';

class GeoPoint {
  final double lat, lng;
  const GeoPoint(this.lat, this.lng);
  Map<String, double> toJson() => {'lat': lat, 'lng': lng};
  factory GeoPoint.fromJson(Map data) =>
      GeoPoint((data['lat'] as num).toDouble(), (data['lng'] as num).toDouble());
}

double distance(GeoPoint a, GeoPoint b) {
  double rad(double n) => n * pi / 180;
  final dLat = rad(b.lat - a.lat), dLng = rad(b.lng - a.lng);
  final h = pow(sin(dLat / 2), 2) + cos(rad(a.lat)) *
      cos(rad(b.lat)) * pow(sin(dLng / 2), 2);
  return 6371000 * 2 * asin(sqrt(h.clamp(0, 1)));
}

class RouteWaypoint {
  final GeoPoint point;
  final bool covered;
  final double risk;
  const RouteWaypoint(this.point, this.covered, this.risk);
  factory RouteWaypoint.fromJson(Map data) => RouteWaypoint(
      GeoPoint.fromJson(data), data['covered'] == true, (data['risk'] as num).toDouble());
}

class JourneyMonitor {
  static const deviationMeters = 350.0;
  static const dwellMeters = 15.0;
  static const dwellTime = Duration(seconds: 180);
  GeoPoint? _anchor;
  DateTime? _since;

  String? observe(GeoPoint point, List<RouteWaypoint> route, DateTime now) {
    if (route.isEmpty) return null;
    var closest = route.first;
    var minimum = distance(point, closest.point);
    for (final waypoint in route.skip(1)) {
      final d = distance(point, waypoint.point);
      if (d < minimum) {
        minimum = d;
        closest = waypoint;
      }
    }
    if (minimum > deviationMeters) return 'Route deviation';
    if (!closest.covered || closest.risk < 1) {
      reset();
      return null;
    }
    if (_anchor == null || distance(_anchor!, point) >= dwellMeters) {
      _anchor = point;
      _since = now;
      return null;
    }
    if (now.difference(_since!) >= dwellTime) return 'High-risk stationary dwell';
    return null;
  }

  void reset() {
    _anchor = null;
    _since = null;
  }
}

class ShakeDetector {
  final List<DateTime> _peaks = [];
  bool _above = false;
  DateTime? _lastPeak;
  bool update(double x, double y, double z, DateTime now) {
    final high = sqrt(x*x + y*y + z*z) > 2.4 * 9.80665;
    if (high && !_above && (_lastPeak == null ||
        now.difference(_lastPeak!) >= const Duration(milliseconds: 120))) {
      _peaks.add(now);
      _lastPeak = now;
    }
    _above = high;
    _peaks.removeWhere((t) => now.difference(t) > const Duration(milliseconds: 1200));
    if (_peaks.length >= 3) {
      _peaks.clear();
      return true;
    }
    return false;
  }
}
