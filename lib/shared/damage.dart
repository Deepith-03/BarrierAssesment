import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter/scheduler.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import 'ui.dart';
import 'geo.dart';

class DamageButton extends StatelessWidget {
  final Stretch stretch;
  final DamagePortion? value;
  final GpsFix? gps;
  final ValueChanged<DamagePortion> save;
  const DamageButton(
    this.stretch,
    this.value,
    this.gps,
    this.save, {
    super.key,
  });
  @override
  Widget build(BuildContext context) {
    if (!routes(stretch).any((line) => line.any((p) => p != line.first))) {
      return const Text(
        'No usable route geometry. Record damage using GPS and a photo.',
      );
    }
    return OutlinedButton.icon(
      icon: const Icon(Icons.timeline),
      label: Text(
        value == null
            ? 'Select damaged portion'
            : 'Edit damaged portion (${value!.label})',
      ),
      onPressed: () async {
        final result = await Navigator.push<DamagePortion>(
          context,
          MaterialPageRoute(builder: (_) => DamagePicker(stretch, value, gps)),
        );
        if (context.mounted && result != null) save(result);
      },
    );
  }
}

class DamagePicker extends ConsumerStatefulWidget {
  final Stretch stretch;
  final DamagePortion? initial;
  final GpsFix? gps;
  const DamagePicker(this.stretch, this.initial, this.gps, {super.key});
  @override
  ConsumerState<DamagePicker> createState() => _DamagePickerState();
}

