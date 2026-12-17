import '../../shared/ui.dart';

class MyIssues extends ConsumerStatefulWidget {
  const MyIssues({super.key});
  @override
  ConsumerState<MyIssues> createState() => _MyIssues();
}

class _MyIssues extends ConsumerState<MyIssues> {
  String filter = 'All', query = '';
  @override
  Widget build(BuildContext c) {
    final all = ref.watch(repository).assignedStretches;
    final items = [
      for (final s in all)
        for (final i in s.issues)
          if ((filter == 'All' || i.category == filter) &&
              '${s.name} ${s.code} ${i.category} ${i.barrier} ${i.position}'
                  .toLowerCase()
                  .contains(query.toLowerCase()))
            (s, i),
    ];
    return Screen(
      'My Issues   ${items.length}',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Field Officer Log'),
                const SizedBox(height: 8),
                TextField(
                  decoration: const InputDecoration(
                    hintText: 'Search issues',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (v) => setState(() => query = v),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: chips(
                    ['All', ...categories],
                    filter,
                    (v) => setState(() => filter = v),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filteredResults(
              c,
              (filter, query),
              items.isEmpty
                  ? const Center(child: Text('No matching issues'))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: items.length,
                      itemBuilder: (c, n) {
                        final (s, i) = items[n];
                        return SlideTransition(
                          position:
                              (ModalRoute.of(c)?.animation ??
                                      kAlwaysCompleteAnimation)
                                  .drive(CurveTween(curve: Curves.easeOutCubic))
                                  .drive(
                                    Tween(
                                      begin: const Offset(0, .04),
                                      end: Offset.zero,
                                    ),
                                  ),
                          child: listEntrance(
                            c,
                            n,
                            Panel([
                              InkWell(
                                onTap: () => c.push(
                                  '/home/stretch/${s.code}/issue/${s.issues.indexOf(i)}',
                                ),
                                child: Row(
                                  children: [
                                    issuePhoto(c, i, height: 78, width: 70),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          title(i.title),
                                          Text(
                                            s.status,
                                            style: TextStyle(
                                              color: s.submitted.isEmpty
                                                  ? blue
                                                  : Colors.green.shade800,
                                            ),
                                          ),
                                          Text(i.barrier),
                                          Text(
                                            '${s.code} • ${i.position.split(',').first}',
                                            style: mono,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.chevron_right),
                                  ],
                                ),
                              ),
                            ]),
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
      tab: 1,
    );
  }
}

Widget issuePhoto(
  BuildContext c,
  Issue issue, {
  required double height,
  required double width,
}) {
  final image = photo(issue.photo, height: height, width: width);
  return MediaQuery.disableAnimationsOf(c)
      ? image
      : Hero(tag: issue, child: image);
}

class IssueDetails extends StatelessWidget {
  final Stretch s;
  final Issue i;
  const IssueDetails(this.s, this.i, {super.key});
  @override
  Widget build(BuildContext c) => Screen(
    'Issue Details',
    content([
      Panel([
        issuePhoto(c, i, height: 190, width: double.infinity),
        title(i.title),
        Text('${s.status}  •  Captured ${i.date}'),
      ]),
      Panel([
        title('Assessment details'),
        info('Associated stretch', '${s.name} (${s.code})'),
        info('Barricade type', i.barrier),
        if (i.length > 0) info('Length', '${i.length} m'),
        info('GPS coordinates', i.position),
      ]),
      Panel([
        title('Issue location'),
        const Text('Mock GPS • ±3 m'),
        SizedBox(
          height: 145,
          width: double.infinity,
          child: InteractiveMap(
            (layers) => Stack(
              fit: StackFit.expand,
              children: [
                terrain(),
                if (layers)
                  Center(
                    child: Icon(
                      Icons.location_pin,
                      color: colors[categories.indexOf(i.category)],
                      size: 36,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ]),
      Panel([title('Suggested remedial measure'), Text(i.measure)]),
    ]),
    tab: 1,
  );
}
