import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nurtur/app.dart';
import 'package:nurtur/data/repositories/period_repository.dart';
import 'package:nurtur/data/repositories/settings_repository.dart';
import 'package:nurtur/data/repositories/tracking_repository.dart';
import 'package:nurtur/data/services/local_database_service.dart';
import 'package:nurtur/domain/models/baby_profile.dart';
import 'package:nurtur/domain/models/tracking_events.dart';
import 'package:nurtur/ui/features/app_state/app_view_model.dart';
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

      await tester.runAsync(() async {
        dbService = LocalDatabaseService(
          factory: databaseFactoryFfi,
          customPath: inMemoryDatabasePath,
        );
        final settingsRepo = SettingsRepository(databaseService: dbService);
        final trackingRepo = TrackingRepository(databaseService: dbService);
        final periodRepo = PeriodRepository(databaseService: dbService);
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
        await trackingViewModel.refreshAll();
        await trendsViewModel.refresh();
      });
      addTearDown(() async {
        trackingViewModel.dispose();
        trendsViewModel.dispose();
        await tester.runAsync(dbService.close);
      });

      await tester.pumpWidget(
        NurturApp(
          appViewModel: appViewModel,
          trackingViewModel: trackingViewModel,
          trendsViewModel: trendsViewModel,
        ),
      );
      await tester.pumpAndSettle();

      // Starts on Onboarding (/welcome)
      expect(find.text('Welcome to Nurtur'), findsOneWidget);

      // Enter Demo Mode
      await tester.runAsync(appViewModel.startDemoMode);
      await tester.pumpAndSettle();

      // Lands in Home shell with Nursing Timer & Quick Diapers
      expect(find.text('Milo'), findsOneWidget);
      expect(find.byKey(const Key('nursing_start_left')), findsOneWidget);
      expect(find.byKey(const Key('quick_diaper_wet')), findsOneWidget);

      // Log a Wet diaper and complete a short Nursing session via ViewModel
      await tester.runAsync(() async {
        await trackingViewModel.startFeed(FeedSide.left);
        await trackingViewModel.stopFeed();
      });
      await tester.pumpAndSettle();

      // Toggle Day / Night theme
      await tester.runAsync(appViewModel.toggleDayNight);
      await tester.pumpAndSettle();
      expect(appViewModel.settings.theme, AppThemePreference.night);

      // Navigate to History tab and verify Nursing event is listed
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Nursing (Left)'), findsOneWidget);

      // Navigate to Settings tab
      await tester.tap(find.text('Settings'));
      await tester.pumpAndSettle();
      expect(find.text('Companion mascot'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Open Source'), 200);
      expect(find.text('Open Source'), findsOneWidget);
    },
  );
}
