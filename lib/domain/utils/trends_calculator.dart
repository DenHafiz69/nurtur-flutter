import '../../data/repositories/period_repository.dart';
import '../models/tracking_events.dart';
import '../models/trends_models.dart';
import 'tracking_formatters.dart';

/// Pure analytics calculations for Trends (Baby's View & Mother's View).
abstract final class TrendsCalculator {
  static BabyTrendsSnapshot computeBabyTrends({
    required TrendsRange range,
    required DateTime nowLocal,
    required String nightStart,
    required String nightEnd,
    required String? babyBirthDate,
    required List<FeedRecord> feeds,
    required List<SleepRecord> sleeps,
    required List<DiaperRecord> diapers,
    required List<BottleRecord> bottles,
    required List<PumpRecord> pumps,
    required List<SolidRecord> solids,
    required List<GrowthRecord> growthRecords,
  }) {
    final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final days = List<DateTime>.generate(
      range.days,
      (i) => today.subtract(Duration(days: range.days - 1 - i)),
    );

    final nowUtc = nowLocal.toUtc();
    final dailySleep = <DailySleepBucket>[];
    final patternDays = <Pattern24hDay>[];
    final dailyFeeding = <DailyFeedingBucket>[];
    final dailyDiapers = <DailyDiaperBucket>[];

    var totalNight = Duration.zero;
    var totalDay = Duration.zero;
    var longestNightStretch = Duration.zero;

    for (final sleep in sleeps) {
      final sLocal = sleep.startedAt.toLocal();
      final eLocal = (sleep.endedAt ?? nowUtc).toLocal();
      final split = TrackingFormatters.splitSleepDayNight(
        startLocal: sLocal,
        endLocal: eLocal,
        nightStart: nightStart,
        nightEnd: nightEnd,
      );
      if (split.night > longestNightStretch) {
        longestNightStretch = split.night;
      }
    }

    // Wake windows between consecutive ended sleeps in range
    final completedSleeps = sleeps.where((s) => s.endedAt != null).toList()
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
    var totalWakeSeconds = 0;
    var wakeCount = 0;
    for (var i = 1; i < completedSleeps.length; i++) {
      final prevEnd = completedSleeps[i - 1].endedAt!;
      final nextStart = completedSleeps[i].startedAt;
      final wake = nextStart.difference(prevEnd);
      if (!wake.isNegative && wake.inHours < 16) {
        totalWakeSeconds += wake.inSeconds;
        wakeCount++;
      }
    }
    final avgWakeWindow = wakeCount == 0
        ? Duration.zero
        : Duration(seconds: totalWakeSeconds ~/ wakeCount);

    var leftNursingSec = 0;
    var rightNursingSec = 0;

    for (final day in days) {
      final dayEnd = day.add(const Duration(days: 1));

      // Sleep split + 24h blocks
      var dayNightDur = Duration.zero;
      var dayNapDur = Duration.zero;
      final sleepBlocks = <PatternSleepBlock>[];

      for (final s in sleeps) {
        final sLocal = s.startedAt.toLocal();
        final eLocal = (s.endedAt ?? nowUtc).toLocal();
        if (!eLocal.isAfter(day) || !sLocal.isBefore(dayEnd)) continue;
        final cStart = sLocal.isBefore(day) ? day : sLocal;
        final cEnd = eLocal.isAfter(dayEnd) ? dayEnd : eLocal;
        final split = TrackingFormatters.splitSleepDayNight(
          startLocal: cStart,
          endLocal: cEnd,
          nightStart: nightStart,
          nightEnd: nightEnd,
        );
        dayNightDur += split.night;
        dayNapDur += split.day;

        final startMin = cStart.difference(day).inMinutes.clamp(0, 1440);
        final endMin = cEnd.difference(day).inMinutes.clamp(0, 1440);
        if (endMin > startMin) {
          sleepBlocks.add(
            PatternSleepBlock(
              startMinute: startMin,
              endMinute: endMin,
              isNight: split.night >= split.day,
            ),
          );
        }
      }

      totalNight += dayNightDur;
      totalDay += dayNapDur;
      dailySleep.add(
        DailySleepBucket(dayLocal: day, night: dayNightDur, day: dayNapDur),
      );

      // Feeds & bottles for 24h dots & daily totals
      final feedDots = <int>[];
      var nursingMins = 0;
      for (final f in feeds) {
        final fLocal = f.startedAt.toLocal();
        if (!fLocal.isBefore(day) && fLocal.isBefore(dayEnd)) {
          feedDots.add(fLocal.hour * 60 + fLocal.minute);
          final l = f.durationForSide(FeedSide.left, nowUtc);
          final r = f.durationForSide(FeedSide.right, nowUtc);
          leftNursingSec += l.inSeconds;
          rightNursingSec += r.inSeconds;
          nursingMins += (l + r).inMinutes;
        }
      }

      var bmMl = 0;
      var formulaMl = 0;
      for (final b in bottles) {
        final bLocal = b.loggedAt.toLocal();
        if (!bLocal.isBefore(day) && bLocal.isBefore(dayEnd)) {
          feedDots.add(bLocal.hour * 60 + bLocal.minute);
          if (b.milkType == MilkType.breastMilk) {
            bmMl += b.amountMl;
          } else {
            formulaMl += b.amountMl;
          }
        }
      }

      var pumpMl = 0;
      for (final p in pumps) {
        final pLocal = p.loggedAt.toLocal();
        if (!pLocal.isBefore(day) && pLocal.isBefore(dayEnd)) {
          pumpMl += p.amountMl;
        }
      }

      dailyFeeding.add(
        DailyFeedingBucket(
          dayLocal: day,
          nursingMinutes: nursingMins,
          breastMilkMl: bmMl,
          formulaMl: formulaMl,
          pumpMl: pumpMl,
        ),
      );

      patternDays.add(
        Pattern24hDay(
          dayLocal: day,
          sleepBlocks: sleepBlocks,
          feedMinutes: feedDots,
        ),
      );

      // Diapers
      var wet = 0;
      var dirty = 0;
      var both = 0;
      for (final d in diapers) {
        final dLocal = d.loggedAt.toLocal();
        if (!dLocal.isBefore(day) && dLocal.isBefore(dayEnd)) {
          switch (d.kind) {
            case DiaperKind.wet:
              wet++;
            case DiaperKind.dirty:
              dirty++;
            case DiaperKind.both:
              both++;
          }
        }
      }
      dailyDiapers.add(
        DailyDiaperBucket(
          dayLocal: day,
          wetCount: wet,
          dirtyCount: dirty,
          bothCount: both,
        ),
      );
    }

    // Solids summary
    final recentFoods = <String>[];
    final flagged = <String>[];
    for (final s in solids) {
      if (!recentFoods.contains(s.food) && recentFoods.length < 8) {
        recentFoods.add(s.food);
      }
      if (s.reaction == SolidReaction.mild ||
          s.reaction == SolidReaction.allergic) {
        flagged.add('${s.food} (${s.reaction.label})');
      }
    }

    // Growth points mapped to baby's age in months
    final birth = babyBirthDate != null ? DateTime.tryParse(babyBirthDate) : null;
    final weightPoints = <GrowthPlotPoint>[];
    final heightPoints = <GrowthPlotPoint>[];
    final headPoints = <GrowthPlotPoint>[];

    if (birth != null) {
      final sortedGrowth = [...growthRecords]
        ..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
      for (final g in sortedGrowth) {
        final ageDays = g.loggedAt.toLocal().difference(birth).inDays;
        final ageMonths = (ageDays / 30.4375).clamp(0.0, 60.0);
        if (g.weightG > 0) {
          weightPoints.add(
            GrowthPlotPoint(
              ageMonths: ageMonths,
              valueMetric: g.weightG / 1000.0,
              loggedAt: g.loggedAt,
            ),
          );
        }
        if (g.heightMm > 0) {
          heightPoints.add(
            GrowthPlotPoint(
              ageMonths: ageMonths,
              valueMetric: g.heightMm / 10.0,
              loggedAt: g.loggedAt,
            ),
          );
        }
        if (g.headMm > 0) {
          headPoints.add(
            GrowthPlotPoint(
              ageMonths: ageMonths,
              valueMetric: g.headMm / 10.0,
              loggedAt: g.loggedAt,
            ),
          );
        }
      }
    }

    final totalAllSleep = totalNight + totalDay;
    return BabyTrendsSnapshot(
      range: range,
      dailySleep: dailySleep,
      avgSleepPerDay: Duration(seconds: totalAllSleep.inSeconds ~/ range.days),
      avgNightSleepPerDay:
          Duration(seconds: totalNight.inSeconds ~/ range.days),
      avgDaySleepPerDay: Duration(seconds: totalDay.inSeconds ~/ range.days),
      longestNightStretch: longestNightStretch,
      avgWakeWindow: avgWakeWindow,
      patternDays: patternDays,
      dailyFeeding: dailyFeeding,
      leftNursingSeconds: leftNursingSec,
      rightNursingSeconds: rightNursingSec,
      dailyDiapers: dailyDiapers,
      solidsSummary: SolidsSummary(
        totalEntries: solids.length,
        recentFoods: recentFoods,
        flaggedReactions: flagged,
      ),
      weightPoints: weightPoints,
      heightPoints: heightPoints,
      headPoints: headPoints,
    );
  }

