import 'package:material_ui/material_ui.dart';

enum BabyGender {
  girl('girl', 'Girl'),
  boy('boy', 'Boy');

  const BabyGender(this.storageValue, this.label);
  final String storageValue;
  final String label;

  static BabyGender? fromStorage(String? value) {
    for (final gender in values) {
      if (gender.storageValue == value) return gender;
    }
    return null;
  }
}

enum MascotKind {
  pip('pip', 'Pip', 'assets/mascots/pip.jpg'),
  miko('miko', 'Miko', 'assets/mascots/miko.jpg');

  const MascotKind(this.storageValue, this.label, this.assetPath);
  final String storageValue;
  final String label;
  final String assetPath;

  static MascotKind fromStorage(String? value) {
    if (value == 'miko' || value == 'cat') return MascotKind.miko;
    return MascotKind.pip;
  }
}

enum FeedingMode {
  direct('direct', 'Direct nursing'),
  hybrid('hybrid', 'Hybrid'),
  exclusivePump('exclusive_pump', 'Exclusive pump');

  const FeedingMode(this.storageValue, this.label);
  final String storageValue;
  final String label;

  static FeedingMode fromStorage(String? value) {
    for (final mode in values) {
      if (mode.storageValue == value) return mode;
    }
    return FeedingMode.direct;
  }
}

enum VolumeUnit {
  ml('ml', 'mL'),
  oz('oz', 'oz');

  const VolumeUnit(this.storageValue, this.label);
  final String storageValue;
  final String label;

  static VolumeUnit fromStorage(String? value) =>
      value == 'oz' ? VolumeUnit.oz : VolumeUnit.ml;
}

enum GrowthUnit {
  metric('metric', 'Metric (kg / cm)'),
  imperial('imperial', 'Imperial (lb / in)');

  const GrowthUnit(this.storageValue, this.label);
  final String storageValue;
  final String label;

  static GrowthUnit fromStorage(String? value) =>
      value == 'imperial' ? GrowthUnit.imperial : GrowthUnit.metric;
}

enum AppThemePreference {
  system('system', 'System', ThemeMode.system),
  day('day', 'Day', ThemeMode.light),
  night('night', 'Night', ThemeMode.dark);

  const AppThemePreference(this.storageValue, this.label, this.themeMode);
  final String storageValue;
  final String label;
  final ThemeMode themeMode;

  static AppThemePreference fromStorage(String? value) {
    for (final pref in values) {
      if (pref.storageValue == value) return pref;
    }
    return AppThemePreference.system;
  }
}

@immutable
class BabyProfile {
  const BabyProfile({
    required this.name,
    required this.birthDate,
    required this.gender,
    required this.mascot,
  });

  final String name;
  final String birthDate; // Local YYYY-MM-DD (immutable after onboarding)
  final BabyGender gender; // Immutable after onboarding
  final MascotKind mascot;

  /// Formats baby's age as e.g. "3 months, 12 days" or "14 days".
  String formattedAge([DateTime? now]) {
    final parsed = DateTime.tryParse(birthDate);
    if (parsed == null) return '';
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final birth = DateTime(parsed.year, parsed.month, parsed.day);
    if (birth.isAfter(today)) return 'Newborn';

    int years = today.year - birth.year;
    int months = today.month - birth.month;
    int days = today.day - birth.day;

    if (days < 0) {
      final prevMonthLastDay = DateTime(today.year, today.month, 0).day;
      days += prevMonthLastDay;
      months -= 1;
    }
    if (months < 0) {
      months += 12;
      years -= 1;
    }

    final totalMonths = years * 12 + months;
    if (totalMonths == 0) {
      return days == 1 ? '1 day' : '$days days';
    }
    final monthLabel = totalMonths == 1 ? '1 month' : '$totalMonths months';
    if (days == 0) return monthLabel;
    final dayLabel = days == 1 ? '1 day' : '$days days';
    return '$monthLabel, $dayLabel';
  }

  BabyProfile copyWith({
    String? name,
    MascotKind? mascot,
  }) {
    return BabyProfile(
      name: name ?? this.name,
      birthDate: birthDate,
      gender: gender,
      mascot: mascot ?? this.mascot,
    );
  }
}

@immutable
class AppSettings {
  const AppSettings({
    this.profile,
    this.theme = AppThemePreference.system,
    this.nightStart = '19:00',
    this.nightEnd = '07:00',
    this.feedAlertMinutes = 10,
    this.feedingMode = FeedingMode.direct,
    this.trackSolids = false,
    this.trackPeriods = false,
    this.volumeUnit = VolumeUnit.ml,
    this.growthUnit = GrowthUnit.metric,
    this.isDemoMode = false,
    this.lastSeenVersion = '',
  });

  final BabyProfile? profile;
  final AppThemePreference theme;
  final String nightStart;
  final String nightEnd;
  final int feedAlertMinutes;
  final FeedingMode feedingMode;
  final bool trackSolids;
  final bool trackPeriods;
  final VolumeUnit volumeUnit;
  final GrowthUnit growthUnit;
  final bool isDemoMode;
  final String lastSeenVersion;

  bool get isOnboarded => profile != null;

  AppSettings copyWith({
    BabyProfile? profile,
    bool clearProfile = false,
    AppThemePreference? theme,
    String? nightStart,
    String? nightEnd,
    int? feedAlertMinutes,
    FeedingMode? feedingMode,
    bool? trackSolids,
    bool? trackPeriods,
    VolumeUnit? volumeUnit,
    GrowthUnit? growthUnit,
    bool? isDemoMode,
    String? lastSeenVersion,
  }) {
    return AppSettings(
      profile: clearProfile ? null : (profile ?? this.profile),
      theme: theme ?? this.theme,
      nightStart: nightStart ?? this.nightStart,
      nightEnd: nightEnd ?? this.nightEnd,
      feedAlertMinutes: feedAlertMinutes ?? this.feedAlertMinutes,
      feedingMode: feedingMode ?? this.feedingMode,
      trackSolids: trackSolids ?? this.trackSolids,
      trackPeriods: trackPeriods ?? this.trackPeriods,
      volumeUnit: volumeUnit ?? this.volumeUnit,
      growthUnit: growthUnit ?? this.growthUnit,
      isDemoMode: isDemoMode ?? this.isDemoMode,
      lastSeenVersion: lastSeenVersion ?? this.lastSeenVersion,
    );
  }
}
