import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/services.dart';

import '../../shared/geo.dart';
import '../../shared/location.dart';

import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:xml/xml.dart';

import '../../shared/ui.dart';

Stretch parseRoute(String filename, String source) {
  if (!filename.toLowerCase().endsWith('.kml')) {
    throw const FormatException('Select a .kml file');
  }
  final doc = XmlDocument.parse(source);
  if (doc.rootElement.name.local != 'kml') {
    throw const FormatException('Expected a KML document');
  }
  Iterable<XmlElement> descendants(XmlNode n, String name) =>
      n.descendants.whereType<XmlElement>().where((e) => e.name.local == name);
  final geometry = <List<(double, double)>>[];
  var distance = 0.0, lines = 0;
  for (final line in descendants(doc, 'LineString')) {
    final value =
        descendants(line, 'coordinates').firstOrNull?.innerText.trim() ?? '';
    final points = value.split(RegExp(r'\s+')).map((v) {
      final parts = v.split(',');
      final x = double.tryParse(parts.first),
          y = parts.length > 1 ? double.tryParse(parts[1]) : null;
      if (x == null ||
          y == null ||
          !x.isFinite ||
          !y.isFinite ||
          x.abs() > 180 ||
          y.abs() > 90) {
        throw const FormatException('Invalid route coordinates');
      }
      return (x * math.pi / 180, y * math.pi / 180);
    }).toList();
    if (points.length < 2) {
      throw const FormatException('Route needs at least two points');
    }
    geometry.add(points);
    lines++;
    for (var i = 1; i < points.length; i++) {
      final (x, y) = points[i - 1];
      final (u, v) = points[i];
      final h =
          math.pow(math.sin((v - y) / 2), 2) +
          math.cos(y) * math.cos(v) * math.pow(math.sin((u - x) / 2), 2);
      distance += 12742 * math.asin(math.sqrt(h.clamp(0, 1)));
    }
  }
  if (lines == 0) {
    throw const FormatException('Missing LineString route coordinates');
  }
  final stem = filename.substring(0, filename.length - 4);
  final code = RegExp(r'^[A-Za-z0-9-]+').stringMatch(stem)?.toUpperCase();
  if (code == null) {
    throw const FormatException('File name must start with a stretch code');
  }
  final name = descendants(
    doc,
    'Placemark',
  ).expand((p) => descendants(p, 'name')).firstOrNull?.innerText.trim();
  return Stretch(
    name?.isNotEmpty == true
        ? name!
        : stem.replaceFirst(RegExp(r'^[^_]+_'), '').replaceAll('_', ' '),
    code,
    '${distance.toStringAsFixed(1)} km',
    0,
    [],
    geometry: geometry,
  );
}

class ImportStretch extends ConsumerStatefulWidget {
  const ImportStretch({super.key});
  @override
  ConsumerState<ImportStretch> createState() => _ImportState();
}

class _ImportState extends ConsumerState<ImportStretch> {
  final files = <(String, Stretch?, String)>[];
  bool busy = false;
  Future<void> browse() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final selected = await openFiles(
        acceptedTypeGroups: [
          const XTypeGroup(
            label: 'KML routes',
            extensions: ['kml'],
            mimeTypes: [
              'application/vnd.google-earth.kml+xml',
              'application/xml',
              'text/xml',
              'application/octet-stream',
            ],
          ),
        ],
      );
      for (final f in selected) {
        try {
          final s = parseRoute(f.name, await f.readAsString());
          if (!mounted) return;
          if (ref.read(repository).stretches.any((x) => x.code == s.code) ||
              files.any((x) => x.$2?.code == s.code)) {
            throw const FormatException('Stretch code already exists');
          }
          files.add((f.name, s, 'Valid KML • ${s.km}'));
        } catch (e) {
          files.add((
            f.name,
            null,
            e is FormatException ? e.message : 'Unable to read route geometry',
          ));
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open the file picker')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) => DraftGuard(
    draft: 'selected files',
    dirty: files.isNotEmpty,
    child: Screen(
      'Add Stretch',
      content([
        title('KML Route Import'),
        if (kDebugMode)
          OutlinedButton.icon(
            icon: const Icon(Icons.route),
            label: const Text('Generate Test Stretch Near Me'),
            onPressed: busy
                ? null
                : () async {
                    setState(() => busy = true);
                    try {
                      final fix = await ref.read(deviceLocation).capture();
                      if (!c.mounted) return;
                      final draft = await Navigator.of(c).push<Stretch>(
                        MaterialPageRoute(
                          builder: (_) => _Nearby(fix, {
                            for (final s in ref.read(repository).stretches)
                              s.code,
                            for (final f in files)
                              if (f.$2 != null) f.$2!.code,
                          }),
                        ),
                      );
                      if (mounted && draft != null) {
                        files.add((
                          '${draft.code}.kml',
                          draft,
                          'Generated · ${draft.km}',
                        ));
                      }
                    } catch (e) {
                      if (c.mounted) {
                        ScaffoldMessenger.of(c).showSnackBar(
                          SnackBar(content: Text(locationError(e))),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => busy = false);
                    }
                  },
          ),
        Panel([
          const Icon(Icons.cloud_upload_outlined, size: 56, color: blue),
          title('Select KML files'),
          const Text(
            'Each .kml file represents one forest barrier stretch. Multiple files supported.',
          ),
          action(
            busy ? 'Reading files…' : 'Browse files',
            busy ? null : browse,
            Icons.folder_open,
          ),
        ]),
        title('Selected files  ${files.length}'),
        for (final item in files)
          Panel([
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.$1),
              subtitle: Text(item.$3),
              trailing: IconButton(
                tooltip: 'Remove file',
                icon: const Icon(Icons.close),
                onPressed: busy
                    ? null
                    : () => setState(() => files.remove(item)),
              ),
            ),
            if (item.$2 case final route?)
              SizedBox(
                height: 200,
                child: InteractiveMap([route], selected: route),
              ),
          ]),
      ]),
      footer: action(
        'Add Stretch',
        busy || files.isEmpty || files.any((f) => f.$2 == null)
            ? null
            : () {
                ref
                    .read(repository)
                    .importStretches(files.map((f) => f.$2!).toList());
                c.pop();
              },
        Icons.add_location_alt,
      ),
    ),
  );
}

