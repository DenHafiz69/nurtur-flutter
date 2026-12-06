import 'package:flutter/foundation.dart';

class TrackingValidationException implements Exception {
  const TrackingValidationException(this.message);
  final String message;

  @override
  String toString() => message;
}

enum EventKind {
  feed('feed', 'Feeds', 'feeds'),
  diaper('diaper', 'Diapers', 'diapers'),
  sleep('sleep', 'Sleep', 'sleeps'),
  bottle('bottle', 'Bottles', 'bottles'),
  pump('pump', 'Pumps', 'pumps'),
  solid('solid', 'Solids', 'solids'),
  growth('growth', 'Growth', 'growth');

  const EventKind(this.storageValue, this.label, this.tableName);
  final String storageValue;
  final String label;
  final String tableName;
}

enum FeedSide {
  left('left', 'Left'),
  right('right', 'Right');

  const FeedSide(this.storageValue, this.label);
  final String storageValue;
  final String label;

  FeedSide get opposite => this == left ? right : left;

  static FeedSide fromStorage(String value) =>
      value == 'right' ? FeedSide.right : FeedSide.left;
}

@immutable
class FeedSegment {
  const FeedSegment({
    required this.id,
    required this.feedId,
    required this.side,
    required this.startedAt,
    this.endedAt,
  });

  final int id;
  final int feedId;
  final FeedSide side;
  final DateTime startedAt;
  final DateTime? endedAt;

  bool get isOpen => endedAt == null;

  Duration elapsedAt(DateTime nowUtc) {
    final end = endedAt ?? nowUtc;
    final diff = end.difference(startedAt);
    return diff.isNegative ? Duration.zero : diff;
  }
}

@immutable
class FeedRecord {
  const FeedRecord({
    required this.id,
    required this.startedAt,
    required this.lastSide,
    required this.segments,
    this.endedAt,
    this.notes = '',
  });

  final int id;
  final DateTime startedAt;
  final DateTime? endedAt;
  final FeedSide lastSide;
  final List<FeedSegment> segments;
  final String notes;

  bool get isActive => endedAt == null;

  FeedSegment? get openSegment {
    for (final seg in segments.reversed) {
      if (seg.isOpen) return seg;
    }
    return null;
  }

  bool get isPaused => isActive && openSegment == null;
  FeedSide? get activeSide => openSegment?.side;

  Duration durationForSide(FeedSide side, [DateTime? nowUtc]) {
    final now = (nowUtc ?? DateTime.now()).toUtc();
    var total = Duration.zero;
    for (final seg in segments) {
      if (seg.side == side) {
        total += seg.elapsedAt(now);
      }
    }
    return total;
  }

  Duration totalDuration([DateTime? nowUtc]) {
    final now = (nowUtc ?? DateTime.now()).toUtc();
    return durationForSide(FeedSide.left, now) +
        durationForSide(FeedSide.right, now);
  }
}

enum DiaperKind {
  wet('wet', 'Wet'),
  dirty('dirty', 'Dirty'),
  both('both', 'Both');

  const DiaperKind(this.storageValue, this.label);
  final String storageValue;
  final String label;

  bool get countsAsWet => this == wet || this == both;
  bool get countsAsDirty => this == dirty || this == both;

  static DiaperKind fromStorage(String value) {
    for (final kind in values) {
      if (kind.storageValue == value) return kind;
    }
    return DiaperKind.wet;
  }
}

enum StoolColor {
  none('', 'None'),
  yellow('yellow', 'Yellow'),
  mustard('mustard', 'Mustard'),
  green('green', 'Green'),
  dark('dark', 'Dark');

  const StoolColor(this.storageValue, this.label);
  final String storageValue;
  final String label;

  static StoolColor fromStorage(String value) {
    for (final c in values) {
      if (c.storageValue == value) return c;
    }
    return StoolColor.none;
  }
}

enum StoolConsistency {
  none('', 'None'),
  seedy('seedy', 'Seedy'),
  liquid('liquid', 'Liquid'),
  hard('hard', 'Hard');

  const StoolConsistency(this.storageValue, this.label);
  final String storageValue;
  final String label;

  static StoolConsistency fromStorage(String value) {
    for (final c in values) {
      if (c.storageValue == value) return c;
    }
    return StoolConsistency.none;
  }
}

@immutable
class DiaperRecord {
  const DiaperRecord({
    required this.id,
    required this.loggedAt,
    required this.kind,
    this.color = StoolColor.none,
    this.consistency = StoolConsistency.none,
    this.notes = '',
  });

  final int id;
  final DateTime loggedAt;
  final DiaperKind kind;
  final StoolColor color;
  final StoolConsistency consistency;
  final String notes;
}

@immutable
class SleepRecord {
  const SleepRecord({
    required this.id,
    required this.startedAt,
    this.endedAt,
    this.notes = '',
  });

  final int id;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String notes;

