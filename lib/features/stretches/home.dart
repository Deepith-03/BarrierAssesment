import '../../shared/ui.dart';

class Home extends ConsumerStatefulWidget {
  const Home({super.key});
  @override
  ConsumerState<Home> createState() => _Home();
}

class _Home extends ConsumerState<Home> {
  String query = '', filter = 'All';
  int selected = 0;
  double zoom = 1;
  bool markers = true;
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
    return Scaffold(
      bottomNavigationBar: const Tabs(0),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (c, box) => Stack(
            children: [
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: box.maxHeight * .69,
                child: ClipRect(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Transform.scale(
                        scale: zoom,
                        child: routePreview(markers ? s.issues : const []),
                      ),
                      if (markers)
                        Align(
                          alignment: const Alignment(-.25, -.04),
                          child: Chip(
                            avatar: const Icon(
                              Icons.hiking,
                              color: Colors.white,
                            ),
                            backgroundColor: blue,
                            label: Text(
                              s.name,
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        ),
                      Positioned(
                        top: 72,
                        left: 16,
                        child: const CircleAvatar(
                          backgroundColor: Colors.white,
                          child: Icon(Icons.explore, color: blue),
                        ),
                      ),
                      Positioned(
                        right: 10,
                        top: 68,
                        child: Material(
                          borderRadius: BorderRadius.circular(22),
                          color: Colors.white,
                          child: Column(
                            children: [
                              for (final item in [
                                (
                                  Icons.layers_outlined,
                                  'Toggle route and issue labels',
                                  () => setState(() => markers = !markers),
                                ),
                                (
                                  Icons.my_location,
                                  'Recenter preview',
                                  () => setState(() => zoom = 1),
                                ),
                                (
                                  Icons.add,
                                  'Zoom in',
                                  () => setState(
                                    () => zoom = (zoom + .25).clamp(1, 2),
                                  ),
                                ),
                                (
                                  Icons.remove,
                                  'Zoom out',
                                  () => setState(
                                    () => zoom = (zoom - .25).clamp(1, 2),
                                  ),
                                ),
                              ])
                                IconButton(
                                  tooltip: item.$2,
                                  onPressed: item.$3,
                                  icon: Icon(item.$1, size: 20),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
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
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(32),
                    ),
                  ),
                ),
              ),
              DraggableScrollableSheet(
                minChildSize: .32,
                initialChildSize: .48,
                maxChildSize: .85,
                builder: (c, controller) => Material(
                  color: ground,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ListView.builder(
                    controller: controller,
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    itemCount: items.length + 1,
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
                            title('Assigned Stretches   ${items.length}'),
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                spacing: 6,
                                children: [
                                  for (final f in [
                                    'All',
                                    'Not started',
                                    'In progress',
                                    'Submitted',
                                  ])
                                    ChoiceChip(
                                      label: Text(f),
                                      selected: filter == f,
                                      onSelected: (_) =>
                                          setState(() => filter = f),
                                    ),
                                ],
                              ),
                            ),
                            if (items.isEmpty)
                              const Text('No matching stretches'),
                          ],
                        );
                      }
                      final x = items[i - 1];
                      void open() {
                        setState(() => selected = all.indexOf(x));
                        repo.update(x, () {
                          if (x.progress == 0) x.progress = 10;
                        });
                        c.push(
                          '/home/stretch/${x.code}/${x.submitted.isEmpty ? 'active' : 'submitted'}',
                        );
                      }

                      return listEntrance(
                        c,
                        i - 1,
                        Panel([
                          InkWell(
                            onTap: () =>
                                setState(() => selected = all.indexOf(x)),
                            child: Row(
                              children: [
                                SizedBox.square(
                                  dimension: 48,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      SizedBox.expand(
                                        child: TweenAnimationBuilder<double>(
                                          duration: motion(c),
                                          tween: Tween(
                                            begin: 0,
                                            end: x.progress / 100,
                                          ),
                                          builder: (_, v, _) =>
                                              CircularProgressIndicator(
                                                value: v,
                                                backgroundColor: line,
                                              ),
                                        ),
                                      ),
                                      Text('${x.progress}%', style: mono),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        x.name,
                                        style: heading.copyWith(fontSize: 15),
                                      ),
                                      Text(x.code, style: mono),
                                      Text(
                                        '${x.km}   •   ${x.issues.length} issues',
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: open,
                                  child: Text(
                                    x.submitted.isNotEmpty
                                        ? 'View'
                                        : x.progress == 0
                                        ? 'Start'
                                        : 'Resume',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ]),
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