class UserForm extends ConsumerStatefulWidget {
  final String? id;
  const UserForm({this.id, super.key});
  @override
  ConsumerState<UserForm> createState() => _UserForm();
}

class _UserForm extends ConsumerState<UserForm> {
  final form = GlobalKey<FormState>();
  late final Staff? prior;
  late String name, id, email, mobile, role, status;
  late Set<String> assigned;
  String search = '', password = '';
  bool hidden = true;
  @override
  void initState() {
    super.initState();
    prior = ref
        .read(repository)
        .staff
        .where((u) => u.id == widget.id)
        .firstOrNull;
    name = prior?.name ?? '';
    id = prior?.id ?? '';
    email = prior?.email ?? '';
    mobile = prior?.mobile ?? '';
    role = prior?.role ?? fieldStaff;
    status = prior?.status ?? 'Active';
    assigned = {...?prior?.assignments};
  }

  Widget field(
    String label,
    String value,
    ValueChanged<String> change, {
    TextInputType? type,
  }) => TextFormField(
    initialValue: value,
    keyboardType: type,
    decoration: InputDecoration(labelText: label),
    onChanged: (v) => setState(() => change(v.trim())),
    validator: (v) {
      final input = v?.trim() ?? '';
      if (input.isEmpty && label != 'Mobile number') {
        return 'Enter ${label.toLowerCase()}';
      }
      if (label == 'Work email' &&
          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(input)) {
        return 'Enter a valid email';
      }
      if (ref
          .read(repository)
          .staff
          .any(
            (u) =>
                u != prior &&
                ((label == 'Employee ID' &&
                        u.id.toLowerCase() == input.toLowerCase()) ||
                    (label == 'Work email' &&
                        u.email.toLowerCase() == input.toLowerCase())),
          )) {
        return 'Already in use';
      }
      return null;
    },
  );
  @override
  Widget build(BuildContext c) => DraftGuard(
    draft: 'user changes',
    dirty:
        name != (prior?.name ?? '') ||
        id != (prior?.id ?? '') ||
        mobile != (prior?.mobile ?? '') ||
        email != (prior?.email ?? '') ||
        role != (prior?.role ?? fieldStaff) ||
        status != (prior?.status ?? 'Active') ||
        password.isNotEmpty ||
        assigned.length != (prior?.assignments.length ?? 0) ||
        !assigned.containsAll(prior?.assignments ?? {}),
    child: Screen(
      prior == null ? 'Add User' : 'Manage User',
      Form(
        key: form,
        child: content([
          Panel([
            title('Personal information'),
            field('Full name', name, (v) => name = v),
            field('Employee ID', id, (v) => id = v),
            field(
              'Mobile number',
              mobile,
              (v) => mobile = v,
              type: TextInputType.phone,
            ),
            field(
              'Work email',
              email,
              (v) => email = v,
              type: TextInputType.emailAddress,
            ),
          ]),
          Panel([
            title('Account configuration'),
            const Text('Role'),
            chips(
              [fieldStaff, controlStaff],
              role,
              (v) => setState(() => role = v),
            ),
            TextFormField(
              obscureText: hidden,
              onChanged: (v) => setState(() => password = v),
              decoration: InputDecoration(
                labelText: 'Temporary password',
                suffixIcon: IconButton(
                  tooltip: 'Toggle visibility',
                  icon: Icon(hidden ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => hidden = !hidden),
                ),
              ),
            ),
            const Text('Account status'),
            chips(
              ['Active', temporary, 'Inactive'],
              status,
              (v) => setState(() => status = v),
            ),
          ]),
          if (role == fieldStaff)
            Panel([
              title('Stretch assignment • ${assigned.length} selected'),
              TextField(
                decoration: const InputDecoration(hintText: 'Search stretches'),
                onChanged: (v) => setState(() => search = v.toLowerCase()),
              ),
              for (final s
                  in ref
                      .watch(repository)
                      .stretches
                      .where(
                        (s) => '${s.code} ${s.name}'.toLowerCase().contains(
                          search,
                        ),
                      ))
                CheckboxListTile(
                  title: Text(s.code),
                  subtitle: Text('${s.km} • ${s.status}'),
                  value: assigned.contains(s.code),
                  onChanged: (v) => setState(() {
                    if (v == true) {
                      assigned.add(s.code);
                    } else {
                      assigned.remove(s.code);
                    }
                  }),
                ),
            ]),
        ]),
      ),
      footer: action('Save User', () {
        if (!form.currentState!.validate()) return;
        ref
            .read(repository)
            .saveUser(
              prior,
              Staff(
                name,
                id,
                mobile,
                email,
                role,
                password.isNotEmpty ? temporary : status,
                role == fieldStaff ? assigned : {},
              ),
            );
        c.pop();
      }, Icons.save),
    ),
  );
}