  bool get isActive => endedAt == null;

  Duration elapsedAt([DateTime? nowUtc]) {
    final end = endedAt ?? (nowUtc ?? DateTime.now()).toUtc();
    final diff = end.difference(startedAt);
    return diff.isNegative ? Duration.zero : diff;
  }
}

enum MilkType {
  breastMilk('breast_milk', 'Breast milk'),
  formula('formula', 'Formula');

  const MilkType(this.storageValue, this.label);
  final String storageValue;
  final String label;

  static MilkType fromStorage(String value) =>
      value == 'formula' ? MilkType.formula : MilkType.breastMilk;
}

@immutable
class BottleRecord {
  const BottleRecord({
    required this.id,
    required this.loggedAt,
    required this.milkType,
    required this.amountMl,
    this.notes = '',
  });

  final int id;
  final DateTime loggedAt;
  final MilkType milkType;
  final int amountMl;
  final String notes;
}

enum PumpSide {
  left('left', 'Left'),
  right('right', 'Right'),
  both('both', 'Both');

  const PumpSide(this.storageValue, this.label);
  final String storageValue;
  final String label;

  static PumpSide fromStorage(String value) {
    for (final s in values) {
      if (s.storageValue == value) return s;
    }
    return PumpSide.both;
  }
}

@immutable
class PumpRecord {
  const PumpRecord({
    required this.id,
    required this.loggedAt,
    required this.side,
    required this.amountMl,
    required this.durationMinutes,
    this.notes = '',
  });

  final int id;
  final DateTime loggedAt;
  final PumpSide side;
  final int amountMl;
  final int durationMinutes;
  final String notes;
}

enum SolidPortion {
  none('', 'Not set'),
  taste('taste', 'Taste'),
  some('some', 'Some'),
  most('most', 'Most');

  const SolidPortion(this.storageValue, this.label);
  final String storageValue;
  final String label;

  static SolidPortion fromStorage(String value) {
    for (final p in values) {
      if (p.storageValue == value) return p;
    }
    return SolidPortion.none;
  }
}

enum SolidReaction {
  none('', 'No reaction'),
  normal('none', 'None'),
  mild('mild', 'Mild'),
  allergic('allergic', 'Allergic');

  const SolidReaction(this.storageValue, this.label);
  final String storageValue;
  final String label;

  static SolidReaction fromStorage(String value) {
    for (final r in values) {
      if (r.storageValue == value) return r;
    }
    return SolidReaction.none;
  }
}

@immutable
class SolidRecord {
  const SolidRecord({
    required this.id,
    required this.loggedAt,
    required this.food,
    this.portion = SolidPortion.none,
    this.reaction = SolidReaction.none,
    this.notes = '',
  });

  final int id;
  final DateTime loggedAt;
  final String food;
  final SolidPortion portion;
  final SolidReaction reaction;
  final String notes;
}

@immutable
class GrowthRecord {
  const GrowthRecord({
    required this.id,
    required this.loggedAt,
    required this.weightG,
    required this.heightMm,
    required this.headMm,
    this.notes = '',
  });

  final int id;
  final DateTime loggedAt;
  final int weightG;
  final int heightMm;
  final int headMm;
  final String notes;
}

@immutable
class TimelineEvent {
  const TimelineEvent({
    required this.kind,
    required this.id,
    required this.timestamp,
    this.feed,
    this.diaper,
    this.sleep,
    this.bottle,
    this.pump,
    this.solid,
    this.growth,
  });

  final EventKind kind;
  final int id;
  final DateTime timestamp;
  final FeedRecord? feed;
  final DiaperRecord? diaper;
  final SleepRecord? sleep;
  final BottleRecord? bottle;
  final PumpRecord? pump;
  final SolidRecord? solid;
  final GrowthRecord? growth;
}

@immutable
class SleepSplit {
  const SleepSplit({required this.night, required this.day});
  final Duration night;
  final Duration day;

  Duration get total => night + day;
}

@immutable
class HomeStatusSummary {
  const HomeStatusSummary({
    this.activeFeed,
    this.lastCompletedFeed,
    this.lastWetDiaper,
    this.lastDirtyDiaper,
    this.activeSleep,
    this.lastCompletedSleep,
    this.todaySleepSplit = const SleepSplit(
      night: Duration.zero,
      day: Duration.zero,
    ),
  });

  final FeedRecord? activeFeed;
  final FeedRecord? lastCompletedFeed;
  final DiaperRecord? lastWetDiaper;
  final DiaperRecord? lastDirtyDiaper;
  final SleepRecord? activeSleep;
  final SleepRecord? lastCompletedSleep;
  final SleepSplit todaySleepSplit;

  FeedSide get recommendedNextSide {
    final last = activeFeed?.lastSide ?? lastCompletedFeed?.lastSide;
    return last?.opposite ?? FeedSide.left;
  }
}
