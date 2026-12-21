part of 'repository.dart';

List<double> xy(LatLng p) => [p.latitude, p.longitude];
LatLng decodePoint(List p) => LatLng(p[0], p[1]);
List endpointData(RoutePoint h) => [h.section, h.index, xy(h.point)];
RoutePoint decodeEndpoint(List h) =>
    (section: h[0] as int, index: h[1] as double, point: decodePoint(h[2]));
Map? damageData(DamagePortion? p) => p == null
    ? null
    : {
        'start': endpointData(p.start),
        'end': endpointData(p.end),
        'points': p.points.map(xy).toList(),
        'length': p.metres,
      };
DamagePortion? decodeDamage(Map? d) => d == null
    ? null
    : DamagePortion(decodeEndpoint(d['start']), decodeEndpoint(d['end']), [
        for (final p in d['points']) decodePoint(p),
      ], d['length']);
List? gpsData(GpsFix? f) => f == null
    ? null
    : [f.latitude, f.longitude, f.accuracy, f.timestamp.toIso8601String()];
GpsFix? decodeGps(List? f) =>
    f == null ? null : GpsFix(f[0], f[1], f[2], DateTime.parse(f[3]));
Map issueData(Issue i) => {
  'category': i.category,
  'barrier': i.barrier,
  'position': i._samplePosition,
  'measure': i.measure,
  'length': i.length,
  'photo': i.photo,
  'path': i.photoPath,
  'date': i.date,
  'type': i.customType,
  'custom': i.customBarrier,
  'gps': gpsData(i.gps),
  'manual': i.manual == null ? null : xy(i.manual!),
  'damage': damageData(i.damage),
};
Issue decodeIssue(Map i) => Issue(
  i['category'],
  i['barrier'],
  i['position'],
  i['measure'],
  i['length'],
  i['photo'],
  i['date'],
  photoPath: i['path'],
  customType: i['type'],
  customBarrier: i['custom'],
  gps: decodeGps(i['gps']),
  manual: i['manual'] == null ? null : decodePoint(i['manual']),
  damage: decodeDamage(i['damage']),
);
Map<String, List<int>> decodeYears(Map data) => {
  for (final e in data.entries) e.key: List<int>.from(e.value),
};
Map stretchData(Stretch s) => {
  'name': s.name,
  'km': s.km,
  'progress': s.progress,
  'submitted': s.submitted,
  'owner': s.owner,
  'repair': s.repair,
  'repairs': s.repairs,
  'decision': s.decision,
  'submitter': s.submitter,
  'confirmed': s.reviewConfirmed,
  'found': s.found,
  'years': s.years,
  'issues': s.issues.map(issueData).toList(),
};
Stretch decodeStretch(String code, Map d, List lines) =>
    Stretch(
        d['name'],
        code,
        d['km'],
        d['progress'],
        [for (final i in d['issues']) decodeIssue(i)],
        submitted: d['submitted'],
        geometry: [
          for (final line in lines)
            [for (final p in line) (p[0] as double, p[1] as double)],
        ],
      )
      ..owner = d['owner']
      ..repair = d['repair']
      ..repairs = d['repairs']
      ..decision = d['decision']
      ..submitter = d['submitter']
      ..reviewConfirmed = d['confirmed']
      ..found = d['found']
      ..years = decodeYears(d['years']);

class LocalStore {
  final packageRevision = ValueNotifier(0);
  final String root;
  final Database db;
  String? pendingClear;
  LocalStore(this.root) : db = sqlite3.open('$root/field.sqlite') {
    db.execute('PRAGMA journal_mode=WAL');
    transaction(() {
      final version = db.userVersion;
      if (version > 2) throw StateError('Database requires a newer app');
      if (version < 1) {
        db.execute(
          'CREATE TABLE users(id TEXT PRIMARY KEY, data TEXT NOT NULL)',
        );
        db.execute(
          'CREATE TABLE stretches(code TEXT PRIMARY KEY, geometry TEXT NOT NULL, data TEXT NOT NULL)',
        );
        db.execute('CREATE TABLE metadata(key TEXT PRIMARY KEY)');
      }
      if (version < 2) {
        db.execute(
          'CREATE TABLE drafts(key TEXT PRIMARY KEY,data TEXT NOT NULL)',
        );
        db.execute(
          'CREATE TABLE packages(code TEXT PRIMARY KEY,path TEXT NOT NULL)',
        );
      }
      db.userVersion = 2;
    });
  }
  void transaction(void Function() run) {
    db.execute('BEGIN IMMEDIATE');
    try {
      run();
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  Map? draft(String key) {
    final rows = db.select('SELECT data FROM drafts WHERE key=?', [key]);
    return rows.isEmpty ? null : jsonDecode(rows.first['data']);
  }

  void writeDraft(String key, Map? data) {
    if (data == null) {
      db.execute('DELETE FROM drafts WHERE key=?', [key]);
    } else {
      db.execute('INSERT OR REPLACE INTO drafts VALUES(?,?)', [
        key,
        jsonEncode(data),
      ]);
    }
  }

  final known = <String>{};
  void restore(MockRepository r) {
    if (db.select("SELECT key FROM metadata WHERE key='seeded'").isEmpty) {
      save(r);
      return;
    }
    r.staff.clear();
    for (final row in db.select('SELECT * FROM users ORDER BY rowid')) {
      final a = jsonDecode(row['data']);
      r.staff.add(
        Staff(a[0], row['id'], a[1], a[2], a[3], a[4], Set<String>.from(a[5])),
      );
    }
    r.stretches.clear();
    for (final row in db.select('SELECT * FROM stretches ORDER BY rowid')) {
      known.add(row['code']);
      r.stretches.add(
        decodeStretch(
          row['code'],
          jsonDecode(row['data']),
          jsonDecode(row['geometry']),
        ),
      );
    }
  }

  void save(MockRepository r) {
    transaction(() {
      for (final row in db.select('SELECT id FROM users')) {
        if (!r.staff.any((u) => u.id == row['id'])) {
          db.execute('DELETE FROM users WHERE id=?', [row['id']]);
        }
      }
      for (final u in r.staff) {
        db.execute(
          'INSERT INTO users VALUES(?,?) ON CONFLICT(id) DO UPDATE SET data=excluded.data WHERE data<>excluded.data',
          [
            u.id,
            jsonEncode([
              u.name,
              u.mobile,
              u.email,
              u.role,
              u.status,
              u.assignments.toList(),
            ]),
          ],
        );
      }
      for (final s in r.stretches) {
        final data = jsonEncode(stretchData(s));
        if (!known.contains(s.code)) {
          db.execute('INSERT INTO stretches VALUES(?,?,?)', [
            s.code,
            jsonEncode([
              for (final line in s.geometry)
                [
                  for (final p in line) [p.$1, p.$2],
                ],
            ]),
            data,
          ]);
        } else {
          db.execute('UPDATE stretches SET data=? WHERE code=? AND data<>?', [
            data,
            s.code,
            data,
          ]);
        }
      }
      if (pendingClear case final key?) writeDraft(key, null);
      db.execute("INSERT OR IGNORE INTO metadata VALUES('seeded')");
    });
    pendingClear = null;
    known.addAll(r.stretches.map((s) => s.code));
  }

  void close() => db.close();
}