String nearbyKml(GpsFix start, double heading, String name) {
  final end = destination(start.point, heading * rad, 500);
  final doc = XmlBuilder();
  doc.element(
    'kml',
    attributes: {'xmlns': 'http://www.opengis.net/kml/2.2'},
    nest: () {
      doc.element(
        'Placemark',
        nest: () {
          doc.element('name', nest: name);
          doc.element(
            'LineString',
            nest: () {
              doc.element(
                'coordinates',
                nest:
                    '${start.longitude},${start.latitude},0 ${end.longitude},${end.latitude},0',
              );
            },
          );
        },
      );
    },
  );
  return doc.buildDocument().toXmlString();
}

class _Nearby extends StatefulWidget {
  final GpsFix start;
  final Set<String> taken;
  const _Nearby(this.start, this.taken);
  @override
  State<_Nearby> createState() => _NearbyState();
}

class _NearbyState extends State<_Nearby> {
  String name = 'Nearby Test Stretch';
  late String code;
  double heading = 90;
  @override
  void initState() {
    super.initState();
    var i = 1;
    do {
      code = 'TEST-S-${(i++).toString().padLeft(4, '0')}';
    } while (widget.taken.contains(code));
  }

  @override
  Widget build(BuildContext context) {
    final source = nearbyKml(widget.start, heading, name);
    final valid =
        RegExp(r'^[A-Z0-9-]+$').hasMatch(code) && !widget.taken.contains(code);
    final preview = parseRoute('${valid ? code : "TEST"}.kml', source);
    return Scaffold(
      appBar: AppBar(title: const Text('Preview test stretch')),
      body: SafeArea(
        child: content([
          Text(
            'Start · ${widget.start.coordinates} ±${widget.start.accuracyLabel}',
          ),
          SizedBox(
            height: 250,
            child: InteractiveMap(
              [preview],
              selected: preview,
              fix: widget.start,
            ),
          ),
          Text('500 m · Bearing ${heading.round()}°'),
          Slider(
            value: heading,
            max: 359,
            divisions: 359,
            onChanged: (v) => setState(() => heading = v),
          ),
          TextFormField(
            initialValue: code,
            decoration: InputDecoration(
              labelText: 'Stretch code',
              errorText: valid
                  ? null
                  : 'Use a unique code with letters, numbers or hyphens',
            ),
            onChanged: (v) => setState(() => code = v.trim().toUpperCase()),
          ),
          TextFormField(
            initialValue: name,
            decoration: const InputDecoration(labelText: 'Stretch name'),
            onChanged: (v) => setState(() => name = v.trim()),
          ),
          OutlinedButton(
            onPressed: !valid || name.isEmpty
                ? null
                : () async {
                    try {
                      await const MethodChannel('barrier/export')
                          .invokeMethod('save', {
                            'content': source,
                            'name': '$code.kml',
                            'mime': 'application/vnd.google-earth.kml+xml',
                          });
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Could not export KML')),
                        );
                      }
                    }
                  },
            child: const Text('Export KML'),
          ),
          action(
            'Use this stretch',
            !valid || name.isEmpty
                ? null
                : () => Navigator.pop(context, preview),
          ),
          const Text(
            'Tap Add Stretch after preview, then assign it under Users.',
          ),
        ]),
      ),
    );
  }
}