  /// Computes cycle averages, current cycle day, predicted next period,
  /// estimated ovulation (~14 days before next period), and fertile window.
  static CycleSummary computeCycleSummary(
    List<PeriodRecord> periods,
    DateTime todayLocal,
  ) {
    final today = DateTime(todayLocal.year, todayLocal.month, todayLocal.day);
    final sorted = [...periods]
      ..sort((a, b) => a.startDate.compareTo(b.startDate));

    PeriodRecord? active;
    for (final p in sorted.reversed) {
      if (p.isActive) {
        active = p;
        break;
      }
    }

    // Average period length (fallback 5 days)
    final completedLengths = <int>[];
    for (final p in sorted) {
      if (!p.isActive) {
        final s = PeriodRepository.parseYmd(p.startDate);
        final e = PeriodRepository.parseYmd(p.endDate);
        if (s != null && e != null) {
          completedLengths.add(e.difference(s).inDays + 1);
        }
      }
    }
    final avgPeriodLen = completedLengths.isEmpty
        ? 5
        : (completedLengths.reduce((a, b) => a + b) / completedLengths.length)
            .round()
            .clamp(1, 14);

    // Average cycle length from start-to-start intervals (fallback 28 days when < 2 cycles)
    final cycleIntervals = <int>[];
    for (var i = 1; i < sorted.length; i++) {
      final prev = PeriodRepository.parseYmd(sorted[i - 1].startDate);
      final curr = PeriodRepository.parseYmd(sorted[i].startDate);
      if (prev != null && curr != null) {
        final diff = curr.difference(prev).inDays;
        if (diff >= 15 && diff <= 90) {
          cycleIntervals.add(diff);
        }
      }
    }
    final avgCycleLen = cycleIntervals.length < 2
        ? 28
        : (cycleIntervals.reduce((a, b) => a + b) / cycleIntervals.length)
            .round();

    int? currentCycleDay;
    DateTime? predictedStart;
    DateTime? predictedEnd;
    DateTime? ovulation;
    DateTime? fertileStart;
    DateTime? fertileEnd;

    if (sorted.isNotEmpty) {
      final latestStart = PeriodRepository.parseYmd(sorted.last.startDate)!;
      final diffFromLatest = today.difference(latestStart).inDays;
      if (diffFromLatest >= 0) {
        currentCycleDay = diffFromLatest + 1;
      }
      predictedStart = latestStart.add(Duration(days: avgCycleLen));
      predictedEnd = predictedStart.add(Duration(days: avgPeriodLen - 1));
      ovulation = predictedStart.subtract(const Duration(days: 14));
      fertileStart = ovulation.subtract(const Duration(days: 5));
      fertileEnd = ovulation;
    }

    return CycleSummary(
      periods: sorted.reversed.toList(),
      activePeriod: active,
      currentCycleDay: currentCycleDay,
      averageCycleLengthDays: avgCycleLen,
      averagePeriodLengthDays: avgPeriodLen,
      predictedNextStart: predictedStart,
      predictedNextEnd: predictedEnd,
      estimatedOvulation: ovulation,
      fertileStart: fertileStart,
      fertileEnd: fertileEnd,
    );
  }

