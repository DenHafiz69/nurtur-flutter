import 'package:flutter_test/flutter_test.dart';
import 'package:nurtur/data/repositories/period_repository.dart';
import 'package:nurtur/data/services/local_database_service.dart';
import 'package:nurtur/domain/data/who_growth_standards.dart';
import 'package:nurtur/domain/models/baby_profile.dart';
import 'package:nurtur/domain/models/tracking_events.dart';
import 'package:nurtur/domain/models/trends_models.dart';
import 'package:nurtur/domain/utils/trends_calculator.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('WHO growth standards interpolate accurately and compute percentiles', () {
    final boyAt6m = WhoGrowthStandards.interpolate(
      BabyGender.boy,
      GrowthMetric.weight,
      6.0,
    );
    expect(boyAt6m.p50, closeTo(7.9, 0.01));

    final p50Estimate = WhoGrowthStandards.estimatePercentile(
      gender: BabyGender.boy,
      metric: GrowthMetric.weight,
      ageMonths: 6.0,
      valueMetric: 7.9,
    );
    expect(p50Estimate, closeTo(50.0, 0.5));
    expect(WhoGrowthStandards.formatPercentileLabel(p50Estimate), 'P50');

    final girlHeight = WhoGrowthStandards.interpolate(
      BabyGender.girl,
      GrowthMetric.height,
      1.5,
    );
    expect(girlHeight.p50, closeTo(55.4, 0.2));
  });

  group('PeriodRepository & CycleSummary', () {
    late LocalDatabaseService dbService;
    late PeriodRepository repo;
    final fixedToday = DateTime(2026, 12, 6);

    setUp(() async {
      dbService = LocalDatabaseService(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      repo = PeriodRepository(
        databaseService: dbService,
        localClock: () => fixedToday,
      );
    });

    tearDown(() async {
      await dbService.close();
    });

    test('enforces non-overlap, max 60 days, and single active period',
        () async {
      await repo.saveManualOrEditPeriod(
        startDate: '2026-10-01',
        endDate: '2026-10-05',
      );

      // Overlapping period rejected
      await expectLater(
        repo.saveManualOrEditPeriod(
          startDate: '2026-10-04',
          endDate: '2026-10-08',
        ),
        throwsA(isA<TrackingValidationException>()),
      );

      // > 60 days rejected
      await expectLater(
        repo.saveManualOrEditPeriod(
          startDate: '2026-07-01',
          endDate: '2026-09-10',
        ),
        throwsA(isA<TrackingValidationException>()),
      );

      // Start active period today and reject second active
      final active = await repo.startPeriodToday();
      expect(active.isActive, isTrue);
      await expectLater(
        repo.startPeriodToday(),
        throwsA(isA<TrackingValidationException>()),
      );
    });

    test('computes cycle predictions, ovulation, and fertile window', () async {
      await repo.saveManualOrEditPeriod(
        startDate: '2026-09-01',
        endDate: '2026-09-05',
      );
      await repo.saveManualOrEditPeriod(
        startDate: '2026-10-01',
        endDate: '2026-10-05',
      );
      await repo.saveManualOrEditPeriod(
        startDate: '2026-10-31',
        endDate: '2026-11-04',
      );

      final periods = await repo.listPeriods();
      final summary = TrendsCalculator.computeCycleSummary(periods, fixedToday);
      expect(summary.averageCycleLengthDays, 30);
      expect(summary.averagePeriodLengthDays, 5);
      expect(summary.predictedNextStart, DateTime(2026, 11, 30));
      expect(summary.estimatedOvulation, DateTime(2026, 11, 16));
      expect(summary.fertileStart, DateTime(2026, 11, 11));

      expect(
        TrendsCalculator.classifyCalendarDay(
          DateTime(2026, 10, 3),
          summary,
          fixedToday,
        ),
        CycleDayKind.loggedPeriod,
      );
      expect(
        TrendsCalculator.classifyCalendarDay(
          DateTime(2026, 11, 16),
          summary,
          fixedToday,
        ),
        CycleDayKind.ovulation,
      );
      expect(
        TrendsCalculator.classifyCalendarDay(
          DateTime(2026, 11, 13),
          summary,
          fixedToday,
        ),
        CycleDayKind.fertileWindow,
      );
    });
  });
}
