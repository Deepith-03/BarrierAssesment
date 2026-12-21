import 'dart:io';
import 'dart:typed_data';

import 'package:barrier_assessment/shared/ui.dart';
import 'package:flutter_map/flutter_map.dart' show FlutterMap, MapOptions;
import 'package:barrier_assessment/shared/geo.dart';
import 'package:barrier_assessment/shared/offline.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory dir;
  late LocalStore store;
  late MockRepository repo;
  void restart() {
    store.close();
    store = LocalStore(dir.path);
    repo = MockRepository(store);
    repo.login(initialStaff.first.email, 'Field Officer');
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync();
    store = LocalStore(dir.path);
    repo = MockRepository(store);
    repo.login(initialStaff.first.email, 'Field Officer');
  });
  tearDown(() {
    store.close();
    dir.deleteSync(recursive: true);
  });
  test('Restart restores staff, assignments, drafts, geometry, photos, GPS, reverse damage and decisions once', () {
    final s = Stretch(
      'Route',
      'X',
      '1 km',
      65,
      [],
      geometry: [
        [(0.0, 0.0), (.001, 0.0), (.001, .001)],
      ],
    );
    repo.importStretches([s, s]);
    final u = repo.staff.first;
    repo.saveUser(
      u,
      Staff(u.name, u.id, u.mobile, u.email, u.role, u.status, {'X'}),
    );
    final line = routes(s);
    final damage = traceDamage(
      line,
      snapCandidates(line.first.last, line).first,
      snapCandidates(line.first.first, line).first,
    )!;
    final file = File('${dir.path}/picture.jpg')..writeAsBytesSync([1, 2]);
    final fix = GpsFix(11, 72, 5, DateTime.utc(2026));
    repo.writeDraft(s, 'issue', {'text': 'draft'});
    repo.writeDraft(s, 'barrier', {'repair': 'work'});
    repo.update(s, () {
      s.found = true;
      s.issues.add(
        Issue(
          'Damage',
          'rail',
          '',
          'repair',
          damage.metres,
          0,
          'today',
          damage: damage,
          gps: fix,
          manual: line.first[1],
          photoPath: file.path,
        ),
      );
    }, clearDraft: 'issue');
    repo.decide(repo.stretches[2], 'Approved');
    repo.logout();
    restart();
    restart();
    final restored = repo.assignedStretches.single;
    expect(repo.stretches.length, 4);
    expect(repo.stretches[2].decision, 'Approved');
    expect(restored.geometry, s.geometry);
    expect(repo.draft(restored, 'issue'), isNull);
    expect(repo.draft(restored, 'barrier')!['repair'], 'work');
    final i = restored.issues.single;
    expect(i.damage!.points, damage.points);
    expect(i.gps!.timestamp, fix.timestamp);
    expect(i.manual, line.first[1]);
    expect(File(i.photoPath!).existsSync(), isTrue);
  });
  testWidgets(
    'Local raster layer renders missing tiles with no network provider',
    (t) async {
      final file = File('${dir.path}/empty.mbtiles');
      final db = sqlite3.open(file.path);
      db.execute(
        "CREATE TABLE metadata(name,value); INSERT INTO metadata VALUES('format','png'); CREATE TABLE tiles(zoom_level,tile_column,tile_row,tile_data);",
      );
      db.execute('INSERT INTO tiles VALUES(1,0,1,?)', [RasterPackage.blank]);
      db.close();
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FlutterMap(
              options: const MapOptions(initialZoom: 1),
              children: [LocalTiles(file.path)],
            ),
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 400));
      expect(find.textContaining('Offline'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
  test('Migration and failed transaction rollback', () {
    store.db.execute(
      'DROP TABLE drafts; DROP TABLE packages; PRAGMA user_version=1;',
    );
    restart();
    expect(store.db.userVersion, 2);
    expect(
      () => store.transaction(() {
        store.writeDraft('x', {});
        throw StateError('cancel');
      }),
      throwsStateError,
    );
    expect(store.draft('x'), isNull);
  });
  test('MBTiles availability, TMS lookup, failed replacement and independent removal', () async {
    final file = File('${dir.path}/source.mbtiles');
    final db = sqlite3.open(file.path);
    db.execute(
      "CREATE TABLE metadata(name,value); INSERT INTO metadata VALUES('format','png'); CREATE TABLE tiles(zoom_level,tile_column,tile_row,tile_data);",
    );
    db.execute('INSERT INTO tiles VALUES(1,0,1,?)', [
      Uint8List.fromList(RasterPackage.blank),
    ]);
    db.close();
    final code = repo.stretches.first.code;
    await store.install(code, file.openRead(), file.lengthSync(), (_) {});
    restart();
    final path = store.package(code)!;
    final source = RasterPackage(path);
    expect(source.read(1, 0, 0), RasterPackage.blank);
    expect(source.read(1, 0, 1), isNull);
    source.dispose();
    await expectLater(
      store.install(code, Stream.value([1]), 5, (_) {}),
      throwsFormatException,
    );
    expect(store.package(code), path);
    await store.removePackage(code);
    restart();
    expect(store.package(code), isNull);
    expect(repo.stretches.first.issues.length, 3);
  });
}