  static CycleDayKind classifyCalendarDay(
    DateTime dayLocal,
    CycleSummary summary,
    DateTime todayLocal,
  ) {
    final day = DateTime(dayLocal.year, dayLocal.month, dayLocal.day);
    final today = DateTime(todayLocal.year, todayLocal.month, todayLocal.day);

    for (final p in summary.periods) {
      final s = PeriodRepository.parseYmd(p.startDate);
      if (s == null) continue;
      final e = p.isActive ? today : PeriodRepository.parseYmd(p.endDate);
      if (e == null) continue;
      if (!day.isBefore(s) && !day.isAfter(e)) {
        return CycleDayKind.loggedPeriod;
      }
    }

    if (summary.predictedNextStart != null && summary.predictedNextEnd != null) {
      if (!day.isBefore(summary.predictedNextStart!) &&
          !day.isAfter(summary.predictedNextEnd!)) {
        return CycleDayKind.predictedPeriod;
      }
    }

    if (summary.estimatedOvulation != null &&
        day == summary.estimatedOvulation) {
      return CycleDayKind.ovulation;
    }

    if (summary.fertileStart != null && summary.fertileEnd != null) {
      if (!day.isBefore(summary.fertileStart!) &&
          !day.isAfter(summary.fertileEnd!)) {
        return CycleDayKind.fertileWindow;
      }
    }

    return CycleDayKind.none;
  }

  static Set<String> expandPeriodDates(
    List<PeriodRecord> periods,
    DateTime todayLocal,
  ) {
    final today = DateTime(todayLocal.year, todayLocal.month, todayLocal.day);
    final result = <String>{};
    for (final p in periods) {
      final s = PeriodRepository.parseYmd(p.startDate);
      if (s == null) continue;
      final e = p.isActive ? today : PeriodRepository.parseYmd(p.endDate);
      if (e == null) continue;
      var cursor = s;
      while (!cursor.isAfter(e)) {
        result.add(PeriodRepository.formatYmd(cursor));
        cursor = cursor.add(const Duration(days: 1));
      }
    }
    return result;
  }
}
