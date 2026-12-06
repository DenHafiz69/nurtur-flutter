import 'package:flutter/foundation.dart';

enum TrendsRange {
  days7(7, '7d'),
  days14(14, '14d'),
  days30(30, '30d');

  const TrendsRange(this.days, this.label);
  final int days;
  final String label;
}

enum TrendsViewMode {
  baby('Baby\'s View'),
  mother('Mother\'s View');

  const TrendsViewMode(this.label);
  final String label;
}

enum GrowthMetric {
  weight('Weight'),
  height('Height'),
  head('Head');

  const GrowthMetric(this.label);
  final String label;
}

@immutable
class PeriodRecord {
  const PeriodRecord({
    required this.id,
    required this.startDate,
    this.endDate = '',
    this.notes = '',
  });

  final int id;
  final String startDate; // Local YYYY-MM-DD
  final String endDate; // Local YYYY-MM-DD or '' when active
  final String notes;

  bool get isActive => endDate.isEmpty;
}

enum CycleDayKind {
  none,
  loggedPeriod,
  predictedPeriod,
  fertileWindow,
  ovulation,
}

@immutable
class CycleSummary {
  const CycleSummary({
    required this.periods,
    required this.averageCycleLengthDays,
    required this.averagePeriodLengthDays,
    this.activePeriod,
    this.currentCycleDay,
    this.predictedNextStart,
    this.predictedNextEnd,
    this.estimatedOvulation,
    this.fertileStart,
    this.fertileEnd,
  });

  final List<PeriodRecord> periods;
  final PeriodRecord? activePeriod;
  final int? currentCycleDay;
  final int averageCycleLengthDays;
  final int averagePeriodLengthDays;
  final DateTime? predictedNextStart;
  final DateTime? predictedNextEnd;
  final DateTime? estimatedOvulation;
  final DateTime? fertileStart;
  final DateTime? fertileEnd;
}

@immutable
class DailySleepBucket {
  const DailySleepBucket({
    required this.dayLocal,
    required this.night,
    required this.day,
  });

  final DateTime dayLocal;
  final Duration night;
  final Duration day;

  Duration get total => night + day;
}

@immutable
class PatternSleepBlock {
  const PatternSleepBlock({
    required this.startMinute,
    required this.endMinute,
    required this.isNight,
  });

  final int startMinute; // 0..1440
  final int endMinute; // 0..1440
  final bool isNight;
}

@immutable
class Pattern24hDay {
  const Pattern24hDay({
    required this.dayLocal,
    required this.sleepBlocks,
    required this.feedMinutes,
  });

  final DateTime dayLocal;
  final List<PatternSleepBlock> sleepBlocks;
  final List<int> feedMinutes; // 0..1440 local clock minutes
}

@immutable
class DailyFeedingBucket {
  const DailyFeedingBucket({
    required this.dayLocal,
    required this.nursingMinutes,
    required this.breastMilkMl,
    required this.formulaMl,
    required this.pumpMl,
  });

  final DateTime dayLocal;
  final int nursingMinutes;
  final int breastMilkMl;
  final int formulaMl;
  final int pumpMl;

  int get totalBottleMl => breastMilkMl + formulaMl;
}

@immutable
class DailyDiaperBucket {
  const DailyDiaperBucket({
    required this.dayLocal,
    required this.wetCount,
    required this.dirtyCount,
    required this.bothCount,
  });

  final DateTime dayLocal;
  final int wetCount;
  final int dirtyCount;
  final int bothCount;

  int get totalWet => wetCount + bothCount;
  int get totalDirty => dirtyCount + bothCount;
}

@immutable
class SolidsSummary {
  const SolidsSummary({
    required this.totalEntries,
    required this.recentFoods,
    required this.flaggedReactions,
  });

  final int totalEntries;
  final List<String> recentFoods;
  final List<String> flaggedReactions;
}

@immutable
class GrowthPlotPoint {
  const GrowthPlotPoint({
    required this.ageMonths,
    required this.valueMetric,
    required this.loggedAt,
  });

  final double ageMonths;
  final double valueMetric; // kg for weight, cm for height/head
  final DateTime loggedAt;
}

@immutable
class BabyTrendsSnapshot {
  const BabyTrendsSnapshot({
    required this.range,
    required this.dailySleep,
    required this.avgSleepPerDay,
    required this.avgNightSleepPerDay,
    required this.avgDaySleepPerDay,
    required this.longestNightStretch,
    required this.avgWakeWindow,
    required this.patternDays,
    required this.dailyFeeding,
    required this.leftNursingSeconds,
    required this.rightNursingSeconds,
    required this.dailyDiapers,
    required this.solidsSummary,
    required this.weightPoints,
    required this.heightPoints,
    required this.headPoints,
  });

  final TrendsRange range;
  final List<DailySleepBucket> dailySleep;
  final Duration avgSleepPerDay;
  final Duration avgNightSleepPerDay;
  final Duration avgDaySleepPerDay;
  final Duration longestNightStretch;
  final Duration avgWakeWindow;
  final List<Pattern24hDay> patternDays;
  final List<DailyFeedingBucket> dailyFeeding;
  final int leftNursingSeconds;
  final int rightNursingSeconds;
  final List<DailyDiaperBucket> dailyDiapers;
  final SolidsSummary solidsSummary;
  final List<GrowthPlotPoint> weightPoints;
  final List<GrowthPlotPoint> heightPoints;
  final List<GrowthPlotPoint> headPoints;

  double get leftNursingRatio {
    final total = leftNursingSeconds + rightNursingSeconds;
    if (total == 0) return 0.5;
    return leftNursingSeconds / total;
  }

  List<GrowthPlotPoint> pointsFor(GrowthMetric metric) {
    switch (metric) {
      case GrowthMetric.weight:
        return weightPoints;
      case GrowthMetric.height:
        return heightPoints;
      case GrowthMetric.head:
        return headPoints;
    }
  }
}

@immutable
class MotherTrendsSnapshot {
  const MotherTrendsSnapshot({
    required this.cycleSummary,
    required this.dailySupply,
    required this.periodDateStrings,
  });

  final CycleSummary cycleSummary;
  final List<DailyFeedingBucket> dailySupply;
  final Set<String> periodDateStrings;
}
