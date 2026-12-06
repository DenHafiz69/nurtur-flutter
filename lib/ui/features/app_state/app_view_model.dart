import 'package:flutter/foundation.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../domain/data/app_changelog.dart';
import '../../../domain/models/baby_profile.dart';

/// Root ViewModel managing onboarding status, theme, and local preferences.
class AppViewModel extends ChangeNotifier {
  AppViewModel({required this._settingsRepository});

  final SettingsRepository _settingsRepository;

  AppSettings _settings = const AppSettings();
  AppSettings get settings => _settings;

  bool _isInitialized = false;
  bool get isInitialized => _isInitialized;

  Future<void> initialize() async {
    _settings = await _settingsRepository.loadSettings();
    _isInitialized = true;
    notifyListeners();
  }

  Future<void> completeOnboarding(BabyProfile profile) async {
    await _settingsRepository.saveOnboardingProfile(profile);
    _settings = _settings.copyWith(profile: profile, isDemoMode: false);
    notifyListeners();
  }

  Future<void> startDemoMode() async {
    await _settingsRepository.startDemoMode();
    _settings = await _settingsRepository.loadSettings();
    notifyListeners();
  }

  Future<void> exitDemoMode() async {
    await _settingsRepository.exitDemoMode();
    _settings = await _settingsRepository.loadSettings();
    notifyListeners();
  }

  Future<void> setTheme(AppThemePreference theme) async {
    await _settingsRepository.setTheme(theme);
    _settings = _settings.copyWith(theme: theme);
    notifyListeners();
  }

  Future<void> toggleDayNight({bool? isCurrentlyDark}) async {
    final darkNow =
        isCurrentlyDark ?? (_settings.theme == AppThemePreference.night);
    final next = darkNow ? AppThemePreference.day : AppThemePreference.night;
    await setTheme(next);
  }

  Future<void> setMascot(MascotKind mascot) async {
    await _settingsRepository.setMascot(mascot);
    final profile = _settings.profile;
    _settings = _settings.copyWith(
      profile: profile?.copyWith(mascot: mascot),
    );
    notifyListeners();
  }

  Future<void> setBabyName(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty || trimmed.length > 40) return;
    await _settingsRepository.setBabyName(trimmed);
    _settings = _settings.copyWith(
      profile: _settings.profile?.copyWith(name: trimmed),
    );
    notifyListeners();
  }

  Future<void> setNightWindow(String start, String end) async {
    await _settingsRepository.setNightWindow(start, end);
    _settings = _settings.copyWith(nightStart: start, nightEnd: end);
    notifyListeners();
  }

  Future<void> setFeedAlertMinutes(int minutes) async {
    final clamped = minutes.clamp(0, 120);
    await _settingsRepository.setFeedAlertMinutes(clamped);
    _settings = _settings.copyWith(feedAlertMinutes: clamped);
    notifyListeners();
  }

  Future<void> setFeedingMode(FeedingMode mode) async {
    await _settingsRepository.setFeedingMode(mode);
    _settings = _settings.copyWith(feedingMode: mode);
    notifyListeners();
  }

  Future<void> setTrackSolids(bool enabled) async {
    await _settingsRepository.setTrackSolids(enabled);
    _settings = _settings.copyWith(trackSolids: enabled);
    notifyListeners();
  }

  Future<void> setTrackPeriods(bool enabled) async {
    await _settingsRepository.setTrackPeriods(enabled);
    _settings = _settings.copyWith(trackPeriods: enabled);
    notifyListeners();
  }

  Future<void> setVolumeUnit(VolumeUnit unit) async {
    await _settingsRepository.setVolumeUnit(unit);
    _settings = _settings.copyWith(volumeUnit: unit);
    notifyListeners();
  }

  Future<void> setGrowthUnit(GrowthUnit unit) async {
    await _settingsRepository.setGrowthUnit(unit);
    _settings = _settings.copyWith(growthUnit: unit);
    notifyListeners();
  }

  bool get hasUnreadChangelog =>
      _settings.lastSeenVersion != AppChangelog.currentVersion;

  Future<void> markChangelogSeen() async {
    if (!hasUnreadChangelog) return;
    await _settingsRepository.setLastSeenVersion(AppChangelog.currentVersion);
    _settings = _settings.copyWith(
      lastSeenVersion: AppChangelog.currentVersion,
    );
    notifyListeners();
  }
}
