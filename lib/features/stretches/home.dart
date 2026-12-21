import '../../shared/ui.dart';
import '../../shared/offline.dart';

class Home extends ConsumerStatefulWidget {
  const Home({super.key});
  @override
  ConsumerState<Home> createState() => _Home();
}

class _Home extends ConsumerState<Home> {
  final sheet = DraggableScrollableController();
  @override
  void dispose() {
    sheet.dispose();
    super.dispose();
  }

  String query = '', filter = 'All';
  int selected = 0;

  @override
  Widget build(BuildContext c) {
    final repo = ref.watch(repository), all = repo.assignedStretches;
    if (all.isEmpty) {
      return const Screen(
        'Assigned Stretches',
        Center(child: Text('No assigned stretches')),
        tab: 0,
      );
    }
    final s = all[selected.clamp(0, all.length - 1)];
    final items = all
        .where(
          (x) =>
              (filter == 'All' || filter == x.status) &&
              ('${x.name} ${x.code}'.toLowerCase().contains(
                query.toLowerCase(),
              )),
        )
        .toList();
    final shown = items.contains(s) ? s : items.firstOrNull;
    return Scaffold(
      bottomNavigationBar: const Tabs(0),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (c, box) => Stack(
            children: [
              ListenableBuilder(
                listenable: sheet,
                builder: (c, map) => Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height:
                      box.maxHeight *
                      (1 - (sheet.isAttached ? sheet.size : .48)),
                  child: map!,
                ),
                child: InteractiveMap(
                  items,
                  selected: shown,
                  details: true,
                  toolbarTop: 68,
                  legend: mapLegend([
                    ...categories.take(3),
                    if (shown?.issues.any((i) => i.category == 'Other') == true)
                      'Other',
                  ]),
                ),
              ),
              ListenableBuilder(
                listenable: sheet,
                builder: (c, child) => Positioned(
                  bottom:
                      box.maxHeight * (sheet.isAttached ? sheet.size : .48) +
                      21,
                  left: 8,
                  right: 58,
                  child: IgnorePointer(
                    child: Align(alignment: Alignment.bottomLeft, child: child),
                  ),
                ),
                child: Material(
                  color: Colors.white.withValues(alpha: .92),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    child: Text(
                      shown == null
                          ? 'No routes to display'
                          : shown.geometry.isEmpty
                          ? '${shown.name} · No route geometry'
                          : shown.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 16,
                right: 16,
                child: TextField(
                  onChanged: (v) => setState(() => query = v),
                  decoration: InputDecoration(
                    hintText: 'Search stretches',
                    suffixIcon: shown == null || repo.store == null
                        ? null
                        : IconButton(
                            tooltip: 'Offline map',
                            icon: const Icon(
                              Icons.download_for_offline_outlined,
                            ),
                            onPressed: () => Navigator.push(
                              c,
                              MaterialPageRoute(
                                builder: (_) =>
                                    PackagePanel(repo.store!, shown),
                              ),
                            ),
                          ),
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(32),
                    ),
                  ),
                ),
              ),
              DraggableScrollableSheet(
                controller: sheet,
                snap: true,
                snapSizes: const [.48],
                minChildSize: .32,
                initialChildSize: .48,
                maxChildSize: (1 - 174 / box.maxHeight).clamp(.48, .85),
                builder: (c, controller) => Material(
                  color: ground,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListView.builder(
                    controller: controller,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    itemCount: 2,
                    itemBuilder: (c, i) {
                      if (i == 0) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Center(
                              child: Container(
                                width: 40,
                                height: 4,
                                color: line,
                              ),
                            ),
                            const SizedBox(height: 12),
                            countedTitle('Assigned Stretches', items.length),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: chips(
                                [
                                  'All',
                                  'Not started',
                                  'In progress',
                                  'Submitted',
                                ],
                                filter,
                                (v) => setState(() => filter = v),
                              ),
                            ),
                          ],
                        );
                      }
                      return filteredResults(
                        c,
                        (filter, query),
                        Column(
                          children: [
                            if (items.isEmpty)
                              const Text('No matching stretches'),
                            ...List.generate(items.length, (index) {
                              final x = items[index];
                              void open() {
                                setState(() => selected = all.indexOf(x));
                                repo.update(x, () {
                                  if (x.progress == 0) x.progress = 10;
                                });
                                c.push(
                                  '/home/stretch/${x.code}/${x.submitted.isEmpty ? 'active' : 'submitted'}',
                                );
                              }

                              final cardAction = TextButton.icon(
                                style: TextButton.styleFrom(
                                  backgroundColor: x.progress == 0
                                      ? blue
                                      : const Color(0xffe1eeff),
                                  foregroundColor: x.progress == 0
                                      ? Colors.white
                                      : blue,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                ),
                                icon: Icon(
                                  x.submitted.isEmpty
                                      ? Icons.play_arrow
                                      : Icons.visibility_outlined,
                                  size: 16,
                                ),
                                onPressed: open,
                                label: Text(
                                  x.submitted.isNotEmpty
                                      ? 'View'
                                      : x.progress == 0
                                      ? 'Start'
                                      : 'Resume',
                                ),
                              );
                              return listEntrance(
                                c,
                                index,
                                Panel([
                                  InkWell(
                                    onTap: () => setState(
                                      () => selected = all.indexOf(x),
                                    ),
                                    child: Row(
                                      children: [
                                        SizedBox.square(
                                          dimension: 48,
                                          child: Stack(
                                            alignment: Alignment.center,
                                            children: [
                                              SizedBox.expand(
                                                child:
                                                    TweenAnimationBuilder<
                                                      double
                                                    >(
                                                      duration: motion(c),
                                                      tween: Tween(
                                                        begin: 0,
                                                        end: x.progress / 100,
                                                      ),
                                                      builder: (_, v, _) =>
                                                          CircularProgressIndicator(
                                                            value: v,
                                                            strokeWidth: 5,
                                                            strokeCap:
                                                                StrokeCap.round,
                                                            backgroundColor:
                                                                line,
                                                          ),
                                                    ),
                                              ),
                                              Text(
                                                '${x.progress}%',
                                                style: mono.copyWith(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 14),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  const Icon(
                                                    Icons.forest,
                                                    size: 16,
                                                    color: blue,
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Expanded(
                                                    child: Text(
                                                      x.name,
                                                      style: heading.copyWith(
                                                        fontSize: 15,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              Text(x.code, style: mono),
                                              metrics(x),
                                              if (box.maxWidth < 380)
                                                Align(
                                                  alignment:
                                                      Alignment.centerRight,
                                                  child: cardAction,
                                                ),
                                            ],
                                          ),
                                        ),
                                        if (box.maxWidth >= 380) cardAction,
                                      ],
                                    ),
                                  ),
                                ]),
                              );
                            }),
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
      ),
    );
  }
}
