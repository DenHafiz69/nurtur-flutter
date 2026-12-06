import 'package:sqflite/sqflite.dart';

import '../../domain/models/baby_profile.dart';
import '../services/local_database_service.dart';

/// Canonical settings keys from SPECS.md Section 5.
abstract final class SettingKeys {
  static const String babyName = 'baby_name';
  static const String babyBirthDate = 'baby_birth_date';
  static const String babyGender = 'baby_gender';
  static const String mascot = 'mascot';
  static const String theme = 'theme';
  static const String nightStart = 'night_start';
  static const String nightEnd = 'night_end';
  static const String feedAlertMinutes = 'feed_alert_minutes';
  static const String feedingMode = 'feeding_mode';
  static const String trackSolids = 'track_solids';
  static const String trackPeriods = 'track_periods';
  static const String volumeUnit = 'volume_unit';
  static const String growthUnit = 'growth_unit';
  static const String demoMode = 'demo_mode';
  static const String lastSeenVersion = 'last_seen_version';
}

/// Repository for local-first settings and onboarding profile state.
class SettingsRepository {
  SettingsRepository({required this._databaseService});

  static const int localAccountId = 0;

  final LocalDatabaseService _databaseService;

  Future<AppSettings> loadSettings() async {
    final db = await _databaseService.database;
    final rows = await db.query(
      'settings',
      where: 'account_id = ?',
      whereArgs: [localAccountId],
    );
    final map = <String, String>{
      for (final row in rows)
        row['key']! as String: row['value']! as String,
    };

    final name = map[SettingKeys.babyName];
    final birthDate = map[SettingKeys.babyBirthDate];
    final gender = BabyGender.fromStorage(map[SettingKeys.babyGender]);
    final mascot = MascotKind.fromStorage(map[SettingKeys.mascot]);

    BabyProfile? profile;
    if (name != null &&
        name.trim().isNotEmpty &&
        birthDate != null &&
        birthDate.isNotEmpty &&
        gender != null) {
      profile = BabyProfile(
        name: name.trim(),
        birthDate: birthDate,
        gender: gender,
        mascot: mascot,
      );
    }

    return AppSettings(
      profile: profile,
      theme: AppThemePreference.fromStorage(map[SettingKeys.theme]),
      nightStart: map[SettingKeys.nightStart] ?? '19:00',
      nightEnd: map[SettingKeys.nightEnd] ?? '07:00',
      feedAlertMinutes:
          int.tryParse(map[SettingKeys.feedAlertMinutes] ?? '') ?? 10,
      feedingMode: FeedingMode.fromStorage(map[SettingKeys.feedingMode]),
      trackSolids: map[SettingKeys.trackSolids] == '1',
      trackPeriods: map[SettingKeys.trackPeriods] == '1',
      volumeUnit: VolumeUnit.fromStorage(map[SettingKeys.volumeUnit]),
      growthUnit: GrowthUnit.fromStorage(map[SettingKeys.growthUnit]),
      isDemoMode: map[SettingKeys.demoMode] == '1',
      lastSeenVersion: map[SettingKeys.lastSeenVersion] ?? '',
    );
  }

  Future<void> saveOnboardingProfile(BabyProfile profile) async {
    await _putMany({
      SettingKeys.babyName: profile.name.trim(),
      SettingKeys.babyBirthDate: profile.birthDate,
      SettingKeys.babyGender: profile.gender.storageValue,
      SettingKeys.mascot: profile.mascot.storageValue,
      SettingKeys.demoMode: '0',
    });
  }

  Future<void> startDemoMode() async {
    final now = DateTime.now();
    final demoBirth = DateTime(now.year, now.month - 3, now.day);
    final formattedBirth =
        '${demoBirth.year.toString().padLeft(4, '0')}-'
        '${demoBirth.month.toString().padLeft(2, '0')}-'
        '${demoBirth.day.toString().padLeft(2, '0')}';

    await _putMany({
      SettingKeys.babyName: 'Milo',
      SettingKeys.babyBirthDate: formattedBirth,
      SettingKeys.babyGender: BabyGender.boy.storageValue,
      SettingKeys.mascot: MascotKind.pip.storageValue,
      SettingKeys.demoMode: '1',
    });
  }

  Future<void> exitDemoMode() async {
    final db = await _databaseService.database;
    await db.delete(
      'settings',
      where: 'account_id = ?',
      whereArgs: [localAccountId],
    );
  }

  Future<void> setTheme(AppThemePreference theme) =>
      _put(SettingKeys.theme, theme.storageValue);

  Future<void> setMascot(MascotKind mascot) =>
      _put(SettingKeys.mascot, mascot.storageValue);

  Future<void> setBabyName(String name) =>
      _put(SettingKeys.babyName, name.trim());

  Future<void> setNightWindow(String start, String end) => _putMany({
        SettingKeys.nightStart: start,
        SettingKeys.nightEnd: end,
      });

  Future<void> setFeedAlertMinutes(int minutes) => _put(
        SettingKeys.feedAlertMinutes,
        minutes.clamp(0, 120).toString(),
      );

  Future<void> setFeedingMode(FeedingMode mode) =>
      _put(SettingKeys.feedingMode, mode.storageValue);

  Future<void> setTrackSolids(bool enabled) =>
      _put(SettingKeys.trackSolids, enabled ? '1' : '0');

  Future<void> setTrackPeriods(bool enabled) =>
      _put(SettingKeys.trackPeriods, enabled ? '1' : '0');

  Future<void> setVolumeUnit(VolumeUnit unit) =>
      _put(SettingKeys.volumeUnit, unit.storageValue);

  Future<void> setGrowthUnit(GrowthUnit unit) =>
      _put(SettingKeys.growthUnit, unit.storageValue);

  Future<void> setLastSeenVersion(String version) =>
      _put(SettingKeys.lastSeenVersion, version);

  Future<void> _put(String key, String value) async {
    final db = await _databaseService.database;
    await db.insert(
      'settings',
      {
        'account_id': localAccountId,
        'key': key,
        'value': value,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> _putMany(Map<String, String> entries) async {
    final db = await _databaseService.database;
    final batch = db.batch();
    for (final entry in entries.entries) {
      batch.insert(
        'settings',
        {
          'account_id': localAccountId,
          'key': entry.key,
          'value': entry.value,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }
}
