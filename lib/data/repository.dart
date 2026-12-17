import 'staff.dart';
export 'staff.dart';

import 'package:flutter_riverpod/legacy.dart';
import 'package:flutter/foundation.dart';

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

class Issue {
  final String category, barrier, position, measure, date;
  final String customType, customBarrier;
  String get displayBarrier => customBarrier.isEmpty ? barrier : customBarrier;
  String get displayType =>
      category == 'Other' && customType.isNotEmpty ? customType : category;
  final double length;
  final int photo;
  const Issue(
    this.category,
    this.barrier,
    this.position,
    this.measure,
    this.length,
    this.photo,
    this.date, {
    this.customType = '',
    this.customBarrier = '',
  });
  String get title => length == 0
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
  bool repairs = false;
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
  String get status => submitted.isNotEmpty
      ? 'Submitted'
      : progress == 0
      ? 'Not started'
      : 'In progress';
}

final repository = ChangeNotifierProvider((ref) => MockRepository());

class MockRepository extends ChangeNotifier {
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
      staff.add(next);
    } else {
      if (currentStaff == previous) email = next.email;
      staff[staff.indexOf(previous)] = next;
    }
    notifyListeners();
  }

  void importStretches(List<Stretch> additions) {
    stretches.addAll(additions);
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
    notifyListeners();
  }

  void logout() {
    email = '';
    role = '';
    notifyListeners();
  }

  void update(Stretch s, void Function() change) {
    if (s.submitted.isEmpty) {
      change();
      notifyListeners();
    }
  }

  void submit(Stretch s) => update(s, () {
    s.submitter =
        staff.where((u) => u.email == email).firstOrNull?.name ?? email;
    s.submitted = today();
    s.progress = 100;
  });
}
