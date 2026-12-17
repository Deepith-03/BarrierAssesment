import 'package:barrier_assessment/features/control/forms.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('KML import uses route geometry, code and placemark name', () {
    final stretch = parseRoute(
      'NTR-S-0025_South_Creek.kml',
      '<kml xmlns="http://www.opengis.net/kml/2.2"><Placemark><name>South Creek</name><LineString><coordinates>76,11,0 76,11.01,0</coordinates></LineString></Placemark></kml>',
    );
    expect(stretch.name, 'South Creek');
    expect(stretch.code, 'NTR-S-0025');
    expect(stretch.km, '1.1 km');
    expect(stretch.geometry.single.length, 2);
    expect(stretch.geometry.single.first.$1, stretch.geometry.single.last.$1);
  });
  test('KML import rejects absent or invalid line geometry', () {
    for (final body in [
      '',
      '<Point><coordinates>76,11</coordinates></Point>',
      '<LineString><coordinates>999,11 76,12</coordinates></LineString>',
    ]) {
      expect(
        () => parseRoute('route.kml', '<kml>$body</kml>'),
        throwsFormatException,
      );
    }
  });
}
