import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nurtur/data/repositories/settings_repository.dart';
import 'package:nurtur/data/repositories/tracking_repository.dart';
import 'package:nurtur/data/services/cloud_backup_service.dart';
import 'package:nurtur/data/services/export_service.dart';
import 'package:nurtur/data/services/local_database_service.dart';
import 'package:nurtur/data/services/partner_sync_service.dart';
import 'package:nurtur/data/services/photo_pipeline_service.dart';
import 'package:nurtur/domain/models/baby_profile.dart';
import 'package:nurtur/domain/models/sync_models.dart';
import 'package:nurtur/domain/models/tracking_events.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('makes ZERO network requests when backup & partner sync are disabled',
      () async {
    var networkCalls = 0;
    final spyClient = MockClient((request) async {
      networkCalls++;
      return http.Response('{}', 200);
    });

    final db = LocalDatabaseService(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    addTearDown(db.close);

    final tempDir = await Directory.systemTemp.createTemp('nurtur_p5_offline_');
    addTearDown(() async {
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    });

    final pipeline = PhotoPipelineService(customPhotoDir: tempDir.path);
    final exportService = ExportService(
      databaseService: db,
      photoPipelineService: pipeline,
      customExportDir: tempDir.path,
    );
    final backupService = CloudBackupService(
      databaseService: db,
      exportService: exportService,
      httpClient: spyClient,
    );
    final syncService = PartnerSyncService(
      databaseService: db,
      httpClient: spyClient,
    );

    const disabledConfig = SyncConfig(
      backupEnabled: false,
      partnerSyncEnabled: false,
      serverUrl: 'https://nurtur.example.com',
      pairingCode: 'NURTUR-ABCD-EFGH',
    );

    final backupPushed = await backupService.pushBackupIfEnabled(disabledConfig);
    final syncResult = await syncService.syncPendingOutbox(disabledConfig);

    expect(backupPushed, isFalse);
    expect(syncResult.networkAttempted, isFalse);
    expect(networkCalls, 0);
  });

  test('round-trips full local backup and restore into a fresh SQLite DB',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('nurtur_p5_restore_');
    addTearDown(() async {
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    });

    // Source DB
    final srcDb = LocalDatabaseService(
      factory: databaseFactoryFfi,
      customPath: '${tempDir.path}/src.db',
    );
    addTearDown(srcDb.close);

    final srcSettings = SettingsRepository(databaseService: srcDb);
    final srcTracking = TrackingRepository(databaseService: srcDb);
    await srcSettings.saveOnboardingProfile(
      const BabyProfile(
        name: 'Milo',
        birthDate: '2026-09-01',
        gender: BabyGender.boy,
        mascot: MascotKind.miko,
      ),
    );
    await srcTracking.logDiaper(kind: DiaperKind.wet, notes: 'morning');
    await srcTracking.logBottle(milkType: MilkType.breastMilk, amountMl: 90);

    final pipeline = PhotoPipelineService(customPhotoDir: tempDir.path);
    final srcBackup = CloudBackupService(
      databaseService: srcDb,
      exportService: ExportService(
        databaseService: srcDb,
        photoPipelineService: pipeline,
        customExportDir: tempDir.path,
      ),
    );
    final backupFile = await srcBackup.createLocalBackupFile();
    final jsonContent = await backupFile.readAsString();

    // Fresh target DB
    final dstDb = LocalDatabaseService(
      factory: databaseFactoryFfi,
      customPath: '${tempDir.path}/dst.db',
    );
    addTearDown(dstDb.close);

    final dstBackup = CloudBackupService(
      databaseService: dstDb,
      exportService: ExportService(
        databaseService: dstDb,
        photoPipelineService: pipeline,
        customExportDir: tempDir.path,
      ),
    );
    final restoredCount = await dstBackup.restoreFromJsonString(jsonContent);
    expect(restoredCount, greaterThan(0));

    final dstSettings = await SettingsRepository(
      databaseService: dstDb,
    ).loadSettings();
    expect(dstSettings.profile?.name, 'Milo');
    expect(dstSettings.profile?.mascot, MascotKind.miko);

    final dstTimeline = await TrackingRepository(
      databaseService: dstDb,
    ).getTimelinePage();
    expect(dstTimeline.length, 2);
  });

  test('outbox deduplicates client UUIDs, syncs when enabled, & resolves timer conflicts',
      () async {
    var requests = 0;
    final mockClient = MockClient((req) async {
      requests++;
      return http.Response('{"ok":true}', 200);
    });

    final db = LocalDatabaseService(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    addTearDown(db.close);

    final sync = PartnerSyncService(
      databaseService: db,
      httpClient: mockClient,
    );

    // Enqueue same clientUuid twice -> stored once (idempotent)
    await sync.enqueueMutation(
      entityKind: 'diapers',
      entityId: 1,
      operation: 'upsert',
      payload: const {'type': 'wet'},
      clientUuid: 'uuid-1234',
    );
    await sync.enqueueMutation(
      entityKind: 'diapers',
      entityId: 1,
      operation: 'upsert',
      payload: const {'type': 'wet'},
      clientUuid: 'uuid-1234',
    );
    expect((await sync.listPendingOutbox()).length, 1);

    final result = await sync.syncPendingOutbox(
      const SyncConfig(
        partnerSyncEnabled: true,
        serverUrl: 'https://nurtur.example.com',
        pairingCode: 'NURTUR-1234-5678',
      ),
    );
    expect(result.networkAttempted, isTrue);
    expect(result.pushedCount, 1);
    expect(requests, 1);
    expect(await sync.listPendingOutbox(), isEmpty);

    // Single-active timer conflict prefers latest started_at
    final conflict = PartnerSyncService.resolveActiveTimerConflict(
      localActive: ActiveTimerSnapshot(
        id: 1,
        kind: 'feed',
        startedAt: DateTime.utc(2026, 12, 6, 3, 0),
        sourceLabel: 'This device',
      ),
      remoteActive: ActiveTimerSnapshot(
        id: 2,
        kind: 'feed',
        startedAt: DateTime.utc(2026, 12, 6, 3, 5),
        sourceLabel: 'Partner device',
      ),
    );
    expect(conflict, isNotNull);
    expect(conflict!.winner.sourceLabel, 'Partner device');
    expect(conflict.stale.sourceLabel, 'This device');
  });
}
