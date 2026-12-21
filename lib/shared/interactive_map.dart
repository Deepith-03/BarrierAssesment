import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:url_launcher/url_launcher.dart';

import 'geo.dart';
import 'offline.dart';
import 'location.dart';

import 'dart:math' as math;

import 'ui.dart';

class InteractiveMap extends StatefulWidget {
  final List<Stretch> stretches;
  final Stretch? selected;
  final Issue? only;
  final GpsFix? fix;
  final bool live;
  final LatLng? pin;
  final Widget? overlay;
  final DamagePortion? preview;
  final LatLng? start;
  final bool selectingDamage;
  final ValueChanged<LatLng>? onPick;
  final bool details;
  final double toolbarTop;
  final Widget? legend;
  const InteractiveMap(
    this.stretches, {
    super.key,
    this.selected,
    this.only,
    this.fix,
    this.live = false,
    this.pin,
    this.overlay,
    this.preview,
    this.start,
    this.selectingDamage = false,
    this.onPick,
    this.details = false,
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
    final animated =
        layers &&
        widget.onPick == null &&
        (issues.any((i) => i.point != null) ||
            (widget.only == null &&
                widget.stretches.any((s) => s.geometry.isNotEmpty)));
    if (visible &&
        animated &&
        (state == null || state == AppLifecycleState.resumed)) {
      if (!pulse.isAnimating) pulse.repeat();
    } else {
      pulse.stop();
    }
  }

  Offset? anchor;
  Widget? popup;

  final controller = MapController();
  Size size = Size.zero;
  bool expanded = false, layers = true;
  GpsFix? captured;
  bool locating = false;
  GpsFix? get liveFix => widget.live
      ? ProviderScope.containerOf(
          context,
          listen: false,
        ).read(assessmentLocation).fix
      : null;
  GpsFix? get fix => liveFix ?? widget.fix ?? captured;
  DateTime? lastTileError;
  late final tiles = TileLayer(
    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    userAgentPackageName: 'com.example.barrier_assessment',
    maxNativeZoom: 19,
    keepBuffer: 2,
    panBuffer: 0,
    evictErrorTileStrategy: EvictErrorTileStrategy.notVisible,
    errorTileCallback: (_, e, s) {
      if (!mounted || !visible) return;
      final now = DateTime.now();
      if (lastTileError != null &&
          now.difference(lastTileError!).inMinutes < 2) {
        return;
      }
      lastTileError = now;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text(
            'Some map tiles are unavailable. Local routes and GPS still work.',
          ),
        ),
      );
    },
  );
  Iterable<Issue> get issues => widget.only != null
      ? [widget.only!]
      : widget.selected?.issues ?? const [];
  List<LatLng> get focus {
    if (widget.only?.point case final p?) return [p];
    final selected = widget.selected;
    final points =
        (selected != null && selected.geometry.isNotEmpty
                ? [selected]
                : widget.stretches)
            .expand(routes)
            .expand((l) => l)
            .toList();
    if (points.isEmpty) points.addAll(issues.map((i) => i.point).nonNulls);
    return points;
  }

  late final initialFit = fit();
  CameraFit? fit() {
    final pts = focus;
    if (pts.isEmpty) return null;
    return CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(pts),
      maxZoom: 17,
      padding: EdgeInsets.fromLTRB(32, widget.toolbarTop + 18, 42, 32),
    );
  }

  void reset() {
    controller.rotate(0);
    final bounds = fit();
    if (bounds != null) {
      controller.fitCamera(bounds);
    } else if (fix != null) {
      controller.move(fix!.point, 17);
    } else {
      controller.move(const LatLng(0, 0), 2);
    }
  }

  @override
  void didUpdateWidget(InteractiveMap old) {
    super.didUpdateWidget(old);
    sync(WidgetsBinding.instance.lifecycleState);
    if (widget.fix != null) captured = null;
    if (old.selected != widget.selected ||
        old.only != widget.only ||
        !listEquals(old.stretches, widget.stretches) ||
        (old.fix == null && widget.fix != null && focus.isEmpty)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) reset();
      });
    }
  }

  Future<void> locate() async {
    if (locating) return;
    try {
      locating = true;
      final current =
          liveFix ??
          widget.fix ??
          await ProviderScope.containerOf(
            context,
            listen: false,
          ).read(deviceLocation).capture();
      if (!mounted) return;
      if (widget.fix == null) setState(() => captured = current);
      controller.move(current.point, 17);
      if (widget.fix == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${current.coordinates} · ±${current.accuracyLabel}'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(locationError(e))));
      }
    } finally {
      locating = false;
    }
  }

  late final AnimationController zoomAnimation =
      AnimationController(vsync: this)..addListener(() {
        controller.move(
          controller.camera.center,
          zoomStart +
              zoomChange * Curves.easeInOut.transform(zoomAnimation.value),
        );
      });
  double zoomStart = 0;
  int zoomChange = 0;
  void zoom(int change) {
    zoomStart = controller.camera.zoom;
    zoomChange = change;
    zoomAnimation.duration = motion(context, 250);
    zoomAnimation.forward(from: 0);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pulse.dispose();
    zoomAnimation.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (c, b) {
      final portions = [
        ?widget.preview,
        if (widget.onPick == null)
          for (final issue in issues) ?issue.damage,
      ];
      size = b.biggest;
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
              zoomAnimation.stop();
              dismiss();
            },
            child: FlutterMap(
              mapController: controller,
              options: MapOptions(
                initialCameraFit: initialFit,
                initialCenter: fix?.point ?? const LatLng(0, 0),
                initialZoom: fix == null ? 2 : 17,
                minZoom: 1,
                maxZoom: 20,
                onTap: (_, p) => widget.onPick?.call(p),
              ),
              children: [
                if (mapTilesEnabled)
                  Consumer(
                    builder: (context, ref, _) {
                      final store = ref.read(repository).store,
                          selected = widget.selected;
                      if (store == null || selected == null) return tiles;
                      return ValueListenableBuilder(
                        valueListenable: store.packageRevision,
                        builder: (_, _, _) {
                          final path = store.package(selected.code);
                          return path == null
                              ? tiles
                              : LocalTiles(path, key: ValueKey(path));
                        },
                      );
                    },
                  ),
                if (layers || widget.selectingDamage)
                  PolylineLayer(
                    polylines: [
                      for (final s in widget.stretches)
                        for (final line in routes(s))
                          Polyline(
                            points: line,
                            strokeWidth: s == widget.selected ? 4 : 3,
                            borderStrokeWidth: 1.5,
                            borderColor: Colors.white,
                            color: s == widget.selected
                                ? blue
                                : statusStyle(s.status).$1,
                          ),
                    ],
                  ),
                if ((layers || widget.selectingDamage) && portions.isNotEmpty)
                  PolylineLayer(
                    simplificationTolerance: 0,
                    polylines: [
                      for (final p in portions)
                        Polyline(
                          points: p.points,
                          color: Colors.red,
                          strokeWidth: 6,
                        ),
                    ],
                  ),
                Consumer(
                  builder: (c, ref, _) {
                    final gps = widget.live
                        ? (ref.watch(assessmentLocation).fix ??
                              widget.fix ??
                              captured)
                        : fix;
                    if (gps == null) return const SizedBox.shrink();
                    return Stack(
                      children: [
                        CircleLayer(
                          circles: [
                            CircleMarker(
                              point: gps.point,
                              radius: gps.accuracy,
                              useRadiusInMeter: true,
                              color: blue.withValues(alpha: .14),
                              borderColor: blue,
                              borderStrokeWidth: 1,
                            ),
                          ],
                        ),
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: gps.point,
                              child: const Center(
                                child: CircleAvatar(
                                  radius: 10,
                                  backgroundColor: Colors.white,
                                  child: CircleAvatar(
                                    radius: 7,
                                    backgroundColor: blue,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
                MarkerLayer(
                  rotate: true,
                  markers: [
                    if (layers && widget.onPick == null && widget.only == null)
                      for (final s in widget.stretches)
                        if (s.geometry.isNotEmpty) statusMarker(s),
                    if (layers && widget.onPick == null)
                      for (final issue in issues)
                        if (issue.point case final point?)
                          Marker(
                            point: point,
                            alignment: Alignment.topCenter,
                            width: 44,
                            height: 44,
                            child: IssuePin(
                              issue,
                              widget.selected!,
                              details: widget.details,
                            ),
                          ),
                    if (layers || widget.selectingDamage) ...[
                      if (widget.start case final point?) endpoint(point, true),
                      for (final p in portions) ...[
                        endpoint(p.start.point, true),
                        endpoint(p.end.point, false),
                      ],
                    ],
                    if (widget.pin case final pin?)
                      Marker(
                        point: pin,
                        alignment: Alignment.topCenter,
                        width: 40,
                        height: 40,
                        child: const Icon(
                          Icons.location_pin,
                          size: 40,
                          color: Colors.red,
                        ),
                      ),
                  ],
                ),
                ?widget.overlay,
              ],
            ),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Material(
              color: Colors.white,
              child: InkWell(
                onTap: () => launchUrl(
                  Uri.parse('https://www.openstreetmap.org/copyright'),
                ),
                child: const Padding(
                  padding: EdgeInsets.all(3),
                  child: Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 10, color: navy),
                  ),
                ),
              ),
            ),
          ),
          if (!widget.details &&
              widget.stretches.every((s) => s.geometry.isEmpty) &&
              widget.onPick == null)
            Positioned(
              left: 6,
              bottom: 21,
              child: const IgnorePointer(
                child: ColoredBox(
                  color: Colors.white,
                  child: Text(
                    'No route geometry',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              ),
            ),
          if (widget.legend != null)
            Positioned(
              top: top,
              left: 6,
              bottom: 38,
              child: Align(alignment: Alignment.topLeft, child: widget.legend),
            ),
          Positioned(
            top: top,
            right: 4,
            bottom: 19,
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
                                  if (!widget.selectingDamage)
                                    control(
                                      'Toggle layers',
                                      Icons.layers_outlined,
                                      () => setState(() {
                                        layers = !layers;
                                        sync(
                                          WidgetsBinding
                                              .instance
                                              .lifecycleState,
                                        );
                                      }),
                                    ),
                                  control(
                                    'Recenter',
                                    Icons.center_focus_strong,
                                    reset,
                                  ),
                                  control(
                                    "My location",
                                    Icons.my_location,
                                    locate,
                                  ),
                                  control('Zoom in', Icons.add, () => zoom(1)),
                                  control(
                                    'Zoom out',
                                    Icons.remove,
                                    () => zoom(-1),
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
  Marker endpoint(LatLng point, bool start) => Marker(
    point: point,
    alignment: start ? Alignment.bottomLeft : Alignment.bottomRight,
    width: 24,
    height: 24,
    child: IgnorePointer(
      child: CircleAvatar(
        backgroundColor: start ? Colors.green.shade800 : Colors.red.shade800,
        child: Text(
          start ? 'S' : 'E',
          semanticsLabel: start ? 'Damage start' : 'Damage end',
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
      ),
    ),
  );
  Marker statusMarker(Stretch s) {
    final style = statusStyle(s.status);
    return Marker(
      point: _midpoints[s] ??= midpoint(routes(s)),
      width: 44,
      height: 44,
      child: Builder(
        builder: (marker) => Semantics(
          label: '${s.name}, ${s.status}',
          button: true,
          child: GestureDetector(
            key: ValueKey('marker-${s.code}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => select(
              marker,
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  title(s.name),
                  Text(s.status),
                  Text('${s.code} · ${s.km}'),
                  Text('${issueCount(s.issues.length)} · ${s.progress}%'),
                ],
              ),
            ),
            child: SizedBox.square(
              dimension: 44,
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _StatusPulse(style.$1, pulse, s.status),
                  child: Center(
                    child: CircleAvatar(
                      radius: 10,
                      backgroundColor: Colors.white,
                      child: Icon(style.$2, size: 17, color: style.$1),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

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

final _midpoints = Expando<LatLng>();
bool mapTilesEnabled = true;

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
