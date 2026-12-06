import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../../../../data/services/cloud_backup_service.dart';
import '../../../../data/services/local_database_service.dart';
import '../../../../data/services/partner_sync_service.dart';
import '../../../../domain/models/sync_models.dart';
import '../../../../domain/utils/tracking_formatters.dart';

/// Manages strictly opt-in Cloud Backup & True-Time Partner View sync settings.
class SyncViewModel extends ChangeNotifier {
  SyncViewModel({
    required this._databaseService,
    required this._backupService,
    required this._partnerSyncService,
  });

  static const int _accountId = 0;

  final LocalDatabaseService _databaseService;
  final CloudBackupService _backupService;
  final PartnerSyncService _partnerSyncService;

  SyncConfig _config = const SyncConfig();
  SyncConfig get config => _config;

  int _pendingOutboxCount = 0;
  int get pendingOutboxCount => _pendingOutboxCount;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  String? _statusMessage;
  String? get statusMessage => _statusMessage;

  Future<void> load() async {
    final db = await _databaseService.database;
    final rows = await db.query(
      'settings',
      where: 'account_id = ?',
      whereArgs: [_accountId],
    );
    final map = <String, String>{
      for (final r in rows) r['key']! as String: r['value']! as String,
    };

    _config = SyncConfig(
      backupEnabled: map['sync_backup_enabled'] == '1',
      partnerSyncEnabled: map['sync_partner_enabled'] == '1',
      serverUrl: map['sync_server_url'] ?? '',
      pairingCode: map['sync_pairing_code'] ?? '',
      lastBackupAt: map['sync_last_backup_at'] != null
          ? DateTime.tryParse(map['sync_last_backup_at']!)
          : null,
      lastSyncedAt: map['sync_last_synced_at'] != null
          ? DateTime.tryParse(map['sync_last_synced_at']!)
          : null,
    );
    _pendingOutboxCount = (await _partnerSyncService.listPendingOutbox()).length;
    notifyListeners();
  }

  Future<void> updateConfig({
    bool? backupEnabled,
    bool? partnerSyncEnabled,
    String? serverUrl,
    String? pairingCode,
  }) async {
    _config = _config.copyWith(
      backupEnabled: backupEnabled,
      partnerSyncEnabled: partnerSyncEnabled,
      serverUrl: serverUrl,
      pairingCode: pairingCode,
    );
    await _persistConfig();
    notifyListeners();
  }

  Future<String> generateNewPairingCode() async {
    final code = PartnerSyncService.generatePairingCode();
    await updateConfig(pairingCode: code);
    return code;
  }

  Future<File> createLocalBackup() async {
    _isBusy = true;
    _statusMessage = null;
    notifyListeners();
    try {
      final file = await _backupService.createLocalBackupFile();
      _config = _config.copyWith(lastBackupAt: DateTime.now().toUtc());
      await _persistConfig();
      _statusMessage = 'Local backup created.';
      return file;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<int> restoreFromJson(String jsonContent) async {
    _isBusy = true;
    _statusMessage = null;
    notifyListeners();
    try {
      final count = await _backupService.restoreFromJsonString(jsonContent);
      _statusMessage = 'Restored $count records locally.';
      return count;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<SyncRunResult> syncNow() async {
    _isBusy = true;
    _statusMessage = null;
    notifyListeners();
    try {
      final result = await _partnerSyncService.syncPendingOutbox(_config);
      _pendingOutboxCount =
          (await _partnerSyncService.listPendingOutbox()).length;
      if (result.errorMessage != null) {
        _statusMessage = result.errorMessage;
      } else if (!result.networkAttempted) {
        _statusMessage = 'Partner View sync is disabled (staying offline).';
      } else {
        _config = _config.copyWith(lastSyncedAt: DateTime.now().toUtc());
        await _persistConfig();
        _statusMessage = 'Synced ${result.pushedCount} pending changes.';
      }
      return result;
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> _persistConfig() async {
    final db = await _databaseService.database;
    final entries = <String, String>{
      'sync_backup_enabled': _config.backupEnabled ? '1' : '0',
      'sync_partner_enabled': _config.partnerSyncEnabled ? '1' : '0',
      'sync_server_url': _config.serverUrl.trim(),
      'sync_pairing_code': _config.pairingCode.trim(),
      if (_config.lastBackupAt != null)
        'sync_last_backup_at':
            TrackingFormatters.toUtcIso(_config.lastBackupAt!),
      if (_config.lastSyncedAt != null)
        'sync_last_synced_at':
            TrackingFormatters.toUtcIso(_config.lastSyncedAt!),
    };
    final batch = db.batch();
    for (final e in entries.entries) {
      batch.insert(
        'settings',
        {'account_id': _accountId, 'key': e.key, 'value': e.value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }
}
