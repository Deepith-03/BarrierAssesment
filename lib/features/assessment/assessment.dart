import '../../shared/ui.dart';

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
        s.found = yes;
        if (!yes) s.issues.clear();
      });
    }

    return Screen(
      'Active Assessment',
      content([
        progressSteps(0),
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
            for (final i in s.issues) issueTile(c, s, i),
          ]),
      ]),
      stretch: s,
      footer: action(
        'Continue to barricade details',
        s.found == null || (s.found == true && s.issues.isEmpty)
            ? null
            : () => c.push('/home/stretch/${s.code}/barricade'),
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
      length = '',
      gps = '';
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
              gps.isNotEmpty ||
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
              chips(categories, category, (v) => setState(() => category = v)),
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
              Text(
                gps.isEmpty ? 'Sample location available' : gps,
                style: mono,
              ),
              OutlinedButton.icon(
                onPressed: () => setState(
                  () => gps = coordinates[widget.s.issues.length % 3],
                ),
                icon: const Icon(Icons.my_location),
                label: const Text('Capture mock location'),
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
        footer: action('Save issue', () {
          if (saved || !form.currentState!.validate()) return;
          if (gps.isEmpty || image == null) {
            ScaffoldMessenger.of(c).showSnackBar(
              const SnackBar(
                content: Text(
                  'Capture a mock location and choose a field image.',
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
                gps,
                measure,
                measured ? double.parse(length) : 0,
                image!,
                today(),
                customBarrier: barrier == barriers.last
                    ? customBarrier.trim()
                    : '',
                customType: category == 'Other' ? customType.trim() : '',
              ),
            );
            widget.s.found = true;
          });
          c.pop();
        }, Icons.check),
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
    dirty:
        repairs != widget.s.repairs ||
        owner != widget.s.owner ||
        repair != widget.s.repair ||
        years.length != widget.s.years.length ||
        years.entries.any(
          (e) => e.value.join(',') != widget.s.years[e.key]?.join(','),
        ),
    child: Screen(
      'Barricade Details',
      content([
        progressSteps(1),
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
      ]),
      stretch: widget.s,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (error.isNotEmpty)
            Text(error, style: const TextStyle(color: Colors.red)),
          action('Save barricade details', () {
            if (years.isEmpty ||
                years.values.any((v) => v.isEmpty) ||
                repairs && repair.isEmpty) {
              setState(
                () => error = 'Select a barrier and year for each type, and describe any repairs.',
              );
              return;
            }
            ref.read(repository).update(widget.s, () {
              widget.s.years = {
                for (final e in years.entries) e.key: [...e.value],
              };
              widget.s.repairs = repairs;
              widget.s.repair = repairs ? repair : '';
              widget.s.owner = owner;
              widget.s.progress = 90;
            });
            c.push('/home/stretch/${widget.s.code}/review');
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

class Review extends ConsumerStatefulWidget {
  final Stretch s;
  const Review(this.s, {super.key});
  @override
  ConsumerState<Review> createState() => _Review();
}

class _Review extends ConsumerState<Review> {
  bool confirmed = false;
  @override
  Widget build(BuildContext c) {
    final s = widget.s;
    return Screen(
      'Review & Submit',
      content([
        progressSteps(2),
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
          for (final i in s.issues) issueTile(c, s, i),
          if (s.issues.isEmpty) const Text('Barrier is intact'),
          TextButton.icon(
            onPressed: () => c.go('/home/stretch/${s.code}/active'),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit issues'),
          ),
        ]),
        Panel([
          title('Barricade details'),
          facts(s),
          TextButton.icon(
            onPressed: () => c.pop(),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit barricade details'),
          ),
        ]),
        CheckboxListTile(
          value: confirmed,
          title: const Text(
            'I have assessed the complete stretch and all issues are saved.',
          ),
          onChanged: (v) => setState(() => confirmed = v!),
        ),
      ]),
      stretch: s,
      footer: action(
        'Final Submit',
        confirmed
            ? () {
                ref.read(repository).submit(s);
                c.go('/home/stretch/${s.code}/submitted');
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
          child: InteractiveMap(
            (layers) => routePreview(s, layers, details: true),
          ),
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
