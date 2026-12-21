import 'package:latlong2/latlong.dart' show LatLng;

import '../../shared/geo.dart';
import '../../shared/damage.dart';
import '../../shared/ui.dart';
import '../../shared/location.dart';

void openStep(
  BuildContext c,
  Stretch s,
  int current,
  int target, {
  String? barricadeError,
  VoidCallback? saveDraft,
}) {
  if (target == current || s.submitted.isNotEmpty) return;
  final error = target > 0
      ? s.issuesError ?? (target == 2 ? barricadeError : null)
      : null;
  if (error != null) {
    ScaffoldMessenger.of(c)
      ..removeCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error)));
    return;
  }
  saveDraft?.call();
  final stage = ['active', 'barricade', 'review'][target];
  final path = '/home/stretch/${s.code}/$stage';
  if (target > current) {
    c.push(path);
  } else {
    c.go(path);
  }
}

Widget assessmentSteps(
  BuildContext c,
  Stretch s,
  int current, {
  required String? barricadeError,
  VoidCallback? saveDraft,
}) => Panel([
  Row(
    children: [
      for (final (index, label) in ['Issues', 'Barricade', 'Submit'].indexed)
        Expanded(
          child: Builder(
            builder: (c) {
              final locked =
                  index > 0 &&
                  (s.issuesError != null ||
                      index == 2 && barricadeError != null);
              final selected = index == current;
              final completed =
                  index < 2 &&
                  !locked &&
                  !selected &&
                  (index == 0
                      ? s.issuesError == null
                      : barricadeError == null &&
                            (current > index || s.progress >= 90));
              final filled = selected || completed;
              return Semantics(
                selected: selected,
                hint: locked
                    ? 'Locked'
                    : completed
                    ? 'Completed'
                    : null,
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => openStep(
                    c,
                    s,
                    current,
                    index,
                    barricadeError: barricadeError,
                    saveDraft: saveDraft,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        AnimatedContainer(
                          duration: motion(c),
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: filled
                                ? blue
                                : locked
                                ? line
                                : Colors.transparent,
                            border: Border.all(color: locked ? line : blue),
                          ),
                          alignment: Alignment.center,
                          child: AnimatedSwitcher(
                            duration: motion(c),
                            child: completed
                                ? const Icon(
                                    Icons.check,
                                    color: Colors.white,
                                    size: 17,
                                  )
                                : Text(
                                    '${index + 1}',
                                    style: TextStyle(
                                      color: selected
                                          ? Colors.white
                                          : locked
                                          ? Colors.blueGrey
                                          : blue,
                                      fontSize: 13,
                                    ),
                                  ),
                          ),
                        ),
                        Text(label),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
    ],
  ),
  TweenAnimationBuilder<double>(
    duration: motion(c),
    tween: Tween(begin: current / 3, end: (current + 1) / 3),
    builder: (_, value, _) => LinearProgressIndicator(value: value),
  ),
]);

class LiveAssessmentLocation extends ConsumerWidget {
  final Stretch stretch;
  const LiveAssessmentLocation(this.stretch, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = ref.watch(assessmentLocation);
    final fix = location.fix;
    return Panel([
      title('Current GPS location'),
      if (fix != null) ...[
        Text(fix.coordinates, style: mono),
        Text('Accuracy ${fix.accuracyLabel}'),
        distanceNotice(stretch, fix),
      ] else
        Text(location.error ?? 'Waiting for a GPS fix'),
      if (location.error != null)
        TextButton(
          onPressed: location.retry,
          child: const Text('Retry live GPS'),
        ),
      SizedBox(
        height: 225,
        child: InteractiveMap([stretch], selected: stretch, fix: fix),
      ),
    ]);
  }
}

class Active extends ConsumerWidget {
  final Stretch s;
  const Active(this.s, {super.key});
  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final repo = ref.watch(repository);
    Future<void> select(bool yes) async {
      if (!yes && s.issues.isNotEmpty) {
        final ok = await showDialog<bool>(
          context: c,
          builder: (d) => AlertDialog(
            title: const Text('Mark this stretch intact?'),
            content: Text(
              'This clears the ${s.issues.length} recorded issues from this mock assessment.',
            ),
            actions: [
              TextButton(
                onPressed: () => d.pop(false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => d.pop(true),
                child: const Text('Clear issues'),
              ),
            ],
          ),
        );
        if (ok != true) return;
      }
      repo.update(s, () {
        if (s.found != yes) s.reviewConfirmed = false;
        s.found = yes;
        if (!yes) s.issues.clear();
      });
    }

    return Screen(
      'Active Assessment',
      content([
        assessmentSteps(c, s, 0, barricadeError: s.barricadeError()),
        Panel([
          title('Did you find any issues on this stretch?'),
          for (final yes in [true, false])
            ListTile(
              onTap: () => select(yes),
              selected: s.found == yes,
              selectedTileColor: blue.withValues(alpha: .07),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              leading: Icon(
                yes
                    ? Icons.report_problem_outlined
                    : Icons.verified_user_outlined,
              ),
              title: Text(yes ? 'Yes, record issues' : 'No, barrier is intact'),
              subtitle: Text(
                yes
                    ? 'Gap, damage, breach or other.'
                    : 'The whole stretch is in good condition.',
              ),
              trailing: Icon(
                s.found == yes
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked,
              ),
            ),
        ]),
        if (s.found == true)
          Panel([
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                title('Recorded issues (${s.issues.length})'),
                TextButton.icon(
                  onPressed: () => c.push('/home/stretch/${s.code}/record'),
                  icon: const Icon(Icons.add),
                  label: const Text('Add issue'),
                ),
              ],
            ),
            for (final i in s.issues) ...[
              issueTile(c, s, i),
              if (i.category == 'Damage' && s.submitted.isEmpty)
                DamageButton(s, i.damage, i.gps, (p) {
                  ref.read(repository).update(s, () {
                    s.issues[s.issues.indexOf(i)] = i.withDamage(p);
                    s.reviewConfirmed = false;
                  });
                }),
            ],
          ]),
        LiveAssessmentLocation(s),
      ]),
      stretch: s,
      footer: action(
        'Continue to barricade details',
        s.issuesError != null ? null : () => openStep(c, s, 0, 1),
      ),
    );
  }
}

class RecordIssue extends ConsumerStatefulWidget {
  final Stretch s;
  const RecordIssue(this.s, {super.key});
  @override
  ConsumerState<RecordIssue> createState() => _Record();
}

class _Record extends ConsumerState<RecordIssue> {
  final form = GlobalKey<FormState>();
  String category = 'Gap',
      barrier = barriers.first,
      customBarrier = '',
      customType = '',
      measure = '',
      length = '';
  GpsFix? gps;
  LatLng? manual;
  DamagePortion? damage;
  Future<void> chooseCategory(String next) async {
    if (next == category) return;
    if (damage != null) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Discard damaged portion?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (!mounted || discard != true) return;
    }
    setState(() {
      category = next;
      damage = null;
    });
  }

  Future<void> pick() async {
    final result = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (_) => LocationPicker(widget.s, manual, gps)),
    );
    if (mounted && result != null) setState(() => manual = result);
  }

  bool capturing = false;
  String? captureError;

  Future<void> capture() async {
    setState(() {
      capturing = true;
      captureError = null;
    });
    try {
      final fix = await ref.read(deviceLocation).capture();
      if (mounted) setState(() => gps = fix);
    } catch (error) {
      if (mounted) setState(() => captureError = locationError(error));
    } finally {
      if (mounted) setState(() => capturing = false);
    }
  }

  bool saved = false;
  int? image;
  Widget customField(
    String label,
    String initial,
    ValueChanged<String> change,
  ) => TextFormField(
    key: ValueKey(label),
    initialValue: initial,
    decoration: InputDecoration(labelText: label),
    onChanged: change,
    validator: (v) => (v ?? '').trim().isEmpty ? label : null,
  );
  Future<void> gallery() async {
    final n = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            title('Demo gallery'),
            for (final n in [0, 1, 2])
              ListTile(
                leading: photo(n, width: 60, height: 40),
                title: Text('${categories[n]} field sample'),
                onTap: () => c.pop(n),
              ),
          ],
        ),
      ),
    );
    if (mounted && n != null) setState(() => image = n);
  }

  @override
  Widget build(BuildContext c) {
    final measured = ['Gap', 'Breach'].contains(category);
    return DraftGuard(
      draft: 'this issue',
      dirty:
          !saved &&
          (category != 'Gap' ||
              barrier != barriers.first ||
              manual != null ||
              gps != null ||
              image != null ||
              length.isNotEmpty ||
              measure.isNotEmpty),
      child: Screen(
        'Record Issue',
        Form(
          key: form,
          child: content([
            Panel([
              title('Issue type'),
              chips(categories, category, chooseCategory),
              if (category == 'Damage')
                DamageButton(
                  widget.s,
                  damage,
                  gps,
                  (p) => setState(() => damage = p),
                ),
              const SizedBox(height: 4),
              if (category == 'Other')
                customField(
                  'Specify issue type',
                  customType,
                  (v) => customType = v,
                ),
              ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: const BorderSide(color: line),
                ),
                title: const Text('Barricade type'),
                subtitle: Text(barrier),
                trailing: const Icon(Icons.expand_more),
                onTap: () async {
                  final choice = await showModalBottomSheet<String>(
                    context: c,
                    showDragHandle: true,
                    useSafeArea: true,
                    builder: (sheet) => ListView(
                      shrinkWrap: true,
                      children: [
                        for (final option in barriers)
                          ListTile(
                            title: Text(option),
                            selected: barrier == option,
                            selectedTileColor: const Color(0xffeaf2ff),
                            trailing: barrier == option
                                ? const Icon(Icons.check)
                                : null,
                            onTap: () => Navigator.pop(sheet, option),
                          ),
                      ],
                    ),
                  );
                  if (mounted && choice != null) {
                    setState(() => barrier = choice);
                  }
                },
              ),
              AnimatedSize(
                duration: motion(c, 280),
                child: barrier == barriers.last
                    ? customField(
                        'Specify barricade type',
                        customBarrier,
                        (v) => customBarrier = v,
                      )
                    : const SizedBox.shrink(),
              ),
              if (measured)
                TextFormField(
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: '$category length (meters)',
                    suffixText: 'm',
                  ),
                  onChanged: (v) => setState(() => length = v),
                  validator: (v) {
                    final n = double.tryParse(v ?? '');
                    return n != null && n.isFinite && n > 0
                        ? null
                        : 'Enter a positive length';
                  },
                ),
            ]),
            Panel([
              title('GPS coordinates'),
              if (gps case final fix?) ...[
                Text(fix.coordinates, style: mono),
                Text('Accuracy ${fix.accuracyLabel}'),
                Text('Captured ${fix.capturedAt}'),
              ],
              if (captureError case final error?)
                Semantics(liveRegion: true, child: Text(error)),
              OutlinedButton.icon(
                onPressed: capturing ? null : capture,
                icon: capturing
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
                label: Text(
                  capturing
                      ? 'Capturing GPS location…'
                      : captureError != null
                      ? 'Retry GPS capture'
                      : gps == null
                      ? 'Get location'
                      : 'Recapture GPS location',
                ),
              ),
              OutlinedButton.icon(
                onPressed: capturing ? null : pick,
                icon: const Icon(Icons.add_location_alt_outlined),
                label: const Text('Add on map'),
              ),
              if (manual case final p?) ...[
                Text('Manual issue location: ${coordinateLabel(p)}'),
                TextButton(
                  onPressed: () => setState(() => manual = null),
                  child: const Text('Use GPS for issue'),
                ),
                if (gps == null) const Text('GPS capture is still required.'),
              ],
              Consumer(
                builder: (_, ref, child) {
                  final current = ref.watch(assessmentLocation).fix ?? gps;
                  return current == null
                      ? const SizedBox.shrink()
                      : distanceNotice(widget.s, current);
                },
              ),
            ]),
            Panel([
              title('Issue photograph'),
              if (image != null)
                photo(image!, height: 150, width: double.infinity),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () =>
                        setState(() => image = ((image ?? -1) + 1) % 3),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: Text(
                      image == null ? 'Demo capture' : 'Retake sample',
                    ),
                  ),
                  TextButton.icon(
                    onPressed: gallery,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Gallery'),
                  ),
                ],
              ),
            ]),
            Panel([
              TextFormField(
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(
                  labelText: 'Suggested remedial measure',
                ),
                onChanged: (v) => setState(() => measure = v.trim()),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Describe the suggested repair'
                    : null,
              ),
            ]),
          ]),
        ),
        stretch: widget.s,
        footer: action(
          'Save issue',
          capturing
              ? null
              : () {
                  if (saved || !form.currentState!.validate()) return;
                  if (gps == null || image == null) {
                    ScaffoldMessenger.of(c).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Capture a GPS location and choose a field image.',
                        ),
                      ),
                    );
                    return;
                  }
                  saved = true;
                  ref.read(repository).update(widget.s, () {
                    widget.s.issues.add(
                      Issue(
                        category,
                        barrier,
                        '',
                        measure,
                        measured ? double.parse(length) : damage?.metres ?? 0,
                        image!,
                        today(),
                        gps: gps,
                        manual: manual,
                        damage: damage,
                        customBarrier: barrier == barriers.last
                            ? customBarrier.trim()
                            : '',
                        customType: category == 'Other'
                            ? customType.trim()
                            : '',
                      ),
                    );
                    widget.s.found = true;
                    widget.s.reviewConfirmed = false;
                  });
                  c.pop();
                },
          Icons.check,
        ),
      ),
    );
  }
}

