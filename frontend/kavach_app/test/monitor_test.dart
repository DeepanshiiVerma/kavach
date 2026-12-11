import 'package:flutter_test/flutter_test.dart';
import 'package:kavach_app/monitor.dart';

void main() {
  test('route deviation', () {
    final monitor = JourneyMonitor();
    final route = [const RouteWaypoint(GeoPoint(12.97,77.59),true,1)];
    expect(monitor.observe(const GeoPoint(12.98,77.59),route,DateTime(2025)), 'Route deviation');
  });
  test('dwell triggers after 180 seconds', () {
    final monitor = JourneyMonitor();
    const point = GeoPoint(12.97,77.59);
    final route = [const RouteWaypoint(point,true,1)];
    expect(monitor.observe(point, route, DateTime(2025)), null);
    expect(monitor.observe(point, route, DateTime(2025).add(const Duration(seconds:180))), 'High-risk stationary dwell');
  });
  test('three peaks trigger a shake', () {
    final detector = ShakeDetector();
    final t = DateTime(2025);
    expect(detector.update(30,0,0,t), false);
    detector.update(0,0,0,t.add(const Duration(milliseconds:100)));
    expect(detector.update(30,0,0,t.add(const Duration(milliseconds:300))), false);
    detector.update(0,0,0,t.add(const Duration(milliseconds:400)));
    expect(detector.update(30,0,0,t.add(const Duration(milliseconds:600))), true);
  });
}
