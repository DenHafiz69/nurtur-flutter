import 'package:flutter_test/flutter_test.dart';
import 'package:nurtur/data/repositories/tracking_repository.dart';
import 'package:nurtur/data/services/local_database_service.dart';
import 'package:nurtur/domain/models/baby_profile.dart';
import 'package:nurtur/domain/models/tracking_events.dart';
import 'package:nurtur/domain/utils/tracking_formatters.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late LocalDatabaseService dbService;
  late DateTime fakeNow;
  late TrackingRepository repo;

  setUp(() async {
    fakeNow = DateTime.utc(2026, 12, 6, 8, 0, 0);
    dbService = LocalDatabaseService(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    repo = TrackingRepository(
      databaseService: dbService,
      clock: () => fakeNow,
    );
  });

  tearDown(() async {
    await dbService.close();
  });

  test('nursing state machine enforces single active feed & segment splits',
      () async {
    final started = await repo.startFeed(FeedSide.left);
    expect(started.isActive, isTrue);
    expect(started.activeSide, FeedSide.left);

    // Reject second concurrent active feed
    await expectLater(
      repo.startFeed(FeedSide.right),
      throwsA(isA<TrackingValidationException>()),
    );

    // Reject switching to same side
    await expectLater(
      repo.switchFeedSide(FeedSide.left),
      throwsA(isA<TrackingValidationException>()),
    );

    // Advance 5 min and switch to Right
    fakeNow = fakeNow.add(const Duration(minutes: 5));
    final switched = await repo.switchFeedSide(FeedSide.right);
    expect(switched.activeSide, FeedSide.right);
    expect(switched.segments.length, 2);

    // Advance 3 min and pause
    fakeNow = fakeNow.add(const Duration(minutes: 3));
    final paused = await repo.pauseFeed();
    expect(paused.isActive, isTrue);
    expect(paused.isPaused, isTrue);

    // Advance 2 min paused (should not add duration), resume, advance 2 min, stop
    fakeNow = fakeNow.add(const Duration(minutes: 2));
    await repo.resumeFeed();
    fakeNow = fakeNow.add(const Duration(minutes: 2));
    final stopped = await repo.stopFeed();

    expect(stopped.isActive, isFalse);
    expect(stopped.durationForSide(FeedSide.left), const Duration(minutes: 5));
    expect(stopped.durationForSide(FeedSide.right), const Duration(minutes: 5));
    expect(stopped.totalDuration(), const Duration(minutes: 10));
  });

  test('manual feed edit validates WindowTolerance (+60s)', () async {
    final start = fakeNow.subtract(const Duration(minutes: 15));
    final end = fakeNow.subtract(const Duration(minutes: 5)); // 10m window

    // 11m fits within 10m + 60s tolerance
    final saved = await repo.saveManualOrEditFeed(
      startedAt: start,
      endedAt: end,
      leftMinutes: 6,
      rightMinutes: 5,
      lastSide: FeedSide.right,
    );
    expect(saved.totalDuration(), const Duration(minutes: 11));

    // 12m exceeds 10m + 60s tolerance
    await expectLater(
      repo.saveManualOrEditFeed(
        startedAt: start,
        endedAt: end,
        leftMinutes: 6,
        rightMinutes: 6,
        lastSide: FeedSide.right,
      ),
      throwsA(isA<TrackingValidationException>()),
    );
  });

  test('diaper rapid double-tap within 2s is deduplicated and both counts both',
      () async {
    final first = await repo.logDiaper(kind: DiaperKind.both);
    fakeNow = fakeNow.add(const Duration(seconds: 1));
    final second = await repo.logDiaper(kind: DiaperKind.both);
    expect(second.id, first.id);

    fakeNow = fakeNow.add(const Duration(seconds: 3));
    final third = await repo.logDiaper(kind: DiaperKind.both);
    expect(third.id, isNot(first.id));

    final summary = await repo.getHomeSummary();
    expect(summary.lastWetDiaper?.id, third.id);
    expect(summary.lastDirtyDiaper?.id, third.id);
  });

  test('sleep rejects overlapping sessions and splits day/night proportionally',
      () async {
    final s1Start = DateTime.utc(2026, 12, 6, 4, 0);
    final s1End = DateTime.utc(2026, 12, 6, 6, 0);
    await repo.saveManualOrEditSleep(startedAt: s1Start, endedAt: s1End);

    // Overlapping sleep should fail
    await expectLater(
      repo.saveManualOrEditSleep(
        startedAt: DateTime.utc(2026, 12, 6, 5, 30),
        endedAt: DateTime.utc(2026, 12, 6, 7, 0),
      ),
      throwsA(isA<TrackingValidationException>()),
    );

    // Day/night split across 19:00..07:00 boundary: 06:00..08:00 = 1h night + 1h day
    final split = TrackingFormatters.splitSleepDayNight(
      startLocal: DateTime(2026, 12, 6, 6, 0),
      endLocal: DateTime(2026, 12, 6, 8, 0),
      nightStart: '19:00',
      nightEnd: '07:00',
    );
    expect(split.night, const Duration(hours: 1));
    expect(split.day, const Duration(hours: 1));
  });

  test('soft delete and restore work cleanly alongside volume/growth formatting',
      () async {
    final bottle = await repo.logBottle(
      milkType: MilkType.formula,
      amountMl: 120,
    );
    expect(
      TrackingFormatters.formatVolume(bottle.amountMl, VolumeUnit.oz),
      '4.1 oz',
    );
    expect(
      TrackingFormatters.formatWeight(5000, GrowthUnit.metric),
      '5.00 kg',
    );

    await repo.softDelete(EventKind.bottle, bottle.id);
    expect(await repo.getTimelinePage(kindFilter: EventKind.bottle), isEmpty);

    await repo.restoreDeleted(EventKind.bottle, bottle.id);
    final restored = await repo.getTimelinePage(kindFilter: EventKind.bottle);
    expect(restored.length, 1);
    expect(restored.first.id, bottle.id);
  });

  test('enforces mutual exclusion between active sleep and active nursing',
      () async {
    await repo.startSleep();
    await expectLater(
      repo.startFeed(FeedSide.left),
      throwsA(isA<TrackingValidationException>()),
    );
    fakeNow = fakeNow.add(const Duration(minutes: 10));
    await repo.stopSleep();

    await repo.startFeed(FeedSide.left);
    await expectLater(
      repo.startSleep(),
      throwsA(isA<TrackingValidationException>()),
    );
    await repo.stopFeed();
  });
}
