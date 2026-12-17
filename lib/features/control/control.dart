import '../../shared/ui.dart';
export 'forms.dart';
export 'details.dart';

const destinations = ['Stretches', 'Submissions', 'Users', 'Profile'];
const locations = [
  '/control',
  '/control/submissions',
  '/control/users',
  '/control/profile',
];

class ControlNav extends StatelessWidget {
  final int index;
  const ControlNav(this.index, {super.key});
  @override
  Widget build(BuildContext c) => NavigationBar(
    selectedIndex: index,
    animationDuration: motion(c),
    onDestinationSelected: (i) => c.go(locations[i]),
    destinations: [
      for (final (i, icon) in [
        Icons.map_outlined,
        Icons.assignment_turned_in_outlined,
        Icons.group_outlined,
        Icons.person_outline,
      ].indexed)
        NavigationDestination(icon: Icon(icon), label: destinations[i]),
    ],
  );
}

DateTime submittedOn(String value) {
  final parts = value.split(' ');
  return DateTime(
    int.parse(parts[2]),
    'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec'
            .split(' ')
            .indexOf(parts[1]) +
        1,
    int.parse(parts[0]),
  );
}

String lengthOf(Stretch s) => s.issues
    .fold<double>(0, (n, i) => n + i.length)
    .toStringAsFixed(1)
    .replaceFirst(RegExp(r'\.0$'), '');

class ControlHome extends ConsumerStatefulWidget {
  final int tab;
  const ControlHome(this.tab, {super.key});
  @override
  ConsumerState<ControlHome> createState() => _ControlHome();
}

class _ControlHome extends ConsumerState<ControlHome> {
  final sheet = DraggableScrollableController();
  @override
  void dispose() {
    sheet.dispose();
    super.dispose();
  }

