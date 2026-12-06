import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/repositories/album_repository.dart';
import 'data/repositories/period_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/repositories/tracking_repository.dart';
import 'data/services/cloud_backup_service.dart';
import 'data/services/export_service.dart';
import 'data/services/local_database_service.dart';
import 'data/services/partner_sync_service.dart';
import 'data/services/photo_pipeline_service.dart';
import 'data/services/platform_bridge_service.dart';
import 'ui/features/album/view_models/album_view_model.dart';
import 'ui/features/app_state/app_view_model.dart';
import 'ui/features/sync/view_models/sync_view_model.dart';
import 'ui/features/tracking/view_models/tracking_view_model.dart';
import 'ui/features/trends/view_models/trends_view_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final databaseService = LocalDatabaseService();
  final photoPipelineService = PhotoPipelineService();
  final platformBridge = PlatformBridgeService();
  final exportService = ExportService(
    databaseService: databaseService,
    photoPipelineService: photoPipelineService,
  );
  final backupService = CloudBackupService(
    databaseService: databaseService,
    exportService: exportService,
  );
  final partnerSyncService = PartnerSyncService(
    databaseService: databaseService,
  );

  final settingsRepository = SettingsRepository(
    databaseService: databaseService,
  );
  final trackingRepository = TrackingRepository(
    databaseService: databaseService,
  );
  final periodRepository = PeriodRepository(
    databaseService: databaseService,
  );
  final albumRepository = AlbumRepository(
    databaseService: databaseService,
    pipelineService: photoPipelineService,
  );

  // Purge soft-deleted photos older than 30 days on startup
  await albumRepository.purgeExpiredDeletedPhotos();

  final appViewModel = AppViewModel(settingsRepository: settingsRepository);
  await appViewModel.initialize();

  final trackingViewModel = TrackingViewModel(
    repository: trackingRepository,
    appViewModel: appViewModel,
    platformBridge: platformBridge,
  );
  final trendsViewModel = TrendsViewModel(
    trackingRepository: trackingRepository,
    periodRepository: periodRepository,
    appViewModel: appViewModel,
  );
  final albumViewModel = AlbumViewModel(
    albumRepository: albumRepository,
    pipelineService: photoPipelineService,
  );
  final syncViewModel = SyncViewModel(
    databaseService: databaseService,
    backupService: backupService,
    partnerSyncService: partnerSyncService,
  );

  await trackingViewModel.refreshAll();
  await trendsViewModel.refresh();
  await albumViewModel.refresh();
  await syncViewModel.load();

  runApp(
    NurturApp(
      appViewModel: appViewModel,
      trackingViewModel: trackingViewModel,
      trendsViewModel: trendsViewModel,
      albumViewModel: albumViewModel,
      exportService: exportService,
      syncViewModel: syncViewModel,
    ),
  );
}
