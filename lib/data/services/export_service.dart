import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../repositories/period_repository.dart';
import 'local_database_service.dart';
import 'photo_pipeline_service.dart';

/// 100% offline local data export service supporting JSON, CSV, replayable SQL,
/// and uncompressed (`Store`) Photos ZIP partitioned strictly under 100 MB.
class ExportService {
  ExportService({
    required this._databaseService,
    required this._photoPipelineService,
    this._customExportDir,
  });

  /// Strictly under 100 MB (99 MiB safety margin for ZIP central directory).
  static const int defaultMaxZipPartBytes = 99 * 1024 * 1024;

  static const List<String> _allTables = [
    'settings',
    'feeds',
    'feed_segments',
    'diapers',
    'sleeps',
    'bottles',
    'pumps',
    'solids',
    'growth',
    'periods',
    'album_photos',
  ];

  final LocalDatabaseService _databaseService;
  final PhotoPipelineService _photoPipelineService;
  final String? _customExportDir;

  Future<Directory> _exportDir() async {
    if (_customExportDir != null) {
      final d = Directory(_customExportDir);
      if (!d.existsSync()) await d.create(recursive: true);
      return d;
    }
    final temp = await getTemporaryDirectory();
    final d = Directory(p.join(temp.path, 'nurtur_exports'));
    if (!d.existsSync()) await d.create(recursive: true);
    return d;
  }

  String _todayStamp() => PeriodRepository.formatYmd(DateTime.now());

