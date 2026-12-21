import 'dart:convert';

import 'package:flutter/services.dart';

import '../../shared/ui.dart';
import '../../shared/damage.dart';
import 'control.dart' show ControlNav, lengthOf;

class ControlDetails extends ConsumerWidget {
  final String code;
  final bool review;
  const ControlDetails(this.code, this.review, {super.key});

  Future<void> confirm(
    BuildContext c,
    MockRepository r,
    Stretch s,
    String choice,
  ) async {
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        title: Text('$choice submission?'),
        content: Text('Confirm your decision for ${s.name} (${s.code}).'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            child: Text('Confirm $choice'.toLowerCase()),
          ),
        ],
      ),
    );
    if (ok == true) {
      HapticFeedback.mediumImpact();
      r.decide(s, choice == 'Approve' ? 'Approved' : 'Rejected');
    }
  }

  Future<void> edit(
    BuildContext c,
    MockRepository r,
    Stretch s, [
    int? index,
  ]) async {
    final issue = index == null ? null : s.issues[index];
    var damage = issue?.damage;
    var customType = issue?.customType ?? '',
        customBarrier = issue?.customBarrier ?? '';
    var measure = issue?.measure ?? s.repair,
        owner = s.owner,
        repairs = s.repairs;
    final years = {for (final e in s.years.entries) e.key: e.value.join(', ')};
    final key = GlobalKey<FormState>();
    await showModalBottomSheet<void>(
      context: c,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (ctx, refresh) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: Form(
            key: key,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  title(
                    issue == null
                        ? 'Edit barricade details'
                        : 'Edit ${issue.category}',
                  ),
                  if (issue == null) ...[
                    for (final type in barriers)
                      TextFormField(
                        initialValue: years[type],
                        decoration: InputDecoration(
                          labelText: type,
                          hintText: 'Construction years, separated by commas',
                        ),
                        onChanged: (v) => years[type] = v,
                        validator: (v) =>
                            v != null &&
                                v.trim().isNotEmpty &&
                                v
                                    .split(',')
                                    .any(
                                      (y) =>
                                          !RegExp(r'^\d{4}$')
                                              .hasMatch(y.trim()),
                                    )
                            ? 'Enter four-digit years'
                            : null,
                      ),
                    TextFormField(
                      initialValue: owner,
                      decoration: const InputDecoration(
                        labelText: 'Barrier done by',
                      ),
                      onChanged: (v) => owner = v.trim(),
                    ),
                    SwitchListTile(
                      title: const Text('Repairs undertaken'),
                      value: repairs,
                      onChanged: (v) => refresh(() => repairs = v),
                    ),
                  ],
                  if (issue?.category == 'Damage')
                    DamageButton(
                      s,
                      damage,
                      issue?.gps,
                      (p) => refresh(() => damage = p),
                    ),
                  if (issue?.category == 'Other')
                    TextFormField(
                      initialValue: customType,
                      decoration: const InputDecoration(
                        labelText: 'Specify issue type',
                      ),
                      onChanged: (v) => customType = v.trim(),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Specify issue type'
                          : null,
                    ),
                  if (issue != null && issue.barrier == barriers.last)
                    TextFormField(
                      initialValue: customBarrier,
                      decoration: const InputDecoration(
                        labelText: 'Specify barricade type',
                      ),
                      onChanged: (v) => customBarrier = v.trim(),
                      validator: (v) => (v ?? '').trim().isEmpty
                          ? 'Specify barricade type'
                          : null,
                    ),
                  if (issue != null || repairs)
                    TextFormField(
                      initialValue: measure,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: issue == null
                            ? 'Repair details'
                            : 'Corrective measure',
                      ),
                      onChanged: (v) => measure = v.trim(),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'Enter details'
                          : null,
                    ),
                  action('Save changes', () {
                    if (!key.currentState!.validate()) return;
                    r.revise(() {
                      if (issue == null) {
                        s.owner = owner;
                        s.repairs = repairs;
                        s.repair = repairs ? measure : '';
                        s.years = {
                          for (final e in years.entries)
                            if (e.value.trim().isNotEmpty)
                              e.key: e.value
                                  .split(',')
                                  .map((y) => int.parse(y.trim()))
                                  .toList(),
                        };
                      } else {
                        s.issues[index!] = Issue(
                          issue.category,
                          issue.barrier,
                          issue.position,
                          measure,
                          damage?.metres ?? issue.length,
                          issue.photo,
                          issue.date,
                          gps: issue.gps,
                          manual: issue.manual,
                          photoPath: issue.photoPath,
                          damage: damage,
                          customType: customType,
                          customBarrier: customBarrier,
                        );
                      }
                    });
                    Navigator.pop(ctx);
                  }, Icons.save),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> export(BuildContext c, Stretch s, List<Staff> officers) async {
    final data = const JsonEncoder.withIndent('  ').convert({
      'code': s.code,
      'stretch': s.name,
      'distance': s.km,
      'assignedOfficers': officers.map((u) => u.name).toList(),
      'status': s.status,
      'decision': s.decision,
      'submitted': s.submitted,
      'constructionYears': s.years,
      'repair': s.repairs ? s.repair : '',
      'owner': s.owner,
      'issues': [
        for (final i in s.issues)
          {
            'category': i.category,
            if (i.customType.isNotEmpty) 'customType': i.customType,
            'position': i.position,
            if (i.manual != null) 'manual': true,
            if (i.gps case final gps?) ...{
              'latitude': gps.latitude,
              'longitude': gps.longitude,
              'accuracy': gps.accuracy,
              'timestamp': gps.timestamp.toUtc().toIso8601String(),
            },
            'barrier': i.displayBarrier,
            'length': i.length,
            if (i.damage case final p?)
              'damage': {
                'section': p.start.section,
                'metres': p.metres,
                'geometry': [
                  for (final point in p.points)
                    [point.longitude, point.latitude],
                ],
              },
            'measure': i.measure,
          },
      ],
    });
    try {
      await const MethodChannel('barrier/export')
          .invokeMethod('save', {'name': '${s.code}.json', 'content': data});
    } on PlatformException {
      if (c.mounted) {
        ScaffoldMessenger.of(c).showSnackBar(
          const SnackBar(content: Text('Could not export stretch')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final r = ref.watch(repository),
        s = r.stretches.where((s) => s.code == code).firstOrNull;
    if (s == null) {
      return const Screen(
        'Stretch details',
        Center(child: Text('Stretch not found')),
      );
    }
    final officers = r.staff
        .where((u) => u.assignments.contains(code))
        .toList();
    final editable = s.decision.isEmpty;
    final issueCards = [
      for (final (i, issue) in s.issues.indexed)
        ExpansionTile(
          leading: CategoryIcon(issue.category),
          title: Text('${i + 1}. ${issue.title}'),
          subtitle: Text(issue.position, style: mono),
          children: [
            if (issue.gps case final gps?) ...[
              info('GPS coordinates', gps.coordinates),
              if (issue.manual != null) info('Issue placement', 'Manual'),
              info('GPS accuracy', gps.accuracyLabel),
              info('GPS captured', gps.capturedAt),
            ],
            Text(issue.displayBarrier),
            Text(issue.measure),
            photo(issue.photo, path: issue.photoPath, height: 100),
            if (editable)
              TextButton(
                onPressed: () => edit(c, r, s, i),
                child: const Text('Edit issue'),
              ),
          ],
        ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(review ? 'Submission Review' : s.name),
        actions: [
          if (!review)
            IconButton(
              tooltip: 'Export',
              onPressed: () => export(c, s, officers),
              icon: const Icon(Icons.download),
            ),
        ],
      ),
      bottomNavigationBar: ControlNav(review ? 1 : 0),
      body: SafeArea(
        child: content([
          Text('${s.code} • ${s.km}', style: mono),
          Align(
            alignment: Alignment.centerLeft,
            child: AnimatedSwitcher(
              duration: motion(c),
              child: statusChip(editable ? s.status : s.decision),
            ),
          ),
          Panel([
            if (review) ...[
              title(s.submitter),
              Text(
                '${r.staff.where((u) => u.name == s.submitter).firstOrNull?.id ?? ''} • Field Officer',
              ),
            ] else
              info(
                'Assigned officers',
                officers.isEmpty
                    ? 'Unassigned'
                    : officers.map((u) => u.name).join(', '),
              ),
            info(
              'Submission date',
              s.submitted.isEmpty ? 'Pending' : s.submitted,
            ),
          ]),
          if (!review)
            Panel([
              for (final type in categories)
                Row(
                  children: [
                    CategoryIcon(type),
                    const SizedBox(width: 8),
                    Expanded(
                      child: info(
                        type,
                        '${s.issues.where((i) => i.category == type).length}',
                      ),
                    ),
                  ],
                ),
              info('Total gap length', '${lengthOf(s)} m'),
            ]),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              height: 200,
              child: InteractiveMap([s], selected: s),
            ),
          ),
          if (review)
            Panel([
              info('Total issues', '${s.issues.length}'),
              for (final type in categories)
                Row(
                  children: [
                    CategoryIcon(type),
                    const SizedBox(width: 8),
                    Expanded(
                      child: info(
                        type,
                        '${s.issues.where((i) => i.category == type).length}',
                      ),
                    ),
                  ],
                ),
              info('Gap length', '${lengthOf(s)} m'),
              ...issueCards,
            ]),
          Panel([
            ExpansionTile(
              initiallyExpanded: review,
              shape: const Border(),
              collapsedShape: const Border(),
              tilePadding: EdgeInsets.zero,
              leading: const Icon(Icons.construction, color: blue),
              title: const Text('Barricade & repair details'),
              children: [
                info('Barricade types', s.years.keys.join(', ')),
                info(
                  'Construction years',
                  s.years.values.expand((v) => v).toSet().join(', '),
                ),
                info('Repairs undertaken', s.repairs ? s.repair : 'No'),
                info('Barrier done by', s.owner),
                if (editable)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      backgroundColor: const Color(0xffedf4ff),
                      foregroundColor: blue,
                    ),
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => edit(c, r, s),
                    label: const Text('Edit barricade details'),
                  ),
              ],
            ),
          ]),
          if (!review)
            Panel([
              ExpansionTile(
                title: Text('Recorded issues (${s.issues.length})'),
                children: issueCards,
              ),
            ]),
          if (review && editable) ...[
            action(
              'Approve',
              () => confirm(c, r, s, 'Approve'),
              Icons.verified,
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.red.shade800,
                backgroundColor: Colors.red.shade50,
                side: BorderSide(color: Colors.red.shade700),
              ),
              icon: const Icon(Icons.close),
              onPressed: () => confirm(c, r, s, 'Reject'),
              label: const Text('Reject'),
            ),
          ],
        ]),
      ),
    );
  }
}
