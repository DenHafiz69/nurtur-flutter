import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nurtur/app.dart';
import 'package:nurtur/data/repositories/album_repository.dart';
import 'package:nurtur/data/repositories/period_repository.dart';
import 'package:nurtur/data/repositories/settings_repository.dart';
import 'package:nurtur/data/repositories/tracking_repository.dart';
import 'package:nurtur/data/services/cloud_backup_service.dart';
import 'package:nurtur/data/services/export_service.dart';
import 'package:nurtur/data/services/local_database_service.dart';
import 'package:nurtur/data/services/partner_sync_service.dart';
import 'package:nurtur/data/services/photo_pipeline_service.dart';
import 'package:nurtur/domain/models/baby_profile.dart';
import 'package:nurtur/domain/models/tracking_events.dart';
import 'package:nurtur/ui/features/album/view_models/album_view_model.dart';
import 'package:nurtur/ui/features/app_state/app_view_model.dart';
import 'package:nurtur/ui/features/sync/view_models/sync_view_model.dart';
import 'package:nurtur/ui/features/tracking/view_models/tracking_view_model.dart';
import 'package:nurtur/ui/features/trends/view_models/trends_view_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  testWidgets(
    'onboarding -> demo mode -> quick log -> history -> trends & settings',
    (tester) async {
      late LocalDatabaseService dbService;
      late AppViewModel appViewModel;
      late TrackingViewModel trackingViewModel;
      late TrendsViewModel trendsViewModel;
      late AlbumViewModel albumViewModel;
      late SyncViewModel syncViewModel;
      late ExportService exportService;
      late Directory tempDir;

      await tester.runAsync(() async {
        tempDir = await Directory.systemTemp.createTemp('nurtur_widget_');
        dbService = LocalDatabaseService(
          factory: databaseFactoryFfi,
          customPath: inMemoryDatabasePath,
        );
        final pipeline = PhotoPipelineService(customPhotoDir: tempDir.path);
        exportService = ExportService(
          databaseService: dbService,
          photoPipelineService: pipeline,
          customExportDir: tempDir.path,
        );
        final settingsRepo = SettingsRepository(databaseService: dbService);
        final trackingRepo = TrackingRepository(databaseService: dbService);
        final periodRepo = PeriodRepository(databaseService: dbService);
        final albumRepo = AlbumRepository(
          databaseService: dbService,
          pipelineService: pipeline,
        );
        appViewModel = AppViewModel(settingsRepository: settingsRepo);
        await appViewModel.initialize();
        trackingViewModel = TrackingViewModel(
          repository: trackingRepo,
          appViewModel: appViewModel,
        );
        trendsViewModel = TrendsViewModel(
          trackingRepository: trackingRepo,
          periodRepository: periodRepo,
          appViewModel: appViewModel,
        );
        albumViewModel = AlbumViewModel(
          albumRepository: albumRepo,
          pipelineService: pipeline,
        );
        syncViewModel = SyncViewModel(
          databaseService: dbService,
          backupService: CloudBackupService(
            databaseService: dbService,
            exportService: exportService,
          ),
          partnerSyncService: PartnerSyncService(databaseService: dbService),
        );
        await trackingViewModel.refreshAll();
        await trendsViewModel.refresh();
        await albumViewModel.refresh();
        await syncViewModel.load();
      });
      addTearDown(() async {
        trackingViewModel.dispose();
        trendsViewModel.dispose();
        albumViewModel.dispose();
        syncViewModel.dispose();
        await tester.runAsync(() async {
          await dbService.close();
          if (tempDir.existsSync()) await tempDir.delete(recursive: true);
        });
      });

      await tester.pumpWidget(
        NurturApp(
          appViewModel: appViewModel,
          trackingViewModel: trackingViewModel,
          trendsViewModel: trendsViewModel,
          albumViewModel: albumViewModel,
          exportService: exportService,
          syncViewModel: syncViewModel,
        ),
      );
      await tester.pumpAndSettle();

      // Starts on Onboarding (/welcome)
      expect(find.text('Welcome to Nurtur'), findsOneWidget);

      // Enter Demo Mode
      await tester.runAsync(appViewModel.startDemoMode);
      await tester.pumpAndSettle();

      // Lands in Home shell with Breastfeed summary card & floating Quick Log FAB
      expect(find.text('Milo'), findsOneWidget);
      expect(find.text('Breastfeed'), findsOneWidget);
      expect(find.byKey(const Key('quick_log_fab')), findsOneWidget);

      // Tap Quick Log FAB to open Quick Log bottom sheet
      await tester.tap(find.byKey(const Key('quick_log_fab')));
      await tester.pumpAndSettle();
      expect(find.text('Quick log'), findsOneWidget);
      expect(find.byKey(const Key('quick_log_left')), findsOneWidget);
      expect(find.byKey(const Key('quick_log_wet')), findsOneWidget);
      expect(find.byKey(const Key('quick_log_sleep')), findsOneWidget);
      expect(find.byKey(const Key('quick_log_manual')), findsOneWidget);

      // Close Quick Log sheet
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // Start sleep -> Quick Log should ONLY show SLEEPING card (no Breastfeed/Diaper)
      await tester.runAsync(trackingViewModel.toggleSleep);
      await tester.pump();
      await tester.tap(find.byKey(const Key('quick_log_fab')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('quick_log_active_sleep_card')), findsOneWidget);
      expect(find.byKey(const Key('quick_log_wake_up_button')), findsOneWidget);
      expect(find.byKey(const Key('quick_log_left')), findsNothing);
      expect(find.byKey(const Key('quick_log_wet')), findsNothing);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.runAsync(trackingViewModel.toggleSleep);
      await tester.pumpAndSettle();

      // Complete a short Nursing session via ViewModel
      await tester.runAsync(() async {
        await trackingViewModel.startFeed(FeedSide.left);
        await trackingViewModel.stopFeed();
      });
      await tester.pumpAndSettle();

      // Toggle Day / Night theme
      await tester.runAsync(appViewModel.toggleDayNight);
      await tester.pumpAndSettle();
      expect(appViewModel.settings.theme, AppThemePreference.night);

      // Navigate to History tab, expand Today, and verify Nursed event is listed
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Every feed, diaper, and sleep.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('history_day_header_Today')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Nursed'), findsOneWidget);

      // Navigate to Settings tab & test Edit baby name -> Cancel (no dispose crash)
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Companion mascot'), findsOneWidget);
      await tester.tap(find.byTooltip('Edit baby name'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Open Source'), 200);
      expect(find.text('Open Source'), findsOneWidget);
    },
  );
}
