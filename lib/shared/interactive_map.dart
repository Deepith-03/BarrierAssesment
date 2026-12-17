import 'dart:math' as math;

import 'ui.dart';

class InteractiveMap extends StatefulWidget {
  final Widget Function(bool layers) scene;
  final double toolbarTop;
  const InteractiveMap(this.scene, {super.key, this.toolbarTop = 6});
  @override
  State<InteractiveMap> createState() => _InteractiveMapState();
}

class _InteractiveMapState extends State<InteractiveMap>
    with SingleTickerProviderStateMixin {
  final transform = TransformationController();
  late final clock = AnimationController(vsync: this)..addListener(tick);
  Matrix4 start = Matrix4.identity(), end = Matrix4.identity();
  Size size = Size.zero;
  bool expanded = false, layers = true;
  Matrix4 centered(double scale) => matrix(
    scale,
    size.width * (1 - scale) / 2,
    size.height * (1 - scale) / 2,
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
            (center.dx - point.dx * scale).clamp(size.width * (1 - scale), 0.0),
            (center.dy - point.dy * scale).clamp(
              size.height * (1 - scale),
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
    clock.dispose();
    transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (c, b) {
      if (size != b.biggest) {
        clock.stop();
        size = b.biggest;
        transform.value = centered(1.25);
      }
      final duration = motion(c, 300);
      return Stack(
        fit: StackFit.expand,
        children: [
          InteractiveViewer(
            transformationController: transform,
            maxScale: 4,
            onInteractionStart: (_) => clock.stop(),
            child: RepaintBoundary(child: widget.scene(layers)),
          ),
          Positioned(
            top: widget.toolbarTop,
            right: 8,
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TweenAnimationBuilder<double>(
                    duration: duration,
                    curve: Curves.easeInOutCubic,
                    tween: Tween(end: expanded ? 1 : 0),
                    builder: (_, v, child) => ClipRect(
                      child: Align(
                        widthFactor: v,
                        child: Opacity(opacity: v, child: child),
                      ),
                    ),
                    child: ExcludeSemantics(
                      excluding: !expanded,
                      child: IgnorePointer(
                        ignoring: !expanded,
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: 'Toggle layers',
                              icon: const Icon(Icons.layers_outlined),
                              onPressed: () => setState(() => layers = !layers),
                            ),
                            IconButton(
                              tooltip: 'Recenter',
                              icon: const Icon(Icons.my_location),
                              onPressed: () => move(null),
                            ),
                            IconButton(
                              tooltip: 'Zoom in',
                              icon: const Icon(Icons.add),
                              onPressed: () => move(1.35),
                            ),
                            IconButton(
                              tooltip: 'Zoom out',
                              icon: const Icon(Icons.remove),
                              onPressed: () => move(1 / 1.35),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Map controls',
                    onPressed: () => setState(() => expanded = !expanded),
                    icon: AnimatedRotation(
                      turns: expanded ? 0.25 : 0,
                      duration: duration,
                      child: const Icon(Icons.tune),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    },
  );
}

class StretchMarkers extends StatefulWidget {
  final List<Stretch> stretches;
  final List<Stretch> visibleStretches;
  const StretchMarkers(this.stretches, this.visibleStretches, {super.key});
  @override
  State<StretchMarkers> createState() => _StretchMarkersState();
}

class _StretchMarkersState extends State<StretchMarkers>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext c) => Stack(
    children: [
      for (final (i, s) in widget.stretches.indexed)
        if (widget.visibleStretches.contains(s))
          Align(
            alignment: Alignment(-.58 + (i * .37) % 1.16, .2 - (i * .22) % .72),
            child: Semantics(
              button: true,
              label: '${s.name}, ${s.status}',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => showModalBottomSheet<void>(
                  context: c,
                  builder: (c) => SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          title(s.name),
                          statusChip(s.status),
                          Text(
                            '${s.code} ? ${s.km} ? ${s.issues.length} issues',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                child: SizedBox.square(
                  dimension: 40,
                  child: RepaintBoundary(
                    child: CustomPaint(painter: _Marker(s.status, pulse)),
                  ),
                ),
              ),
            ),
          ),
    ],
  );
}

class _Marker extends CustomPainter {
  final String status;
  final Animation<double> pulse;
  _Marker(this.status, this.pulse) : super(repaint: pulse);
  @override
  void paint(Canvas canvas, Size size) {
    final active = status == 'In progress', done = status == 'Submitted';
    final color = active
        ? Colors.amber.shade800
        : done
        ? Colors.green.shade700
        : Colors.blueGrey.shade500;
    final t = (pulse.value * (active ? 3 : 1)) % 1;
    final wave = (1 - math.cos(2 * math.pi * t)) / 2;
    final center = size.center(Offset.zero);
    canvas.drawCircle(
      center,
      active ? 9 + 7 * t : 10 + 2 * wave,
      Paint()
        ..color = color.withValues(
          alpha: active ? 0.35 * (1 - t) : .16 + .1 * wave,
        ),
    );
    canvas.drawCircle(center, 8, Paint()..color = Colors.white);
    canvas.drawCircle(center, 6.5, Paint()..color = color);
    if (done) {
      final path = Path()
        ..moveTo(16.5, 20)
        ..lineTo(19, 22.5)
        ..lineTo(23.5, 17.5);
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
    }
  }

  @override
  bool shouldRepaint(_Marker old) => old.status != status || old.pulse != pulse;
}
