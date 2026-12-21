import 'package:latlong2/latlong.dart' show LatLng;

import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import 'staff.dart';
export 'staff.dart';

import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter/foundation.dart';

part 'local.dart';

const categories = ['Gap', 'Damage', 'Breach', 'Other'];
const barriers = [
  'Railway barricade',
  'Elephant-proof trench (EPT)',
  'Solar fence',
  'Hanging fence',
  'Any other type',
];
const coordinates = [
  '11.6854° N, 76.1320° E',
  '11.6891° N, 76.1368° E',
  '11.6912° N, 76.1401° E',
  '11.6710° N, 76.1185° E',
];

String coordinateLabel(LatLng p) =>
    '${p.latitude.toStringAsFixed(6)}, ${p.longitude.toStringAsFixed(6)}';

class GpsFix {
  final double latitude, longitude, accuracy;
  final DateTime timestamp;
  const GpsFix(this.latitude, this.longitude, this.accuracy, this.timestamp);

  LatLng get point => LatLng(latitude, longitude);
  String get coordinates =>
      '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';
  String get accuracyLabel => '${accuracy.toStringAsFixed(1)} m';
  String get capturedAt => timestamp.toLocal().toString().split('.').first;
}

typedef RoutePoint = ({int section, double index, LatLng point});

class DamagePortion {
  final RoutePoint start, end;
  final List<LatLng> points;
  final double metres;
  DamagePortion(this.start, this.end, List<LatLng> geometry, this.metres)
    : points = List.unmodifiable(geometry);
  String get label => '${metres.toStringAsFixed(2)} m';
}

class Issue {
  final DamagePortion? damage;
  Issue withDamage(DamagePortion value) => Issue(
    category,
    barrier,
    _samplePosition,
    measure,
    value.metres,
    photo,
    date,
    gps: gps,
    manual: manual,
    customType: customType,
    customBarrier: customBarrier,
    damage: value,
    photoPath: photoPath,
  );

  final String category, barrier, measure, date;
  final String _samplePosition;
  final GpsFix? gps;
  final LatLng? manual;
  LatLng? get point => manual ?? gps?.point;
  String get position => manual == null
      ? gps?.coordinates ?? _samplePosition
      : coordinateLabel(manual!);
  final String customType, customBarrier;
  String get displayBarrier => customBarrier.isEmpty ? barrier : customBarrier;
  String get displayType =>
      category == 'Other' && customType.isNotEmpty ? customType : category;
  final double length;
  final int photo;
  final String? photoPath;
  const Issue(
    this.category,
    this.barrier,
    this._samplePosition,
    this.measure,
    this.length,
    this.photo,
    this.date, {
    this.customType = '',
    this.customBarrier = '',
    this.gps,
    this.manual,
    this.damage,
    this.photoPath,
  });
  String get title => damage != null
      ? '$displayType - ${damage!.label}'
      : length == 0
      ? displayType
      : '$displayType • ${length.toString().replaceFirst(RegExp(r'\.0$'), '')} m';
}

String today() {
  final d = DateTime.now();
  return '${d.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][d.month - 1]} ${d.year}';
}

class Stretch {
  final String name, code, km;
  final List<Issue> issues;
  final List<List<(double, double)>> geometry;
  int progress;
  String submitted, owner = 'NTR', repair = '';
  String decision = '', submitter = 'Arjun Nair';
  bool repairs = false, reviewConfirmed = false;
  bool? found;
  Map<String, List<int>> years = {};
  Stretch(
    this.name,
    this.code,
    this.km,
    this.progress,
    this.issues, {
    this.submitted = '',
    this.geometry = const [],
  }) {
    found = progress == 0 ? null : issues.isNotEmpty;
  }
  String? get issuesError => switch (found) {
    null => 'Choose whether you found any issues.',
    true when issues.isEmpty => 'Record at least one issue to continue.',
    _ => null,
  };

  String? barricadeError({
    Map<String, List<int>>? draftYears,
    bool? draftRepairs,
    String? draftRepair,
  }) {
    final selected = draftYears ?? years;
    if (selected.isEmpty ||
        selected.values.any((years) => years.isEmpty) ||
        (draftRepairs ?? repairs) && (draftRepair ?? repair).trim().isEmpty) {
      return 'Select a barrier and year for each type, and describe any repairs.';
    }
    return null;
  }

