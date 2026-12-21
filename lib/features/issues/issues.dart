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
              '${s.name} ${s.code} ${i.category} ${i.displayType} ${i.displayBarrier} ${i.position}'
                  .toLowerCase()
                  .contains(query.toLowerCase()))
            (s, i),
    ];
    return Screen(
      'My Issues',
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
                                    Stack(
                                      children: [
                                        issuePhoto(c, i, height: 78, width: 70),
                                        Positioned(
                                          top: 3,
                                          left: 3,
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: categoryStyle(i.category)
                                                  .$1,
                                              border: Border.all(
                                                color: Colors.white,
                                                width: 1.5,
                                              ),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.all(3),
                                              child: CategoryIcon(
                                                i.category,
                                                color: Colors.white,
                                                size: 15,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          title(i.title),
                                          Row(
                                            children: [
                                              Icon(
                                                statusStyle(s.status).$2,
                                                size: 14,
                                                color: statusStyle(s.status).$1,
                                              ),
                                              const SizedBox(width: 4),
                                              Flexible(
                                                child: Text(
                                                  s.status,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          Text(i.displayBarrier),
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
      count: items.length,
    );
  }
}

Widget issuePhoto(
  BuildContext c,
  Issue issue, {
  required double height,
  required double width,
}) {
  final image = photo(
    issue.photo,
    path: issue.photoPath,
    height: height,
    width: width,
  );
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
        info('Barricade type', i.displayBarrier),
        if (i.length > 0) info('Length', i.damage?.label ?? '${i.length} m'),
        if (i.damage case final p?) ...[
          info('Damage start', coordinateLabel(p.start.point)),
          info('Damage end', coordinateLabel(p.end.point)),
        ],
        info(
          i.manual != null
              ? 'Manual location'
              : i.gps == null
              ? 'Sample location'
              : 'GPS coordinates',
          i.position,
        ),
        if (i.gps case final gps?) ...[
          if (i.manual != null) info('GPS coordinates', gps.coordinates),
          info('GPS accuracy', gps.accuracyLabel),
          info('GPS captured', gps.capturedAt),
        ],
      ]),
      Panel([
        title('Issue location'),
        SizedBox(
          height: 145,
          width: double.infinity,
          child: InteractiveMap([s], selected: s, only: i),
        ),
      ]),
      Panel([title('Suggested remedial measure'), Text(i.measure)]),
    ]),
    tab: 1,
  );
}
