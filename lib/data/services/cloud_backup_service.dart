import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

import '../../domain/models/sync_models.dart';
import 'export_service.dart';
import 'local_database_service.dart';

/// Strictly opt-in Cloud Backup & Restore service.
/// Makes ZERO network requests unless [SyncConfig.backupEnabled] is true and
/// a remote endpoint is configured.
class CloudBackupService {
  CloudBackupService({
    required this._databaseService,
    required this._exportService,
    this._httpClient,
  });

  static const List<String> _restoreTableOrder = [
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
  final ExportService _exportService;
  final http.Client? _httpClient;

  /// Always creates a portable local JSON backup snapshot (100% offline).
  Future<File> createLocalBackupFile() => _exportService.exportJson();

  /// Uploads a backup snapshot to the user's configured self-hosted endpoint.
  /// Returns `false` with zero network calls if backup is disabled or URL empty.
  Future<bool> pushBackupIfEnabled(SyncConfig config) async {
    if (!config.backupEnabled || config.serverUrl.trim().isEmpty) {
      return false;
    }
    final file = await createLocalBackupFile();
    final body = await file.readAsString();
    final base = config.serverUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/api/v1/backup');

    final client = _httpClient ?? http.Client();
    try {
      final response = await client.put(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (config.pairingCode.isNotEmpty)
            'X-Nurtur-Household': config.pairingCode,
        },
        body: body,
      );
      return response.statusCode >= 200 && response.statusCode < 300;
    } finally {
      if (_httpClient == null) client.close();
    }
  }

  /// Atomically restores settings and domain tables from a Nurtur JSON backup.
  Future<int> restoreFromJsonString(String jsonContent) async {
    final decoded = jsonDecode(jsonContent);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid Nurtur backup JSON.');
    }

    final db = await _databaseService.database;
    var restoredRows = 0;

    await db.transaction((txn) async {
      // Clear child tables before parent tables to satisfy foreign keys
      for (final table in _restoreTableOrder.reversed) {
        if (decoded.containsKey(table)) {
          await txn.delete(table);
        }
      }

      for (final table in _restoreTableOrder) {
        final rawRows = decoded[table];
        if (rawRows is! List) continue;
        for (final item in rawRows) {
          if (item is! Map) continue;
          final row = Map<String, Object?>.from(item);
          await txn.insert(
            table,
            row,
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
          restoredRows++;
        }
      }
    });

    return restoredRows;
  }
}