  Future<File> exportJson() async {
    final db = await _databaseService.database;
    final payload = <String, Object?>{
      'exported_at': DateTime.now().toUtc().toIso8601String(),
      'schema_version': LocalDatabaseService.schemaVersion,
    };
    for (final table in _allTables) {
      payload[table] = await db.query(table);
    }

    final dir = await _exportDir();
    final file = File(p.join(dir.path, 'nurtur-${_todayStamp()}.json'));
    const encoder = JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(payload));
    return file;
  }

  Future<File> exportCsv() async {
    final db = await _databaseService.database;
    final buf = StringBuffer();
    buf.writeln('kind,timestamp,ended_at,summary,value,unit,notes');

    void writeRow(List<Object?> cols) {
      buf.writeln(cols.map(_escapeCsv).join(','));
    }

    final feeds = await db.query(
      'feeds',
      where: 'deleted_at IS NULL',
      orderBy: 'started_at DESC',
    );
    for (final r in feeds) {
      writeRow([
        'feed',
        r['started_at'],
        r['ended_at'] ?? '',
        'last_side=${r['last_side']}',
        '',
        '',
        r['notes'] ?? '',
      ]);
    }

    final diapers = await db.query(
      'diapers',
      where: 'deleted_at IS NULL',
      orderBy: 'logged_at DESC',
    );
    for (final r in diapers) {
      writeRow([
        'diaper',
        r['logged_at'],
        '',
        r['type'],
        r['color'] ?? '',
        r['consistency'] ?? '',
        r['notes'] ?? '',
      ]);
    }

    final sleeps = await db.query(
      'sleeps',
      where: 'deleted_at IS NULL',
      orderBy: 'started_at DESC',
    );
    for (final r in sleeps) {
      writeRow([
        'sleep',
        r['started_at'],
        r['ended_at'] ?? '',
        'sleep',
        '',
        '',
        r['notes'] ?? '',
      ]);
    }

    final bottles = await db.query(
      'bottles',
      where: 'deleted_at IS NULL',
      orderBy: 'logged_at DESC',
    );
    for (final r in bottles) {
      writeRow([
        'bottle',
        r['logged_at'],
        '',
        r['milk_type'],
        r['amount_ml'],
        'ml',
        r['notes'] ?? '',
      ]);
    }

    final pumps = await db.query(
      'pumps',
      where: 'deleted_at IS NULL',
      orderBy: 'logged_at DESC',
    );
    for (final r in pumps) {
      writeRow([
        'pump',
        r['logged_at'],
        '',
        r['side'],
        r['amount_ml'],
        'ml (${r['duration_minutes']}m)',
        r['notes'] ?? '',
      ]);
    }

    final solids = await db.query(
      'solids',
      where: 'deleted_at IS NULL',
      orderBy: 'logged_at DESC',
    );
    for (final r in solids) {
      writeRow([
        'solid',
        r['logged_at'],
        '',
        r['food'],
        r['portion'] ?? '',
        r['reaction'] ?? '',
        r['notes'] ?? '',
      ]);
    }

    final growth = await db.query(
      'growth',
      where: 'deleted_at IS NULL',
      orderBy: 'logged_at DESC',
    );
    for (final r in growth) {
      writeRow([
        'growth',
        r['logged_at'],
        '',
        'weight=${r['weight_g']}g;height=${r['height_mm']}mm;head=${r['head_mm']}mm',
        r['weight_g'],
        'g',
        r['notes'] ?? '',
      ]);
    }

    final dir = await _exportDir();
    final file = File(p.join(dir.path, 'nurtur-${_todayStamp()}.csv'));
    await file.writeAsString(buf.toString());
    return file;
  }

  Future<File> exportSql() async {
    final db = await _databaseService.database;
    final buf = StringBuffer();
    buf.writeln('-- Nurtur SQLite export (${DateTime.now().toUtc().toIso8601String()})');
    buf.writeln('BEGIN TRANSACTION;');

    final schemaRows = await db.rawQuery(
      "SELECT sql FROM sqlite_master WHERE type IN ('table', 'index') "
      "AND name NOT LIKE 'sqlite_%' AND sql IS NOT NULL",
    );
    for (final s in schemaRows) {
      buf.writeln('${s['sql']};');
    }

    for (final table in _allTables) {
      final rows = await db.query(table);
      for (final row in rows) {
        final cols = row.keys.join(', ');
        final vals = row.values.map(_sqlLiteral).join(', ');
        buf.writeln('INSERT INTO $table ($cols) VALUES ($vals);');
      }
    }

    buf.writeln('COMMIT;');
    final dir = await _exportDir();
    final file = File(p.join(dir.path, 'nurtur-${_todayStamp()}.sql'));
    await file.writeAsString(buf.toString());
    return file;
  }

  /// Generates uncompressed (`Store`) ZIP archive(s) strictly under
  /// [maxPartBytes] per part in a background Dart isolate.
  Future<List<File>> exportPhotosZip({
    int maxPartBytes = defaultMaxZipPartBytes,
  }) async {
    final db = await _databaseService.database;
    final rows = await db.query(
      'album_photos',
      where: 'deleted_at IS NULL',
      orderBy: 'taken_at ASC',
    );

    final photoDir = await _photoPipelineService.resolvePhotoDirectory();
    final entries = <({String archiveName, String filePath, int size})>[];
    for (final row in rows) {
      final fullKey = (row['full_key'] as String?) ?? '';
      if (fullKey.isEmpty) continue;
      final file = File(p.join(photoDir.path, fullKey));
      if (!file.existsSync()) continue;
      final taken = ((row['taken_at'] as String?) ?? '')
          .replaceAll(':', '-')
          .replaceAll('T', '_')
          .split('.')
          .first;
      entries.add((
        archiveName: '${taken}_$fullKey',
        filePath: file.path,
        size: file.lengthSync(),
      ));
    }

    if (entries.isEmpty) return const [];

    // Partition entries so each ZIP stays strictly under maxPartBytes
    final parts = <List<({String archiveName, String filePath, int size})>>[];
    var current = <({String archiveName, String filePath, int size})>[];
    var currentSize = 0;
    const overheadPerFile = 256;

    for (final entry in entries) {
      final needed = entry.size + overheadPerFile;
      if (current.isNotEmpty && currentSize + needed > maxPartBytes) {
        parts.add(current);
        current = [];
        currentSize = 0;
      }
      current.add(entry);
      currentSize += needed;
    }
    if (current.isNotEmpty) parts.add(current);

    final exportDir = await _exportDir();
    final stamp = _todayStamp();
    final totalParts = parts.length;

    final outPaths = await Isolate.run(() {
      final encoder = ZipEncoder();
      final paths = <String>[];
      for (var i = 0; i < parts.length; i++) {
        final archive = Archive();
        for (final item in parts[i]) {
          final bytes = File(item.filePath).readAsBytesSync();
          archive.addFile(
            ArchiveFile.noCompress(item.archiveName, bytes.length, bytes),
          );
        }
        final zipBytes = encoder.encode(archive);
        final fileName = totalParts == 1
            ? 'nurtur-photos-$stamp.zip'
            : 'nurtur-photos-$stamp-part-${i + 1}-of-$totalParts.zip';
        final outPath = p.join(exportDir.path, fileName);
        File(outPath).writeAsBytesSync(zipBytes);
        paths.add(outPath);
      }
      return paths;
    });

    return outPaths.map(File.new).toList();
  }

  static String _escapeCsv(Object? value) {
    final s = (value ?? '').toString();
    if (s.contains(',') || s.contains('"') || s.contains('\n')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  static String _sqlLiteral(Object? value) {
    if (value == null) return 'NULL';
    if (value is num) return value.toString();
    final escaped = value.toString().replaceAll("'", "''");
    return "'$escaped'";
  }
}
