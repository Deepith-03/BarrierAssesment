import 'dart:math' as m;

import 'package:latlong2/latlong.dart' show LatLng;

import '../data/repository.dart';

const deviationThresholdMeters = 100.0;
const radius = 6371000.0;
const rad = m.pi / 180;

// KML parser stores longitude first, in radians.
final _routes = Expando<List<List<LatLng>>>();
List<List<LatLng>> routes(Stretch s) => _routes[s] ??= [
  for (final line in s.geometry)
    [for (final (x, y) in line) LatLng(y / rad, x / rad)],
];

double angle(LatLng a, LatLng b) {
  final h =
      m.pow(m.sin((b.latitude - a.latitude) * rad / 2), 2) +
      m.cos(a.latitude * rad) *
          m.cos(b.latitude * rad) *
          m.pow(m.sin((b.longitude - a.longitude) * rad / 2), 2);
  return 2 * m.asin(m.sqrt(h.clamp(0, 1)));
}

double bearing(LatLng a, LatLng b) {
  final x = a.latitude * rad,
      y = b.latitude * rad,
      d = (b.longitude - a.longitude) * rad;
  return m.atan2(
    m.sin(d) * m.cos(y),
    m.cos(x) * m.sin(y) - m.sin(x) * m.cos(y) * m.cos(d),
  );
}

LatLng destination(LatLng a, double direction, double metres) {
  final x = a.latitude * rad, d = metres / radius;
  final y = m.asin(
    (m.sin(x) * m.cos(d) + m.cos(x) * m.sin(d) * m.cos(direction)).clamp(-1, 1),
  );
  final dx = m.atan2(
    m.sin(direction) * m.sin(d) * m.cos(x),
    m.cos(d) - m.sin(x) * m.sin(y),
  );
  return LatLng(y / rad, (a.longitude + dx / rad + 540) % 360 - 180);
}

double? distanceToRoute(LatLng p, List<List<LatLng>> lines) {
  var best = double.infinity;
  for (final line in lines) {
    for (var i = 1; i < line.length; i++) {
      final a = line[i - 1], b = line[i];
      final length = angle(a, b), d = angle(a, p);
      best = m.min(best, m.min(d, angle(b, p)));
      if (length == 0) continue;
      // Use the perpendicular only when its foot lies on the finite great-circle arc.
      final delta = bearing(a, p) - bearing(a, b);
      final along = m.atan2(m.sin(d) * m.cos(delta), m.cos(d));
      if (along > 0 && along < length) {
        best = m.min(best, m.asin((m.sin(d) * m.sin(delta)).abs().clamp(0, 1)));
      }
    }
  }
  return best.isFinite ? best * radius : null;
}

LatLng midpoint(List<List<LatLng>> lines) {
  final segments = [
    for (final l in lines)
      for (var i = 1; i < l.length; i++)
        (l[i - 1], l[i], angle(l[i - 1], l[i])),
  ];
  var remaining = segments.fold<double>(0, (sum, s) => sum + s.$3) / 2;
  for (final (a, b, d) in segments) {
    if (remaining <= d) {
      return destination(a, bearing(a, b), remaining * radius);
    }
    remaining -= d;
  }
  return lines.last.last;
}

String distanceLabel(double d) => d < 1000
    ? '${d.toStringAsFixed(1)} m'
    : '${(d / 1000).toStringAsFixed(1)} km';
String? warning(
  double d,
  String code, {
  double threshold = deviationThresholdMeters,
}) => d > threshold
    ? 'You are ${distanceLabel(d)} from $code. Check you are on the right stretch, or place the issue on the map.'
    : null;

// Keep tied projections so overlapping sections and crossings can be disambiguated.
List<RoutePoint> snapCandidates(LatLng tap, List<List<LatLng>> lines) {
  final hits = <RoutePoint>[];
  var best = double.infinity;
  for (var section = 0; section < lines.length; section++) {
    final line = lines[section];
    for (var i = 1; i < line.length; i++) {
      final a = line[i - 1], b = line[i], arc = angle(a, b);
      if (arc == 0) continue;
      final direction = bearing(a, b), d = angle(a, tap);
      final along = m.atan2(
        m.sin(d) * m.cos(bearing(a, tap) - direction),
        m.cos(d),
      );
      final t = (along / arc).clamp(0.0, 1.0);
      final point = t == 0
          ? a
          : t == 1
          ? b
          : destination(a, direction, along * radius);
      final distance = angle(tap, point) * radius;
      if (distance > best + 1e-6) continue;
      if (distance < best - 1e-6) hits.clear();
      best = m.min(best, distance);
      final index = i - 1 + t;
      if (hits.isEmpty ||
          hits.last.section != section ||
          (hits.last.index - index).abs() > 1e-9) {
        hits.add((section: section, index: index, point: point));
      }
    }
  }
  return hits;
}

DamagePortion? traceDamage(
  List<List<LatLng>> lines,
  RoutePoint start,
  RoutePoint end,
) {
  if (start.section != end.section || start.section >= lines.length) {
    return null;
  }
  final reverse = start.index > end.index;
  final a = reverse ? end : start, b = reverse ? start : end;
  final points = [
    a.point,
    for (var i = a.index.floor() + 1; i < b.index; i++) lines[a.section][i],
    b.point,
  ];
  var metres = 0.0;
  for (var i = 1; i < points.length; i++) {
    metres += angle(points[i - 1], points[i]) * radius;
  }
  if (metres < 0.005) return null;
  return DamagePortion(
    start,
    end,
    reverse ? points.reversed.toList() : points,
    metres,
  );
}