class Barricade extends ConsumerStatefulWidget {
  final Stretch s;
  const Barricade(this.s, {super.key});
  @override
  ConsumerState<Barricade> createState() => _Barricade();
}

class _Barricade extends ConsumerState<Barricade> {
  late final years = {
    for (final e in widget.s.years.entries) e.key: [...e.value],
  };
  late bool repairs = widget.s.repairs;
  late String repair = widget.s.repair, owner = widget.s.owner;
  String error = '';
  String? get validation => widget.s.barricadeError(
    draftYears: years,
    draftRepairs: repairs,
    draftRepair: repair,
  );

  bool get draftChanged =>
      repairs != widget.s.repairs ||
      owner != widget.s.owner ||
      repair != widget.s.repair ||
      years.length != widget.s.years.length ||
      years.entries.any(
        (e) => e.value.join(',') != widget.s.years[e.key]?.join(','),
      );

  void saveDraft() {
    final s = widget.s;
    ref.read(repository).update(s, () {
      if (draftChanged) s.reviewConfirmed = false;
      s.years = {
        for (final e in years.entries) e.key: [...e.value],
      };
      s.repairs = repairs;
      s.repair = repair;
      s.owner = owner;
      if (validation == null) {
        s.progress = 90;
      } else if (s.progress == 90) {
        s.progress = 65;
      }
    });
  }

