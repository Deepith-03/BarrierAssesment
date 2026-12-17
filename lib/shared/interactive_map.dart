import 'dart:math' as math;

import 'ui.dart';

class InteractiveMap extends StatefulWidget {
  final Widget Function(bool layers) scene;
  final double toolbarTop;
  final Widget? legend;
  const InteractiveMap(
    this.scene, {
    super.key,
    this.toolbarTop = 4,
    this.legend,
  });
  @override
  State<InteractiveMap> createState() => _InteractiveMapState();
}

class _InteractiveMapState extends State<InteractiveMap>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final pulse = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  bool visible = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    visible =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true) &&
        !MediaQuery.disableAnimationsOf(context);
    sync(WidgetsBinding.instance.lifecycleState);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => sync(state);
  void sync(AppLifecycleState? state) {
    if (visible && (state == null || state == AppLifecycleState.resumed)) {
      if (!pulse.isAnimating) pulse.repeat();
    } else {
      pulse.stop();
    }
  }

  Offset? anchor;
  Widget? popup;

  final transform = TransformationController();
  late final clock = AnimationController(vsync: this)..addListener(tick);
  Matrix4 start = Matrix4.identity(), end = Matrix4.identity();
  Size size = Size.zero;
  bool expanded = false, layers = true;
  Matrix4 centered(double scale) => matrix(
    scale,
    size.width * (1 - 1.18 * scale) / 2,
    size.height * (1 - 1.18 * scale) / 2,
  );
  Matrix4 matrix(double scale, double x, double y) => Matrix4.identity()
    ..setEntry(0, 0, scale)
    ..setEntry(1, 1, scale)
    ..setEntry(2, 2, scale)
    ..setTranslationRaw(x, y, 0);
  void tick() {
    transform.value = Matrix4Tween(
      begin: start,
      end: end,
    ).lerp(Curves.easeInOutCubic.transform(clock.value));
  }

  void move(double? factor) {
    start = transform.value.clone();
    final old = start.getMaxScaleOnAxis();
    final scale = (old * (factor ?? 1)).clamp(1.0, 4.0);
    final center = size.center(Offset.zero);
    final point = transform.toScene(center);
    end = factor == null
        ? centered(1.25)
        : matrix(
            scale,
            (center.dx - point.dx * scale).clamp(
              size.width * (1 - 1.18 * scale),
              0.0,
            ),
            (center.dy - point.dy * scale).clamp(
              size.height * (1 - 1.18 * scale),
              0.0,
            ),
          );
    clock.stop();
    clock.duration = motion(context, 300);
    if (clock.duration == Duration.zero) {
      transform.value = end;
    } else {
      clock.forward(from: 0);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pulse.dispose();
    clock.dispose();
    transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (c, b) {
      if (size != b.biggest) {
        clock.stop();
        final previous = size;
        final focus = transform.toScene(previous.center(Offset.zero));
        final scale = transform.value.getMaxScaleOnAxis();
        size = b.biggest;
        anchor = null;
        transform.value = previous.isEmpty
            ? centered(1.25)
            : matrix(
                scale,
                (size.width * (.5 - focus.dx / previous.width * scale)).clamp(
                  size.width * (1 - 1.18 * scale),
                  0.0,
                ),
                (size.height * (.5 - focus.dy / previous.height * scale)).clamp(
                  size.height * (1 - 1.18 * scale),
                  0.0,
                ),
              );
      }
      final top = widget.toolbarTop;
      final popupWidth = math.min(202.0, size.width - 12);
      final left = ((anchor?.dx ?? 0) - popupWidth / 2).clamp(
        6.0,
        size.width - popupWidth - 6,
      );
      final above = (anchor?.dy ?? 0) > (size.height + top) * .5;
      return Stack(
        fit: StackFit.expand,
        children: [
          Listener(
            onPointerDown: (_) {
              clock.stop();
              dismiss();
            },
            child: InteractiveViewer(
              constrained: false,
              alignment: Alignment.topLeft,
              transformationController: transform,
              maxScale: 4,
              child: SizedBox(
                width: size.width * 1.18,
                height: size.height * 1.18,
                child: RepaintBoundary(child: widget.scene(layers)),
              ),
            ),
          ),
          if (widget.legend != null)
            Positioned(
              top: top,
              left: 6,
              bottom: 4,
              child: Align(alignment: Alignment.topLeft, child: widget.legend),
            ),
          Positioned(
            top: top,
            right: 4,
            bottom: 2,
            child: Align(
              alignment: Alignment.topRight,
              child: SingleChildScrollView(
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      control(
                        'Map controls',
                        Icons.tune,
                        () => setState(() {
                          anchor = null;
                          expanded = !expanded;
                        }),
                      ),
                      AnimatedSize(
                        duration: motion(c, 280),
                        alignment: Alignment.topCenter,
                        child: expanded
                            ? Column(
                                children: [
                                  control(
                                    'Toggle layers',
                                    Icons.layers_outlined,
                                    () => setState(() => layers = !layers),
                                  ),
                                  control(
                                    'Recenter',
                                    Icons.my_location,
                                    () => move(null),
                                  ),
                                  control(
                                    'Zoom in',
                                    Icons.add,
                                    () => move(1.35),
                                  ),
                                  control(
                                    'Zoom out',
                                    Icons.remove,
                                    () => move(1 / 1.35),
                                  ),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (anchor != null)
            Positioned(
              left: left,
              width: popupWidth,
              top: above ? null : anchor!.dy,
              bottom: above ? size.height - anchor!.dy : null,
              child: TweenAnimationBuilder<double>(
                key: ValueKey(anchor),
                duration: motion(c, 220),
                tween: Tween(begin: 0, end: 1),
                builder: (_, v, child) => Opacity(
                  opacity: v,
                  child: Transform.scale(scale: .94 + .06 * v, child: child),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!above) pointer(anchor!.dx - left, false),
                    Material(
                      elevation: 3,
                      borderRadius: BorderRadius.circular(12),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: math.max(
                            32,
                            (above
                                    ? anchor!.dy - top
                                    : size.height - anchor!.dy) -
                                12,
                          ),
                        ),
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(8),
                          child: popup,
                        ),
                      ),
                    ),
                    if (above) pointer(anchor!.dx - left, true),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
  Widget pointer(double x, bool down) => SizedBox(
    height: 7,
    child: Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(
          left: x - 6,
          top: down ? -6 : 1,
          child: Transform.rotate(
            angle: math.pi / 4,
            child: const SizedBox.square(
              dimension: 12,
              child: ColoredBox(color: Colors.white),
            ),
          ),
        ),
      ],
    ),
  );
  Widget control(String label, IconData icon, VoidCallback tap) =>
      SizedBox.square(
        dimension: 48,
        child: IconButton(
          tooltip: label,
          icon: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: const [
                BoxShadow(color: Color(0x22000000), blurRadius: 4),
              ],
            ),
            child: Padding(
              padding: EdgeInsets.all(widget.toolbarTop < 10 ? 6 : 8),
              child: Icon(icon, size: widget.toolbarTop < 10 ? 16 : 18),
            ),
          ),
          onPressed: tap,
        ),
      );
  void dismiss() {
    if (anchor != null) setState(() => anchor = null);
  }

  void select(BuildContext marker, Widget content) {
    final box = marker.findRenderObject() as RenderBox;
    final map = context.findRenderObject() as RenderBox;
    final point = map.globalToLocal(
      box.localToGlobal(box.size.center(Offset.zero)),
    );
    setState(() {
      expanded = false;
      anchor = Offset(
        point.dx.clamp(0, size.width),
        point.dy.clamp(0, size.height),
      );
      popup = content;
    });
  }
}

class IssuePin extends StatelessWidget {
  final Issue issue;
  final Stretch stretch;
  final bool details;
  const IssuePin(this.issue, this.stretch, {super.key, this.details = false});
  @override
  Widget build(BuildContext c) {
    final map = c.findAncestorStateOfType<_InteractiveMapState>()!;
    final color = categoryStyle(issue.category).$1;
    return Semantics(
      button: true,
      label: issue.title,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => map.select(
          c,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  CategoryIcon(issue.category),
                  const SizedBox(width: 5),
                  Expanded(child: Text(issue.title, style: heading)),
                ],
              ),
              Text(issue.displayBarrier),
              if (details)
                TextButton(
                  onPressed: () => c.push(
                    '/home/stretch/${stretch.code}/issue/${stretch.issues.indexOf(issue)}',
                  ),
                  child: const Text('View details'),
                ),
            ],
          ),
        ),
        child: SizedBox(
          width: 44,
          height: 44,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _Halo(color, map.pulse),
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  const Icon(Icons.location_on, size: 40, color: Colors.white),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Icon(Icons.location_on, size: 35, color: color),
                  ),
                  Positioned(
                    bottom: 17,
                    child: CategoryIcon(
                      issue.category,
                      color: Colors.white,
                      size: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Halo extends CustomPainter {
  final Color color;
  final Animation<double> pulse;
  _Halo(this.color, this.pulse) : super(repaint: pulse);
  @override
  void paint(Canvas c, Size s) {
    final t = pulse.value;
    c.drawCircle(
      s.center(Offset.zero),
      12 + 7 * t,
      Paint()..color = color.withValues(alpha: .18 * (1 - t)),
    );
  }

  @override
  bool shouldRepaint(_Halo old) => color != old.color || pulse != old.pulse;
}

(Color, IconData) statusStyle(String status) => switch (status) {
  'Submitted' => (const Color(0xff16804c), Icons.check),
  'In progress' => (const Color(0xffae6800), Icons.schedule),
  _ => (Colors.blueGrey, Icons.radio_button_unchecked),
};
Widget mapLegend(List<String> values, {bool statuses = false}) => Material(
  elevation: 2,
  color: Colors.white.withValues(alpha: .94),
  borderRadius: BorderRadius.circular(10),
  child: SingleChildScrollView(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          statuses ? 'Stretch status' : 'Issue Types',
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
        ),
        for (final v in values)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              statuses
                  ? Icon(statusStyle(v).$2, color: statusStyle(v).$1, size: 14)
                  : CategoryIcon(v, size: 14),
              const SizedBox(width: 4),
              Text(v, style: const TextStyle(fontSize: 11)),
            ],
          ),
      ],
    ),
  ),
);

List<List<Offset>> stretchPaths(Stretch s, List<Stretch> stretches) {
  final imported = stretches
      .expand((s) => s.geometry)
      .expand((line) => line)
      .toList();
  final xs = imported.map((p) => p.$1), ys = imported.map((p) => p.$2);
  final originX = xs.isEmpty
      ? 0.0
      : (xs.reduce(math.min) + xs.reduce(math.max)) / 2;
  final originY = ys.isEmpty
      ? 0.0
      : (ys.reduce(math.min) + ys.reduce(math.max)) / 2;
  final span = imported.isEmpty
      ? 1.0
      : math.max(
          1e-10,
          math.max(
            xs.reduce(math.max) - xs.reduce(math.min),
            ys.reduce(math.max) - ys.reduce(math.min),
          ),
        );

  if (s.geometry.isNotEmpty) {
    return [
      for (final line in s.geometry)
        [
          for (final p in line)
            Offset(
              .5 + (p.$1 - originX) / span * .66,
              .5 - (p.$2 - originY) / span * .66,
            ),
        ],
    ];
  }
  return [
    switch (s.code) {
      'NTR-S-0020' => const [
        Offset(.16, .70),
        Offset(.39, .57),
        Offset(.49, .46),
      ],
      'NTR-S-009' => const [
        Offset(.53, .62),
        Offset(.67, .48),
        Offset(.81, .42),
      ],
      'NTR-S-0014' => const [
        Offset(.27, .43),
        Offset(.45, .36),
        Offset(.57, .23),
      ],
      _ => const <Offset>[],
    },
  ];
}

class StretchMarkers extends StatelessWidget {
  final List<Stretch> stretches, visibleStretches;
  const StretchMarkers(this.stretches, this.visibleStretches, {super.key});
  @override
  Widget build(BuildContext c) => LayoutBuilder(
    builder: (c, b) {
      return Stack(
        children: [
          for (final s in visibleStretches)
            Builder(
              builder: (ctx) {
                final lines = stretchPaths(s, stretches),
                    style = statusStyle(s.status);
                if (lines.first.isEmpty) return const SizedBox.shrink();
                final line = lines.reduce(
                  (a, b) => a.length >= b.length ? a : b,
                );
                final point = line.length == 2
                    ? Offset.lerp(line.first, line.last, .5)!
                    : line[line.length ~/ 2];
                final pulse = c
                    .findAncestorStateOfType<_InteractiveMapState>()!
                    .pulse;
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    IgnorePointer(
                      child: CustomPaint(painter: _Routes(lines, style.$1)),
                    ),
                    Positioned(
                      left: point.dx * b.maxWidth - 22,
                      top: point.dy * b.maxHeight - 22,
                      child: Builder(
                        builder: (marker) => Semantics(
                          label: '${s.name}, ${s.status}',
                          button: true,
                          child: GestureDetector(
                            key: ValueKey('marker-${s.code}'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => c
                                .findAncestorStateOfType<
                                  _InteractiveMapState
                                >()!
                                .select(
                                  marker,
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      title(s.name),
                                      Text(s.status),
                                      Text('${s.code} · ${s.km}'),
                                      Text(
                                        '${issueCount(s.issues.length)} · ${s.progress}%',
                                      ),
                                    ],
                                  ),
                                ),
                            child: SizedBox.square(
                              dimension: 44,
                              child: RepaintBoundary(
                                child: CustomPaint(
                                  painter: _StatusPulse(
                                    style.$1,
                                    pulse,
                                    s.status,
                                  ),
                                  child: Center(
                                    child: CircleAvatar(
                                      radius: 10,
                                      backgroundColor: Colors.white,
                                      child: Icon(
                                        style.$2,
                                        size: 17,
                                        color: style.$1,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
        ],
      );
    },
  );
}

class ImportedRoutePreview extends StatelessWidget {
  final Stretch stretch;
  final bool layers, details;
  final Issue? only;
  const ImportedRoutePreview(
    this.stretch,
    this.layers,
    this.details,
    this.only, {
    super.key,
  });
  @override
  Widget build(BuildContext c) {
    final paths = stretchPaths(stretch, [stretch]);
    final line = paths.reduce((a, b) => a.length >= b.length ? a : b);
    Offset position(Issue issue) {
      // Place seeded sample issues along the illustration.
      final sample = coordinates.indexOf(issue.position);
      final t =
          ((sample < 0 ? stretch.issues.indexOf(issue) : sample) % 4 + 1) *
          (line.length - 1) /
          5;
      return Offset.lerp(line[t.floor()], line[t.ceil()], t - t.floor())!;
    }

    return LayoutBuilder(
      builder: (c, b) => Stack(
        fit: StackFit.expand,
        children: [
          terrain(overview: true),
          CustomPaint(painter: _Routes(paths, blue)),
          if (layers)
            for (final issue in only == null ? stretch.issues : [only!])
              if (issue.gps == null)
                Positioned(
                  left: b.maxWidth * position(issue).dx - 22,
                  top: b.maxHeight * position(issue).dy - 44,
                  child: IssuePin(issue, stretch, details: details),
                ),
        ],
      ),
    );
  }
}

class _Routes extends CustomPainter {
  final List<List<Offset>> lines;
  final Color color;
  _Routes(this.lines, this.color);
  @override
  void paint(Canvas c, Size size) {
    for (final line in lines) {
      final p = Path();
      for (final (i, v) in line.indexed) {
        if (i == 0) {
          p.moveTo(v.dx * size.width, v.dy * size.height);
        } else {
          p.lineTo(v.dx * size.width, v.dy * size.height);
        }
      }
      final brush = Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      c.drawPath(
        p,
        brush
          ..color = Colors.white
          ..strokeWidth = 6,
      );
      c.drawPath(
        p,
        brush
          ..color = color
          ..strokeWidth = 3,
      );
    }
  }

  @override
  bool shouldRepaint(_Routes old) => old.lines != lines || old.color != color;
}

class _StatusPulse extends _Halo {
  final String status;
  _StatusPulse(super.color, super.pulse, this.status);
  @override
  void paint(Canvas c, Size s) {
    if (status == 'In progress') {
      super.paint(c, s);
      return;
    }
    final wave = (1 - math.cos(pulse.value * math.pi * 2)) / 2;
    c.drawCircle(
      s.center(Offset.zero),
      11 + wave * (status == 'Submitted' ? 4 : 2),
      Paint()..color = color.withValues(alpha: .12 + .12 * wave),
    );
  }
}
