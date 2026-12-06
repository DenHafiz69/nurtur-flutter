import 'package:flutter/foundation.dart';

import '../../../data/repositories/settings_repository.dart';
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

  Future<void> toggleDayNight() async {
    final next = _settings.theme == AppThemePreference.night
        ? AppThemePreference.day
        : AppThemePreference.night;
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
}
