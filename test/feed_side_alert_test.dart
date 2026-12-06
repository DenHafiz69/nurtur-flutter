import 'package:flutter_test/flutter_test.dart';
import 'package:nurtur/data/repositories/settings_repository.dart';
import 'package:nurtur/data/repositories/tracking_repository.dart';
import 'package:nurtur/data/services/local_database_service.dart';
import 'package:nurtur/data/services/platform_bridge_service.dart';
import 'package:nurtur/domain/models/tracking_events.dart';
import 'package:nurtur/ui/features/app_state/app_view_model.dart';
import 'package:nurtur/ui/features/tracking/view_models/tracking_view_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _RecordingPlatformBridge extends PlatformBridgeService {
  final List<({DateTime fireAtUtc, int alertMinutes, String sideLabel})>
      scheduledAlerts = [];
  int cancelCount = 0;

  @override
  Future<void> updateLiveTimer({
    required String kind,
    required String title,
    required DateTime startedAtUtc,
    String subtitle = '',
  }) async {}

  @override
  Future<void> clearLiveTimer() async {}

  @override
  Future<void> updateWidgetSnapshot(HomeStatusSummary summary) async {}

  @override
  Future<void> scheduleFeedAlert({
    required DateTime fireAtUtc,
    required int alertMinutes,
    required String sideLabel,
  }) async {
    scheduledAlerts.add((
      fireAtUtc: fireAtUtc,
      alertMinutes: alertMinutes,
      sideLabel: sideLabel,
    ));
  }

  @override
  Future<void> cancelFeedAlert() async {
    cancelCount++;
  }
}

void main() {
  sqfliteFfiInit();

  test(
    'TrackingViewModel schedules, cancels on pause/stop, reschedules on switch & setting change',
    () async {
      final dbService = LocalDatabaseService(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final settingsRepo = SettingsRepository(databaseService: dbService);
      final trackingRepo = TrackingRepository(databaseService: dbService);
      final appViewModel = AppViewModel(settingsRepository: settingsRepo);
      await appViewModel.initialize();
      final bridge = _RecordingPlatformBridge();
      final trackingVm = TrackingViewModel(
        repository: trackingRepo,
        appViewModel: appViewModel,
        platformBridge: bridge,
      );

      addTearDown(() async {
        trackingVm.dispose();
        appViewModel.dispose();
        await dbService.close();
      });

      // 1. Start nursing on Left -> schedules 10 min alert on Left
      await trackingVm.startFeed(FeedSide.left);
      expect(bridge.scheduledAlerts.length, 1);
      expect(bridge.scheduledAlerts.last.sideLabel, 'Left');
      expect(bridge.scheduledAlerts.last.alertMinutes, 10);
      final delta = bridge.scheduledAlerts.last.fireAtUtc
          .difference(DateTime.now().toUtc());
      expect(delta.inMinutes, inInclusiveRange(9, 10));

      // 2. Pause -> cancels alert
      final cancelsBeforePause = bridge.cancelCount;
      await trackingVm.togglePauseFeed();
      expect(bridge.cancelCount, greaterThan(cancelsBeforePause));

      // 3. Resume -> reschedules Left alert
      final scheduledBeforeResume = bridge.scheduledAlerts.length;
      await trackingVm.togglePauseFeed();
      expect(bridge.scheduledAlerts.length, scheduledBeforeResume + 1);
      expect(bridge.scheduledAlerts.last.sideLabel, 'Left');

      // 4. Switch side -> reschedules Right alert
      await trackingVm.switchFeedSide();
      expect(bridge.scheduledAlerts.last.sideLabel, 'Right');
      expect(bridge.scheduledAlerts.last.alertMinutes, 10);

      // 5. Turn alert off in Settings while active -> cancels immediately
      final cancelsBeforeOff = bridge.cancelCount;
      await appViewModel.setFeedAlertMinutes(0);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bridge.cancelCount, greaterThan(cancelsBeforeOff));

      // 6. Set alert to 15 min in Settings while active -> reschedules at 15 min
      await appViewModel.setFeedAlertMinutes(15);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(bridge.scheduledAlerts.last.sideLabel, 'Right');
      expect(bridge.scheduledAlerts.last.alertMinutes, 15);

      // 7. Stop feed -> cancels alert
      final cancelsBeforeStop = bridge.cancelCount;
      await trackingVm.stopFeed();
      expect(bridge.cancelCount, greaterThan(cancelsBeforeStop));
    },
  );
}
