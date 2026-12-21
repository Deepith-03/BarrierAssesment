import 'package:barrier_assessment/features/assessment/assessment.dart';
import 'package:barrier_assessment/features/control/forms.dart';
import 'package:barrier_assessment/shared/geo.dart';
import 'package:barrier_assessment/shared/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;

void main() {
  final fix = GpsFix(11, 76, 4, DateTime.utc(2026));
  final stretch = parseRoute('TEST.kml', nearbyKml(fix, 90, 'A & B'));
  test('Multipart KML preserves coordinates, altitude ignored, no connecting segment', () {
    final s = parseRoute(
      'A.kml',
      '<kml><MultiGeometry><LineString><coordinates>0,0,9 1,0,10</coordinates></LineString><LineString><coordinates>3,0 4,0</coordinates></LineString></MultiGeometry></kml>',
    );
    expect(routes(s), hasLength(2));
    expect(distanceToRoute(const LatLng(0, 2), routes(s)), closeTo(111195, 1));
  });
  test('Perpendicular, endpoint, repeated points and missing geometry', () {
    const a = LatLng(0, 0), b = LatLng(0, 2);
    const lines = [
      [a, a, b],
    ];
    expect(
      distanceToRoute(const LatLng(.001, 1), lines),
      closeTo(111.195, .01),
    );
    expect(distanceToRoute(const LatLng(0, -1), lines), closeTo(111195, 1));
    expect(distanceToRoute(b, lines), 0);
    expect(distanceToRoute(a, []), isNull);
  });
  test('Deviation starts above threshold and displays kilometres', () {
    expect(warning(100, 'X'), isNull);
    expect(warning(99, 'X'), isNull);
    expect(warning(101, 'X'), contains('101.0 m'));
    expect(warning(191900, 'X'), contains('191.9 km from X'));
    expect(warning(101, 'X', threshold: 110), isNull);
  });
  test(
    'Generated KML starts at capture and remains fixed after role switch',
    () {
      final repo = MockRepository()
        ..login(initialStaff[2].email, 'Control Room')
        ..importStretches([stretch]);
      final u = repo.staff.first;
      repo.saveUser(
        u,
        Staff(u.name, u.id, u.mobile, u.email, u.role, u.status, {
          stretch.code,
        }),
      );
      repo.logout();
      repo.login(u.email, 'Field Officer');
      final s = repo.assignedStretches.single;
      expect(s.name, 'A & B');
      final line = routes(s).single;
      expect(angle(line.first, fix.point), closeTo(0, 1e-10));
      expect(angle(line.last, fix.point) * radius, closeTo(500, .01));
      expect(angle(midpoint(routes(s)), fix.point) * radius, closeTo(250, .01));
    },
  );
  testWidgets('Manual picker adjusts and confirms without moving GPS', (
    t,
  ) async {
    mapTilesEnabled = false;
    LatLng? result;
    await t.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Builder(
            builder: (c) => TextButton(
              onPressed: () async {
                result = await Navigator.push<LatLng>(
                  c,
                  MaterialPageRoute(
                    builder: (_) => LocationPicker(stretch, null, fix),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Open'));
    await t.pumpAndSettle();
    final map = find.byType(InteractiveMap);
    for (final dx in [30.0, 90.0]) {
      await t.tapAt(t.getCenter(map) + Offset(dx, 0));
      await t.pump(const Duration(milliseconds: 400));
      await t.pump();
    }
    final p = t.widget<InteractiveMap>(map).pin!;
    expect(find.text(coordinateLabel(p)), findsOneWidget);
    await t.tap(find.text('Confirm location'));
    await t.pumpAndSettle();
    final issue = Issue(
      'Gap',
      'rail',
      '',
      'repair',
      1,
      0,
      'today',
      gps: fix,
      manual: result,
    );
    expect(issue.point, p);
    expect(issue.gps!.longitude, 76);
    expect(issue.position, isNot(fix.coordinates));
  });
}
