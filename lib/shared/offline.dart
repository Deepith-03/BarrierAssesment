import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:sqlite3/sqlite3.dart';

import 'ui.dart';

class RasterPackage extends TileProvider {
  final Database db;
  late final int maxZoom;
  late final String credit;
  RasterPackage(String path)
    : db = sqlite3.open(path, mode: OpenMode.readOnly) {
    try {
      db.execute('PRAGMA trusted_schema=OFF');
      final meta = {
        for (final row in db.select('SELECT name,value FROM metadata'))
          row['name']: row['value'].toString(),
      };
      if (!['png', 'jpg', 'jpeg', 'webp'].contains(meta['format']) ||
          meta['scheme'] == 'xyz') {
        throw const FormatException('Choose raster TMS MBTiles');
      }
      credit = (meta['attribution'] ?? meta['name'] ?? 'Offline map')
          .replaceAll(RegExp('<[^>]*>'), '');
      final sample = db
          .select(
            'SELECT zoom_level,tile_column,tile_row,tile_data FROM tiles LIMIT 1',
          )
          .first;
      if (sample['tile_data'] is! Uint8List) throw const FormatException();
      maxZoom =
          int.tryParse(meta['maxzoom'] ?? '') ??
          db.select('SELECT MAX(zoom_level) AS z FROM tiles').first['z'];
      if (maxZoom < 0 || maxZoom > 30) throw const FormatException();
    } catch (_) {
      db.close();
      rethrow;
    }
  }
  Uint8List? read(int z, int x, int y) {
    final rows = db.select(
      'SELECT tile_data FROM tiles WHERE zoom_level=? AND tile_column=? AND tile_row=? LIMIT 1',
      [z, x, (1 << z) - 1 - y],
    );
    return rows.isEmpty ? null : rows.first['tile_data'] as Uint8List;
  }

  static final blank = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNgYAAAAAMAASsJTYQAAAAASUVORK5CYII=',
  );
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    try {
      final bytes = read(coordinates.z, coordinates.x, coordinates.y);
      if (bytes != null) return MemoryImage(bytes);
    } catch (_) {
      /* Keep vector overlays usable if the file is damaged. */
    }
    return MemoryImage(blank);
  }

  @override
  void dispose() => db.close();
}

extension Packages on LocalStore {
  String? package(String code) {
    final rows = db.select('SELECT path FROM packages WHERE code=?', [code]);
    if (rows.isEmpty) return null;
    final path = rows.first['path'] as String;
    return File(path).existsSync() ? path : null;
  }

  Future<void> install(
    String code,
    Stream<List<int>> stream,
    int length,
    void Function(int) progress,
  ) async {
    final file = File('$root/${DateTime.now().microsecondsSinceEpoch}.mbtiles');
    final old = package(code);
    try {
      final out = file.openWrite();
      var count = 0;
      try {
        await out.addStream(
          stream.map((chunk) {
            count += chunk.length;
            progress(count);
            return chunk;
          }),
        );
      } finally {
        await out.close();
      }
      if (length > 0 && length != count) {
        throw const FormatException('Incomplete transfer');
      }
      RasterPackage(file.path).dispose();
      db.execute('INSERT OR REPLACE INTO packages VALUES(?,?)', [
        code,
        file.path,
      ]);
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    }
    packageRevision.value++;
    if (old != null) await File(old).delete();
  }

  Future<void> removePackage(String code) async {
    final old = package(code);
    if (old != null) await File(old).delete();
    db.execute('DELETE FROM packages WHERE code=?', [code]);
    packageRevision.value++;
  }
}

class LocalTiles extends StatefulWidget {
  final String path;
  const LocalTiles(this.path, {super.key});
  @override
  State<LocalTiles> createState() => _LocalTilesState();
}

class _LocalTilesState extends State<LocalTiles> {
  RasterPackage? source;
  @override
  void initState() {
    super.initState();
    try {
      source = RasterPackage(widget.path);
    } catch (_) {
      source = null;
    }
  }

  @override
  Widget build(BuildContext c) {
    final tiles = source;
    return Stack(
      children: [
        if (tiles != null)
          TileLayer(
            tileProvider: tiles,
            maxNativeZoom: tiles.maxZoom,
            panBuffer: 0,
            keepBuffer: 1,
          ),
        Positioned(
          left: 4,
          bottom: 0,
          right: 145,
          child: IgnorePointer(
            child: ColoredBox(
              color: Colors.white,
              child: Text(
                tiles == null
                    ? 'Offline map unavailable'
                    : 'Offline ? ${tiles.credit}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class PackagePanel extends StatefulWidget {
  final LocalStore store;
  final Stretch stretch;
  const PackagePanel(this.store, this.stretch, {super.key});
  @override
  State<PackagePanel> createState() => _PackagePanelState();
}

class _PackagePanelState extends State<PackagePanel> {
  final url = TextEditingController();
  bool busy = false;
  int bytes = 0, total = 0;
  String? error;
  @override
  void dispose() {
    url.dispose();
    super.dispose();
  }

  String mb(int n) => '${(n / 1048576).toStringAsFixed(2)} MB';
  Future<void> run({bool download = false, bool remove = false}) async {
    setState(() {
      busy = true;
      error = null;
      bytes = total = 0;
    });
    final client = HttpClient()..autoUncompress = false;
    try {
      final code = widget.stretch.code;
      if (remove) {
        await widget.store.removePackage(code);
        return;
      }
      Stream<List<int>> input;
      if (download) {
        final uri = Uri.parse(url.text.trim());
        if (uri.scheme != 'https' || uri.host.isEmpty) {
          throw const FormatException();
        }
        final request = await client.getUrl(uri);
        request.followRedirects = false;
        final response = await request.close();
        if (response.statusCode != 200) throw const FormatException();
        total = response.contentLength;
        input = response;
      } else {
        final file = await openFile();
        if (file == null) return;
        total = await file.length();
        input = file.openRead();
      }
      await widget.store.install(
        code,
        input.timeout(const Duration(seconds: 60)),
        total,
        (n) {
          if (mounted && (n - bytes > 131072 || n == total)) {
            setState(() => bytes = n);
          }
        },
      );
    } catch (_) {
      error = 'Unable to update map. Check the file, direct HTTPS link and free space.';
    } finally {
      client.close(force: true);
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext c) {
    final path = widget.store.package(widget.stretch.code);
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Offline map')),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              title(widget.stretch.name),
              Text(
                path == null
                    ? 'No offline package'
                    : 'Available offline ? ${mb(File(path).lengthSync())}',
              ),
              const Text(
                'Use only raster MBTiles licensed for offline use. Choose a package covering this stretch. Outside coverage the base map is blank.',
              ),
              OutlinedButton(
                onPressed: busy ? null : () => run(),
                child: const Text('Import MBTiles'),
              ),
              TextField(
                controller: url,
                enabled: !busy,
                decoration: const InputDecoration(
                  labelText: 'Direct HTTPS package URL',
                ),
              ),
              FilledButton(
                onPressed: busy ? null : () => run(download: true),
                child: const Text('Download package'),
              ),
              if (busy) ...[
                LinearProgressIndicator(
                  value: total > 0 ? (bytes / total).clamp(0, 1) : null,
                ),
                Text(mb(bytes)),
              ],
              if (error != null) Text(error!),
              if (path != null)
                TextButton(
                  onPressed: busy ? null : () => run(remove: true),
                  child: const Text('Remove offline map'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