  Future<void> year(String b) async {
    final current = DateTime.now().year;
    final v = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(
          children: [
            title('Construction year'),
            Expanded(
              child: ListView.builder(
                itemCount: current - 1899,
                itemBuilder: (c, i) => ListTile(
                  title: Text('${current - i}'),
                  onTap: () => c.pop(current - i),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (mounted && v != null && !years[b]!.contains(v)) {
      setState(() => years[b]!.add(v));
    }
  }

  @override
  Widget build(BuildContext c) => DraftGuard(
    draft: 'barricade changes',
    dirty: draftChanged,
    child: Screen(
      'Barricade Details',
      content([
        assessmentSteps(
          c,
          widget.s,
          1,
          barricadeError: validation,
          saveDraft: saveDraft,
        ),
        Panel([
          title('Barricade types present'),
          const Text('Select all barrier types along this stretch.'),
          for (final (n, b) in barriers.indexed)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(b),
              secondary: Icon(
                [
                  Icons.fence,
                  Icons.landscape,
                  Icons.solar_power,
                  Icons.grid_on,
                  Icons.more_horiz,
                ][n],
              ),
              value: years.containsKey(b),
              onChanged: (v) => setState(() {
                if (v == true) {
                  years[b] = [];
                } else {
                  years.remove(b);
                }
              }),
            ),
        ]),
        if (years.isNotEmpty)
          Panel([
            title('Construction years'),
            for (final e in years.entries) ...[
              Text(e.key),
              Wrap(
                spacing: 6,
                children: [
                  for (final y in e.value)
                    InputChip(
                      label: Text('$y'),
                      onDeleted: () => setState(() => e.value.remove(y)),
                    ),
                  ActionChip(
                    label: const Text('Add year'),
                    avatar: const Icon(Icons.add),
                    onPressed: () => year(e.key),
                  ),
                ],
              ),
            ],
          ]),
        Panel([
          title('Repairs undertaken in the last two years?'),
          chips(
            ['Yes', 'No'],
            repairs ? 'Yes' : 'No',
            (v) => setState(() => repairs = v == 'Yes'),
          ),
          if (repairs)
            TextFormField(
              initialValue: repair,
              minLines: 2,
              maxLines: 4,
              onChanged: (v) => setState(() => repair = v.trim()),
              decoration: const InputDecoration(labelText: 'Repair summary'),
            ),
        ]),
        Panel([
          title('Barrier done by'),
          chips(
            ['Territorial', 'NTR', 'Others'],
            owner,
            (v) => setState(() => owner = v),
          ),
        ]),
        LiveAssessmentLocation(widget.s),
      ]),
      stretch: widget.s,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (error.isNotEmpty)
            Text(error, style: const TextStyle(color: Colors.red)),
          action('Save barricade details', () {
            if (validation case final message?) {
              setState(() => error = message);
              return;
            }
            openStep(
              c,
              widget.s,
              1,
              2,
              barricadeError: validation,
              saveDraft: saveDraft,
            );
          }),
        ],
      ),
    ),
  );
}

Widget facts(Stretch s) => Column(
  children: [
    info('Barricade types', s.years.keys.join(', ')),
    info('Construction years', s.years.values.expand((v) => v).join(', ')),
    info('Repairs (last 2 yrs)', s.repairs ? 'Yes — ${s.repair}' : 'No'),
    info('Barrier done by', s.owner),
  ],
);

class Review extends ConsumerWidget {
  final Stretch s;
  const Review(this.s, {super.key});

  @override
  Widget build(BuildContext c, WidgetRef ref) {
    final repo = ref.watch(repository);
    return Screen(
      'Review & Submit',
      content([
        assessmentSteps(c, s, 2, barricadeError: s.barricadeError()),
        Panel([
          Center(
            child: SizedBox.square(
              dimension: 64,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox.expand(
                    child: TweenAnimationBuilder<double>(
                      duration: motion(c),
                      tween: Tween(begin: 0, end: 1),
                      builder: (_, v, _) => CircularProgressIndicator(
                        value: v,
                        color: const Color(0xff16a34a),
                        backgroundColor: line,
                      ),
                    ),
                  ),
                  const Text("100%", style: mono),
                ],
              ),
            ),
          ),
          title('Assessment complete'),
          const Text(
            'All required sections are filled. Confirm below to submit.',
          ),
          const Text('Demo submission is held in this session.'),
        ]),
        Panel([
          title('Recorded issues (${s.issues.length})'),
          if (s.issues.any((i) => i.damage != null))
            SizedBox(
              height: 280,
              child: InteractiveMap([s], selected: s, details: true),
            ),
          for (final i in s.issues) issueTile(c, s, i),
          if (s.issues.isEmpty) const Text('Barrier is intact'),
          TextButton.icon(
            onPressed: () => openStep(c, s, 2, 0),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit issues'),
          ),
        ]),
        Panel([
          title('Barricade details'),
          facts(s),
          TextButton.icon(
            onPressed: () => openStep(c, s, 2, 1),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit barricade details'),
          ),
        ]),
        CheckboxListTile(
          value: s.reviewConfirmed,
          title: const Text(
            'I have assessed the complete stretch and all issues are saved.',
          ),
          onChanged: (v) =>
              repo.update(s, () => s.reviewConfirmed = v ?? false),
        ),
        LiveAssessmentLocation(s),
      ]),
      stretch: s,
      footer: action(
        'Final Submit',
        s.reviewConfirmed && s.issuesError == null && s.barricadeError() == null
            ? () {
                ref.read(repository).submit(s);
                if (s.submitted.isNotEmpty) {
                  c.go('/home/stretch/${s.code}/submitted');
                }
              }
            : null,
        Icons.task_alt,
      ),
    );
  }
}

