import 'package:flutter/foundation.dart';

@immutable
class SyncConfig {
  const SyncConfig({
    this.backupEnabled = false,
    this.partnerSyncEnabled = false,
    this.serverUrl = '',
    this.pairingCode = '',
    this.lastBackupAt,
    this.lastSyncedAt,
  });

  final bool backupEnabled;
  final bool partnerSyncEnabled;
  final String serverUrl;
  final String pairingCode;
  final DateTime? lastBackupAt;
  final DateTime? lastSyncedAt;

  bool get hasAnyNetworkFeatureEnabled => backupEnabled || partnerSyncEnabled;

  SyncConfig copyWith({
    bool? backupEnabled,
    bool? partnerSyncEnabled,
    String? serverUrl,
    String? pairingCode,
    DateTime? lastBackupAt,
    DateTime? lastSyncedAt,
  }) {
    return SyncConfig(
      backupEnabled: backupEnabled ?? this.backupEnabled,
      partnerSyncEnabled: partnerSyncEnabled ?? this.partnerSyncEnabled,
      serverUrl: serverUrl ?? this.serverUrl,
      pairingCode: pairingCode ?? this.pairingCode,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }
}

@immutable
class SyncOutboxItem {
  const SyncOutboxItem({
    required this.id,
    required this.entityKind,
    required this.entityId,
    required this.operation,
    required this.clientUuid,
    required this.payloadJson,
    required this.updatedAt,
    this.syncedAt,
  });

  final int id;
  final String entityKind;
  final int entityId;
  final String operation; // 'upsert' | 'delete'
  final String clientUuid;
  final String payloadJson;
  final DateTime updatedAt;
  final DateTime? syncedAt;
}

@immutable
class ActiveTimerSnapshot {
  const ActiveTimerSnapshot({
    required this.id,
    required this.kind,
    required this.startedAt,
    required this.sourceLabel,
  });

  final int id;
  final String kind; // 'feed' | 'sleep'
  final DateTime startedAt;
  final String sourceLabel; // 'This device' | 'Partner device'
}

@immutable
class TimerConflictNotice {
  const TimerConflictNotice({
    required this.winner,
    required this.stale,
    required this.message,
  });

  final ActiveTimerSnapshot winner;
  final ActiveTimerSnapshot stale;
  final String message;
}

@immutable
class SyncRunResult {
  const SyncRunResult({
    required this.networkAttempted,
    required this.pushedCount,
    this.errorMessage,
  });

  final bool networkAttempted;
  final int pushedCount;
  final String? errorMessage;
}
