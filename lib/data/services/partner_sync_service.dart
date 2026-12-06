import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

import '../../domain/models/sync_models.dart';
import '../../domain/utils/tracking_formatters.dart';
import 'local_database_service.dart';

/// Strictly opt-in True-Time Sync (Partner View) engine built on a local-first
/// SQLite outbox queue with client-generated UUID idempotency and single-active
/// timer conflict resolution.
class PartnerSyncService {
  PartnerSyncService({
    required this._databaseService,
    this._httpClient,
  });

  final LocalDatabaseService _databaseService;
  final http.Client? _httpClient;

  static String generatePairingCode() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    String chunk() => List.generate(
          4,
          (_) => alphabet[rng.nextInt(alphabet.length)],
        ).join();
    return 'NURTUR-${chunk()}-${chunk()}';
  }

  static String generateClientUuid() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Enqueues an idempotent mutation into `sync_outbox`.
  /// Calling again with the same [clientUuid] is safely ignored.
  Future<void> enqueueMutation({
    required String entityKind,
    required int entityId,
    required String operation,
    required Map<String, Object?> payload,
    String? clientUuid,
  }) async {
    final db = await _databaseService.database;
    final uuid = clientUuid ?? generateClientUuid();
    await db.insert(
      'sync_outbox',
      {
        'entity_kind': entityKind,
        'entity_id': entityId,
        'operation': operation,
        'client_uuid': uuid,
        'payload_json': jsonEncode(payload),
        'updated_at': TrackingFormatters.toUtcIso(DateTime.now().toUtc()),
        'synced_at': null,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<List<SyncOutboxItem>> listPendingOutbox() async {
    final db = await _databaseService.database;
    final rows = await db.query(
      'sync_outbox',
      where: 'synced_at IS NULL',
      orderBy: 'updated_at ASC, id ASC',
    );
    return rows
        .map(
          (r) => SyncOutboxItem(
            id: r['id']! as int,
            entityKind: r['entity_kind']! as String,
            entityId: r['entity_id']! as int,
            operation: r['operation']! as String,
            clientUuid: r['client_uuid']! as String,
            payloadJson: r['payload_json']! as String,
            updatedAt: TrackingFormatters.parseUtc(r['updated_at']! as String),
            syncedAt: r['synced_at'] != null
                ? TrackingFormatters.parseUtc(r['synced_at']! as String)
                : null,
          ),
        )
        .toList();
  }

  /// Pushes pending outbox items when Partner View sync is enabled.
  /// Guarantees ZERO network activity when [SyncConfig.partnerSyncEnabled] is false.
  Future<SyncRunResult> syncPendingOutbox(SyncConfig config) async {
    if (!config.partnerSyncEnabled ||
        config.serverUrl.trim().isEmpty ||
        config.pairingCode.trim().isEmpty) {
      return const SyncRunResult(networkAttempted: false, pushedCount: 0);
    }

    final pending = await listPendingOutbox();
    if (pending.isEmpty) {
      return const SyncRunResult(networkAttempted: true, pushedCount: 0);
    }

    final base = config.serverUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.parse('$base/api/v1/sync/outbox');
    final client = _httpClient ?? http.Client();

    try {
      final response = await client.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'X-Nurtur-Household': config.pairingCode.trim(),
        },
        body: jsonEncode({
          'mutations': [
            for (final item in pending)
              {
                'client_uuid': item.clientUuid,
                'entity_kind': item.entityKind,
                'entity_id': item.entityId,
                'operation': item.operation,
                'updated_at': TrackingFormatters.toUtcIso(item.updatedAt),
                'payload': jsonDecode(item.payloadJson),
              },
          ],
        }),
      );

      if (response.statusCode < 200 || response.statusCode >= 300) {
        return SyncRunResult(
          networkAttempted: true,
          pushedCount: 0,
          errorMessage: 'Sync server returned HTTP ${response.statusCode}.',
        );
      }

      final db = await _databaseService.database;
      final nowIso = TrackingFormatters.toUtcIso(DateTime.now().toUtc());
      final batch = db.batch();
      for (final item in pending) {
        batch.update(
          'sync_outbox',
          {'synced_at': nowIso},
          where: 'id = ?',
          whereArgs: [item.id],
        );
      }
      await batch.commit(noResult: true);
      return SyncRunResult(networkAttempted: true, pushedCount: pending.length);
    } catch (e) {
      return SyncRunResult(
        networkAttempted: true,
        pushedCount: 0,
        errorMessage: 'Offline or sync unreachable: $e',
      );
    } finally {
      if (_httpClient == null) client.close();
    }
  }

  /// Resolves concurrent single-active timer conflicts (`feeds` or `sleeps`)
  /// per SPECS.md Section 6: prefers the latest `started_at` and surfaces a
  /// clear conflict notice before closing the stale open session.
  static TimerConflictNotice? resolveActiveTimerConflict({
    required ActiveTimerSnapshot localActive,
    required ActiveTimerSnapshot remoteActive,
  }) {
    if (localActive.kind != remoteActive.kind) return null;
    if (localActive.startedAt == remoteActive.startedAt) return null;

    final localWins = localActive.startedAt.isAfter(remoteActive.startedAt);
    final winner = localWins ? localActive : remoteActive;
    final stale = localWins ? remoteActive : localActive;
    final label = winner.kind == 'feed' ? 'nursing' : 'sleep';

    return TimerConflictNotice(
      winner: winner,
      stale: stale,
      message:
          'Two active $label timers detected. Keeping the newer session from '
          '${winner.sourceLabel}; confirm to close the earlier one from ${stale.sourceLabel}.',
    );
  }
}
