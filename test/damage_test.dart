import 'package:barrier_assessment/features/control/forms.dart';
import 'package:barrier_assessment/shared/damage.dart';
import 'package:barrier_assessment/shared/geo.dart';
import 'package:barrier_assessment/shared/ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;

void main() {
  mapTilesEnabled = false;
  final stretch = parseRoute(
    'D.kml',
    '<kml><MultiGeometry><LineString><coordinates>0,0 1,0 1,1</coordinates></LineString><LineString><coordinates>3,0 4,0</coordinates></LineString></MultiGeometry></kml>',
  );
  final lines = routes(stretch);
  const a = LatLng(.01, .5), b = LatLng(.5, 1), other = LatLng(0, 3.5);
  RoutePoint snap(LatLng p) => snapCandidates(p, lines).single;
  test('Perpendicular snap, bend length and reverse vertex order', () {
    final start = snap(a), end = snap(b);
    expect(start.point.latitude, closeTo(0, 1e-8));
    expect(start.point.longitude, closeTo(.5, 1e-8));
    final forward = traceDamage(lines, start, end)!;
    expect(forward.points[1], lines.first[1]);
    expect(forward.metres, closeTo(111195, 1));
    final reverse = traceDamage(lines, end, start)!;
    expect(reverse.points, forward.points.reversed.toList());
    expect(reverse.metres, forward.metres);
    expect(lines.first.length, 3);
  });
  test(
    'No zero length, missing route or multipart bridge, retain overlap options',
    () {
      expect(traceDamage(lines, snap(a), snap(a)), isNull);
      expect(traceDamage(lines, snap(a), snap(other)), isNull);
      expect(snapCandidates(a, []), isEmpty);
      expect(snapCandidates(a, [lines.first, lines.first]), hasLength(2));
    },
  );
  testWidgets(
    'Reverse selection, disconnected end, reset, undo and edit confirmed portion',
    (t) async {
      DamagePortion? saved;
      await t.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: StatefulBuilder(
                builder: (c, refresh) => DamageButton(
                  stretch,
                  saved,
                  null,
                  (p) => refresh(() => saved = p),
                ),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(String text) async {
        await t.tap(find.textContaining(text));
        await t.pumpAndSettle();
      }

      Future<void> pick(LatLng point) async {
        t.widget<InteractiveMap>(find.byType(InteractiveMap)).onPick!(point);
        await t.pump();
      }

      await tap('Select damaged');
      await pick(b);
      await pick(other);
      expect(find.textContaining('same route section'), findsOneWidget);
      await pick(b);
      expect(find.textContaining('different points'), findsOneWidget);
      await pick(a);
      await tap('Reset');
      await tap('Undo');
      await tap('Confirm portion');
      expect(saved!.points.first, snap(b).point);
      await tap('Edit damaged');
      await tap('Adjust start');
      await pick(const LatLng(.25, 1));
      await tap('Confirm portion');
      expect(saved!.metres, closeTo(83396, 1));
      expect(saved!.end, snap(a));
    },
  );
}