  String get status => submitted.isNotEmpty
      ? 'Submitted'
      : progress == 0
      ? 'Not started'
      : 'In progress';
}

final repository = ChangeNotifierProvider((ref) => MockRepository());

class MockRepository extends ChangeNotifier {
  final LocalStore? store;
  MockRepository([this.store]) {
    store?.restore(this);
  }
  String draftKey(Stretch s, String form) =>
      jsonEncode([currentStaff?.id ?? email, s.code, form]);
  Map? draft(Stretch s, String form) => store?.draft(draftKey(s, form));
  void writeDraft(Stretch s, String form, Map? data) =>
      store?.writeDraft(draftKey(s, form), data);
  @override
  void notifyListeners() {
    store?.save(this);
    super.notifyListeners();
  }

  String email = '', role = '';
  final stretches = [
    Stretch('North Boundary Sector', 'NTR-S-0020', '4.8 km', 65, [
        Issue(
          'Gap',
          barriers[0],
          coordinates[0],
          'Weld a replacement steel rail beam and reinforce the concrete footing at Sector 4.',
          12,
          0,
          '16 Dec 2026',
        ),
        Issue(
          'Damage',
          barriers[2],
          coordinates[1],
          'Replace the leaning insulator post and tension wire.',
          0,
          1,
          '16 Dec 2026',
        ),
        Issue(
          'Breach',
          barriers[1],
          coordinates[2],
          'Re-excavate the collapsed trench wall and compact the embankment.',
          4,
          2,
          '16 Dec 2026',
        ),
      ])
      ..years = {
        barriers[0]: [2019, 2022],
        barriers[1]: [2020],
      }
      ..repairs = true
      ..repair = 'EPT desilting (2025)',
    Stretch('East Ridge Perimeter', 'NTR-S-009', '3.2 km', 0, []),
    Stretch('West Valley Corridor', 'NTR-S-0014', '5.4 km', 100, [
        Issue(
          'Gap',
          barriers[0],
          coordinates[3],
          'Install 8 m steel I-beam section near seasonal stream crossing.',
          8,
          0,
          '14 Dec 2026',
        ),
      ], submitted: '14 Dec 2026')
      ..years = {
        barriers[0]: [2020],
        barriers[2]: [2023],
      }
      ..repairs = true
      ..repair = 'Solar energizer replaced (2025)'
      ..owner = 'Territorial',
  ];
  final staff = [...initialStaff];
  Staff? get currentStaff => staff
      .where(
        (u) =>
            u.email.toLowerCase() == email.toLowerCase() &&
            u.role == (role == 'Control Room' ? controlStaff : fieldStaff),
      )
      .firstOrNull;
  List<Stretch> get assignedStretches {
    final assigned = currentStaff?.assignments;
    if (assigned == null) return [];
    return stretches.where((s) => assigned.contains(s.code)).toList();
  }

  void saveUser(Staff? previous, Staff next) {
    if (previous == null) {
      if (staff.any((u) => u.id == next.id)) return;
      staff.add(next);
    } else {
      if (currentStaff == previous) email = next.email;
      staff[staff.indexOf(previous)] = next;
    }
    notifyListeners();
  }

  void importStretches(List<Stretch> additions) {
    final codes = stretches.map((s) => s.code).toSet();
    stretches.addAll(additions.where((s) => codes.add(s.code)));
    notifyListeners();
  }

  void decide(Stretch s, String decision) {
    if (s.submitted.isEmpty || s.decision.isNotEmpty) return;
    s.decision = decision;
    notifyListeners();
  }

  void revise(void Function() change) {
    change();
    notifyListeners();
  }

  void login(String address, String selected) {
    email = address;
    role = selected;
    super.notifyListeners();
  }

  void logout() {
    email = '';
    role = '';
    super.notifyListeners();
  }

  void update(Stretch s, void Function() change, {String? clearDraft}) {
    if (s.submitted.isEmpty) {
      change();
      if (clearDraft != null) store?.pendingClear = draftKey(s, clearDraft);
      notifyListeners();
    }
  }

  void submit(Stretch s) {
    if (s.issuesError != null || s.barricadeError() != null) return;
    update(s, () {
      s.submitter =
          staff.where((u) => u.email == email).firstOrNull?.name ?? email;
      s.submitted = today();
      s.progress = 100;
    });
  }
}