  String filter = 'All', query = '';
  bool newest = true;
  Widget search(String hint) => TextField(
    onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
    decoration: InputDecoration(
      hintText: hint,
      prefixIcon: const Icon(Icons.search),
    ),
  );
  bool matches(String value) => value.toLowerCase().contains(query);
  Widget filters(List<String> options) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: chips(options, filter, (v) => setState(() => filter = v)),
  );
  @override
  Widget build(BuildContext c) {
    final r = ref.watch(repository);
    late final stretches = r.stretches
        .where(
          (s) =>
              matches('${s.code} ${s.name}') &&
              (filter == 'All' || filter == s.status),
        )
        .toList();
    late final submissions =
        r.stretches
            .where(
              (s) =>
                  s.submitted.isNotEmpty &&
                  matches('${s.code} ${s.name} ${s.submitter}') &&
                  (filter != 'With gaps' ||
                      s.issues.any((i) => i.category == 'Gap')) &&
                  (filter != 'Last 7 days' ||
                      DateTime.now()
                              .difference(submittedOn(s.submitted))
                              .inDays <
                          7),
            )
            .toList()
          ..sort(
            (a, b) =>
                (newest ? -1 : 1) *
                submittedOn(a.submitted).compareTo(submittedOn(b.submitted)),
          );
    late final users = r.staff
        .where(
          (u) =>
              matches('${u.name} ${u.email} ${u.id}') &&
              (filter == 'All' || filter == u.role || filter == u.status),
        )
        .toList();
    late final me = r.currentStaff;
    return Scaffold(
      appBar: widget.tab == 0
          ? null
          : AppBar(
              title: Text(destinations[widget.tab]),
              actions: [
                if (widget.tab == 2)
                  TextButton.icon(
                    onPressed: () => c.push('/control/users/new'),
                    icon: const Icon(Icons.person_add),
                    label: const Text('Add User'),
                  ),
                if (widget.tab == 1)
                  TextButton(
                    onPressed: () => setState(() => newest = !newest),
                    child: Text(newest ? 'Newest first' : 'Oldest first'),
                  ),
              ],
            ),
      bottomNavigationBar: ControlNav(widget.tab),
      body: SafeArea(
        child: switch (widget.tab) {
          0 => LayoutBuilder(
            builder: (c, b) => Stack(
              children: [
                ListenableBuilder(
                  listenable: sheet,
                  builder: (c, map) => Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height:
                        b.maxHeight *
                        (1 - (sheet.isAttached ? sheet.size : .54)),
                    child: map!,
                  ),
                  child: InteractiveMap(
                    (layers) => Stack(
                      fit: StackFit.expand,
                      children: [
                        terrain(overview: true),
                        if (layers) StretchMarkers(r.stretches, stretches),
                      ],
                    ),
                    toolbarTop: 68,
                    legend: mapLegend(const [
                      'In progress',
                      'Submitted',
                      'Not started',
                    ], statuses: true),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 16,
                  right: 16,
                  child: search('Search stretches'),
                ),
                DraggableScrollableSheet(
                  controller: sheet,
                  snap: true,
                  snapSizes: const [.54],
                  initialChildSize: .54,
                  minChildSize: .32,
                  maxChildSize: (1 - 174 / b.maxHeight).clamp(.54, .85),
                  builder: (c, scroll) => Material(
                    color: ground,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListView.builder(
                      controller: scroll,
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.all(16),
                      itemCount: 2,
                      itemBuilder: (c, index) {
                        if (index == 0) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Center(
                                child: Container(
                                  width: 40,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: line,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: countedTitle(
                                      'Stretch Register',
                                      stretches.length,
                                    ),
                                  ),
                                  TextButton.icon(
                                    onPressed: () => c.push('/control/new'),
                                    icon: const Icon(Icons.upload_file),
                                    label: const Text('Add KML'),
                                  ),
                                ],
                              ),
                              filters([
                                'All',
                                'Not started',
                                'In progress',
                                'Submitted',
                              ]),
                            ],
                          );
                        }
                        return filteredResults(
                          c,
                          (filter, query),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (stretches.isEmpty)
                                const Text('No matching stretches'),
                              for (final s in stretches)
                                Panel([
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: title(s.name),
                                    subtitle: Text(s.code, style: mono),
                                    trailing: TextButton(
                                      onPressed: () =>
                                          c.push('/control/stretch/${s.code}'),
                                      style: TextButton.styleFrom(
                                        backgroundColor: const Color(
                                          0xffeaf2ff,
                                        ),
                                      ),
                                      child: const Text('Open'),
                                    ),
                                  ),
                                  Wrap(
                                    spacing: 8,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      statusChip(s.status),
                                      metrics(s),
                                    ],
                                  ),
                                  if (s.years.isNotEmpty)
                                    Text(s.years.keys.join(', ')),
                                ]),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
          1 => content([
            search('Search submissions'),
            filters(['All dates', 'Last 7 days', 'With gaps']),
            filteredResults(
              c,
              (filter, query),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final s in submissions)
                    Panel([
                      Text('${s.code} • ${s.km}', style: mono),
                      title(s.name),
                      Text(
                        '${issueCount(s.issues.length)} • Total gap: ${lengthOf(s)} m',
                      ),
                      if (s.issues.isNotEmpty)
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final type in categories)
                              if (s.issues.any((i) => i.category == type))
                                Chip(
                                  avatar: CategoryIcon(type),
                                  label: Text(
                                    '${s.issues.where((i) => i.category == type).length} $type',
                                  ),
                                ),
                          ],
                        ),
                      info('Officer', s.submitter),
                      info(
                        s.decision.isEmpty ? 'Submitted' : s.decision,
                        s.submitted,
                      ),
                      action(
                        'Review',
                        () => c.push('/control/submissions/${s.code}'),
                      ),
                    ]),
                  if (submissions.isEmpty)
                    const Text('No matching submissions'),
                ],
              ),
            ),
          ]),
          2 => content([
            search('Search users'),
            filters(['All', fieldStaff, controlStaff, temporary]),
            Panel([
              info('Total users', '${r.staff.length}'),
              for (final role in [fieldStaff, controlStaff])
                info(
                  'Active ${role.toLowerCase()}',
                  '${r.staff.where((u) => u.role == role && u.status == "Active").length}',
                ),
              info(
                'On temp password',
                '${r.staff.where((u) => u.status == temporary).length}',
              ),
            ]),
            filteredResults(
              c,
              (filter, query),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final u in users)
                    Panel([
                      title(u.name),
                      Text(u.email),
                      Text('${u.id} • ${u.role}', style: mono),
                      info(
                        u.status,
                        u.role == controlStaff
                            ? 'All stretches'
                            : '${u.assignments.length} stretches',
                      ),
                      action(
                        'Manage',
                        () => c.push(
                          '/control/users/edit/${Uri.encodeComponent(u.id)}',
                        ),
                      ),
                    ]),
                  if (users.isEmpty) const Text('No matching users'),
                ],
              ),
            ),
          ]),
          _ => content([
            Panel([
              Center(
                child: CircleAvatar(
                  radius: 36,
                  child: Text(
                    (me?.name ?? r.email)
                        .split(' ')
                        .where((v) => v.isNotEmpty)
                        .take(2)
                        .map((v) => v.characters.first)
                        .join()
                        .toUpperCase(),
                    style: heading,
                  ),
                ),
              ),
              Center(child: title(me?.name ?? r.email)),
              Center(child: Text(me?.email ?? r.email)),
              const Center(child: Chip(label: Text('Control Room'))),
            ]),
            Panel([
              title('Account details'),
              info('Employee ID', me?.id ?? '—'),
              info('Work email', me?.email ?? r.email),
              info('Mobile number', me?.mobile ?? '—'),
              info('Role', 'Control Room'),
              info('Account status', me?.status ?? 'Active'),
            ]),
            OutlinedButton.icon(
              onPressed: () {
                r.logout();
                c.go('/');
              },
              icon: const Icon(Icons.logout),
              label: const Text('Sign out'),
            ),
          ]),
        },
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    if (widget.tab == 1) filter = 'All dates';
  }
}