class Submitted extends StatelessWidget {
  final Stretch s;
  const Submitted(this.s, {super.key});
  @override
  Widget build(BuildContext c) => Screen(
    s.name,
    content([
      Text('${s.code}  •  ${s.km}', style: mono),
      const SizedBox(height: 12),
      Panel([
        SizedBox(
          height: 175,
          width: double.infinity,
          child: InteractiveMap([s], selected: s, details: true),
        ),
        Text(
          '✓  Submitted ${s.submitted}',
          style: const TextStyle(color: Color(0xff136c36)),
        ),
      ]),
      Panel([
        ExpansionTile(
          initiallyExpanded: true,
          tilePadding: EdgeInsets.zero,
          title: title('Barricade & repair details'),
          leading: const Icon(Icons.lock_outline),
          children: [facts(s)],
        ),
      ]),
      Panel([
        title('Recorded issues (${s.issues.length})'),
        if (s.issues.isEmpty) const Text('Barrier is intact'),
        for (final i in s.issues) ...[issueTile(c, s, i), Text(i.measure)],
      ]),
    ]),
    tab: 0,
  );
}

Widget distanceNotice(Stretch s, GpsFix gps) {
  final d = distanceToRoute(gps.point, routes(s));
  if (d == null) return const SizedBox.shrink();
  final message = warning(d, s.code);
  return message == null
      ? Text('${distanceLabel(d)} from ${s.code}')
      : ColoredBox(
          color: const Color(0xfffff3db),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Text(
              message,
              style: const TextStyle(color: Color(0xff834600)),
            ),
          ),
        );
}

class LocationPicker extends ConsumerStatefulWidget {
  final Stretch stretch;
  final LatLng? initial;
  final GpsFix? captured;
  const LocationPicker(this.stretch, this.initial, this.captured, {super.key});
  @override
  ConsumerState<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends ConsumerState<LocationPicker> {
  late LatLng? pin = widget.initial;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Place issue on map')),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: InteractiveMap(
              [widget.stretch],
              selected: widget.stretch,
              fix: ref.watch(assessmentLocation).fix ?? widget.captured,
              pin: pin,
              onPick: (p) => setState(() => pin = p),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              pin == null
                  ? 'Tap the map to place the issue'
                  : coordinateLabel(pin!),
              style: mono,
            ),
          ),
          OverflowBar(
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: pin == null
                    ? null
                    : () => Navigator.pop(context, pin),
                child: const Text('Confirm location'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
