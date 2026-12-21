import 'package:latlong2/latlong.dart' show LatLng;

import 'ui.dart';
import 'geo.dart';
import 'location.dart';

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

class _DamagePickerState extends ConsumerState<DamagePicker> {
  late RoutePoint? start = widget.initial?.start, end = widget.initial?.end;
  bool movingStart = false;
  String? error;
  final history = <(RoutePoint?, RoutePoint?)>[];
  void change(RoutePoint? a, RoutePoint? b) => setState(() {
    history.add((start, end));
    start = a;
    end = b;
    error = null;
    movingStart = false;
  });
  Future<void> pick(LatLng point) async {
    final lines = routes(widget.stretch);
    final fixed = movingStart ? end : start;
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
    final a = start == null || movingStart ? hit : start!;
    final b = start == null || movingStart ? end : hit;
    if (b != null && traceDamage(lines, a, b) == null) {
      setState(() => error = 'Choose two different points.');
      return;
    }
    change(a, b);
  }

  @override
  Widget build(BuildContext context) {
    final portion = start == null || end == null
        ? null
        : traceDamage(routes(widget.stretch), start!, end!);
    return Scaffold(
      appBar: AppBar(title: const Text('Damaged portion')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: InteractiveMap(
                [widget.stretch],
                selected: widget.stretch,
                fix: ref.watch(assessmentLocation).fix ?? widget.gps,
                onPick: pick,
                selectingDamage: true,
                preview: portion,
                start: portion == null ? start?.point : null,
              ),
            ),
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
                              : movingStart
                              ? 'Tap to move the start (S).'
                              : end == null
                              ? 'Tap the same section to set the end (E).'
                              : 'Tap to move the end (E).'),
                      textAlign: TextAlign.center,
                    ),
                    if (portion != null)
                      Text('Damaged length: ${portion.label}', style: heading),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        if (portion != null)
                          TextButton(
                            onPressed: () => setState(() {
                              movingStart = !movingStart;
                              error = null;
                            }),
                            child: Text(
                              movingStart ? 'Adjust end' : 'Adjust start',
                            ),
                          ),
                        TextButton(
                          onPressed: history.isEmpty
                              ? null
                              : () => setState(() {
                                  final prev = history.removeLast();
                                  start = prev.$1;
                                  end = prev.$2;
                                  movingStart = false;
                                  error = null;
                                }),
                          child: const Text('Undo'),
                        ),
                        TextButton(
                          onPressed: start == null
                              ? null
                              : () => change(null, null),
                          child: const Text('Reset'),
                        ),
                        FilledButton(
                          onPressed: portion == null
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