class _DamagePickerState extends ConsumerState<DamagePicker>
    with SingleTickerProviderStateMixin {
  late RoutePoint? start = widget.initial?.start, end = widget.initial?.end;

  final revision = ValueNotifier(0);
  late final Ticker ticker = createTicker(frame);
  bool? active;
  late MapController controller;
  late Offset origin, target;
  bool dirty = false;
  DamagePortion? cached;
  DamagePortion? get portion {
    final a = start, b = end;
    if (a == null || b == null) return null;
    if (cached?.start != a || cached?.end != b) {
      cached = traceDamage(routes(widget.stretch), a, b);
    }
    return cached;
  }

  void refresh(VoidCallback update) {
    setState(update);
    revision.value++;
  }

  @override
  void dispose() {
    ticker.dispose();
    revision.dispose();
    super.dispose();
  }

  void frame(Duration elapsed) {
    final camera = controller.camera;
    final size = camera.nonRotatedSize;
    double speed(double x, double extent) =>
        ((x - x.clamp(42.0, extent - 42.0)) * .15).clamp(-8.0, 8.0);
    if (size.width < 90 || size.height < 90) return;
    final shift = Offset(
      speed(target.dx, size.width),
      speed(target.dy, size.height),
    );
    if (shift != Offset.zero) {
      controller.move(
        camera.screenOffsetToLatLng(size.center(Offset.zero) + shift),
        camera.zoom,
      );
    } else if (!dirty) {
      return;
    }
    dirty = false;
    final point = controller.camera.screenOffsetToLatLng(target);
    final current = (active! ? start : end)!;
    final lines = routes(widget.stretch);
    final section = current.section;
    final line = lines[section];
    // Rank segment projections in a local tangent plane, then snap precisely on the winning arc.
    final scale = math.cos(point.latitude * rad);
    var best = double.infinity, index = 0;
    for (var i = 0; i < line.length - 1; i++) {
      final a = line[i], b = line[i + 1];
      final x = (a.longitude - point.longitude) * scale,
          y = a.latitude - point.latitude;
      final dx = (b.longitude - a.longitude) * scale,
          dy = b.latitude - a.latitude;
      final len = dx * dx + dy * dy;
      if (len == 0) continue;
      final t = (-(x * dx + y * dy) / len).clamp(0.0, 1.0);
      final d = (x + t * dx) * (x + t * dx) + (y + t * dy) * (y + t * dy);
      if (d < best - 1e-18 ||
          ((d - best).abs() < 1e-18 &&
              (i + t - current.index).abs() <
                  (index + .5 - current.index).abs())) {
        best = d;
        index = i;
      }
    }
    final h = snapCandidates(point, [
      [line[index], line[index + 1]],
    ]).first;
    final hit = (section: section, index: index + h.index, point: h.point);
    final a = active! ? hit : start!, b = active! ? end : hit;
    if (hit == current) return;
    if (b != null) {
      final next = traceDamage(lines, a, b);
      if (next == null) return;
      cached = next;
    }
    refresh(() {
      start = a;
      end = b;
    });
  }

  void stop() {
    if (active == null) return;
    if (dirty) frame(Duration.zero);
    ticker.stop();
    refresh(() {
      active = null;
    });
  }

  Marker handle(BuildContext c, RoutePoint p, bool first) => Marker(
    point: p.point,
    width: 44,
    height: 44,
    alignment: first ? Alignment.centerLeft : Alignment.centerRight,
    child: GestureDetector(
      key: ValueKey(first ? 'drag-start' : 'drag-end'),
      behavior: HitTestBehavior.opaque,
      onLongPressStart: (_) {
        if (active != null) return;
        controller = MapController.of(c);
        origin = target = controller.camera.latLngToScreenOffset(p.point);
        HapticFeedback.selectionClick();
        history.add((start, end));
        refresh(() {
          active = first;
          error = null;
        });
        ticker.start();
      },
      onLongPressMoveUpdate: (event) {
        if (active == first) {
          target = origin + event.offsetFromOrigin;
          dirty = true;
        }
      },
      onLongPressEnd: (_) => stop(),
      onLongPressCancel: stop,
      child: Center(
        child: AnimatedScale(
          scale: active == first ? 1.2 : 1,
          duration: const Duration(milliseconds: 100),
          child: CircleAvatar(
            radius: 17,
            backgroundColor: first
                ? Colors.green.shade800
                : Colors.red.shade800,
            child: Text(
              first ? 'S' : 'E',
              semanticsLabel: first ? 'Damage start' : 'Damage end',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ),
      ),
    ),
  );
  late final map = Consumer(
    builder: (context, ref, _) => InteractiveMap(
      [widget.stretch],
      selected: widget.stretch,
      live: true,
      fix: widget.gps,
      onPick: pick,
      selectingDamage: true,
      overlay: ValueListenableBuilder(
        valueListenable: revision,
        builder: (c, _, _) => Stack(
          children: [
            if (portion case final p?)
              PolylineLayer(
                simplificationTolerance: 0,
                polylines: [
                  Polyline(points: p.points, color: Colors.red, strokeWidth: 6),
                ],
              ),
            MarkerLayer(
              key: const ValueKey('handles'),
              rotate: true,
              markers: [
                if (start case final a?) handle(c, a, true),
                if (end case final b?) handle(c, b, false),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  String? error;
  final history = <(RoutePoint?, RoutePoint?)>[];
  void change(RoutePoint? a, RoutePoint? b) => refresh(() {
    history.add((start, end));
    start = a;
    end = b;
    error = null;
  });
  Future<void> pick(LatLng point) async {
    final lines = routes(widget.stretch);
    if (end != null || active != null) return;
    final fixed = start;
    final hits = snapCandidates(point, lines)
      ..removeWhere((h) => fixed != null && h.section != fixed.section);
    if (hits.isEmpty) {
      setState(() => error = 'Choose the same route section or reset.');
      return;
    }
    final hit = hits.length == 1
        ? hits.first
        : await showDialog<RoutePoint>(
            context: context,
            builder: (c) => SimpleDialog(
              title: const Text('Choose overlapping route'),
              children: [
                for (final h in hits)
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(c, h),
                    child: Text(
                      'Section ${h.section + 1}, segment ${h.index.floor() + 1}',
                    ),
                  ),
              ],
            ),
          );
    if (!mounted || hit == null) return;
    final a = start == null ? hit : start!;
    final b = start == null ? end : hit;
    if (b != null && traceDamage(lines, a, b) == null) {
      setState(() => error = 'Choose two different points.');
      return;
    }
    change(a, b);
  }

  @override
  Widget build(BuildContext context) {
    final portion = this.portion;
    return Scaffold(
      appBar: AppBar(title: const Text('Damaged portion')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: map),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * .42,
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: Column(
                  children: [
                    Text(
                      error ??
                          (start == null
                              ? 'Tap the stretch to set the start (S).'
                              : end == null
                              ? 'Tap the same section to set the end (E).'
                              : 'Hold and drag S or E to adjust.'),
                      textAlign: TextAlign.center,
                    ),
                    if (portion != null)
                      Text('Damaged length: ${portion.label}', style: heading),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton(
                          onPressed: active != null || history.isEmpty
                              ? null
                              : () => refresh(() {
                                  final prev = history.removeLast();
                                  start = prev.$1;
                                  end = prev.$2;

                                  error = null;
                                }),
                          child: const Text('Undo'),
                        ),
                        TextButton(
                          onPressed: active != null || start == null
                              ? null
                              : () => change(null, null),
                          child: const Text('Reset'),
                        ),
                        FilledButton(
                          onPressed: active != null || portion == null
                              ? null
                              : () => Navigator.pop(context, portion),
                          child: const Text('Confirm portion'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
