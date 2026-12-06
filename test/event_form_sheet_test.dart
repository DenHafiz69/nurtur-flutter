import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nurtur/data/repositories/settings_repository.dart';
import 'package:nurtur/data/repositories/tracking_repository.dart';
import 'package:nurtur/data/services/local_database_service.dart';
import 'package:nurtur/domain/models/tracking_events.dart';
import 'package:nurtur/ui/core/theme/nurtur_theme.dart';
import 'package:nurtur/ui/features/app_state/app_view_model.dart';
import 'package:nurtur/ui/features/quick_log/views/event_form_sheet.dart';
import 'package:nurtur/ui/features/tracking/view_models/tracking_view_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  testWidgets(
    'EventFormSheet adjusts feed end time to match Left + Right minutes',
    (tester) async {
      late LocalDatabaseService dbService;
      late AppViewModel appViewModel;
      late TrackingViewModel trackingViewModel;
      late FeedRecord savedFeed;

      final startLocal = DateTime(2026, 12, 6, 16, 0);
      final mismatchedEndLocal = DateTime(2026, 12, 6, 16, 17);

      await tester.runAsync(() async {
        dbService = LocalDatabaseService(
          factory: databaseFactoryFfi,
          customPath: inMemoryDatabasePath,
        );
        final settingsRepo = SettingsRepository(databaseService: dbService);
        final trackingRepo = TrackingRepository(databaseService: dbService);
        appViewModel = AppViewModel(settingsRepository: settingsRepo);
        await appViewModel.initialize();
        trackingViewModel = TrackingViewModel(
          repository: trackingRepo,
          appViewModel: appViewModel,
        );
        savedFeed = await trackingRepo.saveManualOrEditFeed(
          startedAt: startLocal,
          endedAt: mismatchedEndLocal,
          leftMinutes: 5,
          rightMinutes: 0,
          lastSide: FeedSide.left,
        );
        await trackingViewModel.refreshAll();
      });

      addTearDown(() async {
        trackingViewModel.dispose();
        appViewModel.dispose();
        await tester.runAsync(dbService.close);
      });

      await tester.pumpWidget(
        MaterialApp(
          theme: NurturTheme.light(),
          home: Scaffold(
            body: EventFormSheet(
              kind: EventKind.feed,
              trackingViewModel: trackingViewModel,
              appViewModel: appViewModel,
              editing: TimelineEvent(
                kind: EventKind.feed,
                id: savedFeed.id,
                timestamp: savedFeed.startedAt,
                feed: savedFeed,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Opening with 16:00 -> 16:17 and 5m left adjusts Ended to 16:05
      expect(
        find.descendant(
          of: find.byKey(const Key('event_form_ended_row')),
          matching: find.text('2026-12-06 16:05'),
        ),
        findsOneWidget,
      );

      // Editing Left=8 and Right=4 adjusts Ended to 16:12
      await tester.enterText(
        find.byKey(const Key('feed_left_minutes_field')),
        '8',
      );
      await tester.enterText(
        find.byKey(const Key('feed_right_minutes_field')),
        '4',
      );
      await tester.pump();

      expect(
        find.descendant(
          of: find.byKey(const Key('event_form_ended_row')),
          matching: find.text('2026-12-06 16:12'),
        ),
        findsOneWidget,
      );

      // Saving persists the adjusted end time (16:12)
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('event_form_save_button')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      final updated = trackingViewModel.historyEvents
          .firstWhere((e) => e.kind == EventKind.feed && e.id == savedFeed.id)
          .feed!;
      expect(updated.endedAt!.toLocal(), DateTime(2026, 12, 6, 16, 12));
      expect(updated.durationForSide(FeedSide.left).inMinutes, 8);
      expect(updated.durationForSide(FeedSide.right).inMinutes, 4);
    },
  );
}
