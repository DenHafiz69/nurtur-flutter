import 'package:flutter_test/flutter_test.dart';
import 'package:nurtur/data/repositories/settings_repository.dart';
import 'package:nurtur/data/services/local_database_service.dart';
import 'package:nurtur/domain/data/app_changelog.dart';
import 'package:nurtur/domain/models/baby_profile.dart';
import 'package:nurtur/ui/features/app_state/app_view_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late LocalDatabaseService dbService;
  late SettingsRepository settingsRepo;

  setUp(() async {
    dbService = LocalDatabaseService(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    settingsRepo = SettingsRepository(databaseService: dbService);
  });

  tearDown(() async {
    await dbService.close();
  });

  test('creates all 12 canonical SQLite tables from SPECS.md', () async {
    final db = await dbService.database;
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
    );
    final tables = rows.map((r) => r['name']! as String).toSet();

    expect(
      tables,
      containsAll([
        'accounts',
        'settings',
        'feeds',
        'feed_segments',
        'diapers',
        'sleeps',
        'bottles',
        'pumps',
        'solids',
        'growth',
        'periods',
        'album_photos',
      ]),
    );
  });

  test('persists onboarding profile, mascot, theme, and trackers', () async {
    final initial = await settingsRepo.loadSettings();
    expect(initial.isOnboarded, isFalse);

    await settingsRepo.saveOnboardingProfile(
      const BabyProfile(
        name: 'Luna',
        birthDate: '2026-09-01',
        gender: BabyGender.girl,
        mascot: MascotKind.miko,
      ),
    );
    await settingsRepo.setTheme(AppThemePreference.night);
    await settingsRepo.setFeedingMode(FeedingMode.hybrid);
    await settingsRepo.setTrackSolids(true);
    await settingsRepo.setTrackPeriods(true);

    final loaded = await settingsRepo.loadSettings();
    expect(loaded.isOnboarded, isTrue);
    expect(loaded.profile!.name, 'Luna');
    expect(loaded.profile!.birthDate, '2026-09-01');
    expect(loaded.profile!.gender, BabyGender.girl);
    expect(loaded.profile!.mascot, MascotKind.miko);
    expect(loaded.theme, AppThemePreference.night);
    expect(loaded.feedingMode, FeedingMode.hybrid);
    expect(loaded.trackSolids, isTrue);
    expect(loaded.trackPeriods, isTrue);
  });

  test('starts and exits demo mode cleanly', () async {
    await settingsRepo.startDemoMode();
    final demo = await settingsRepo.loadSettings();
    expect(demo.isOnboarded, isTrue);
    expect(demo.isDemoMode, isTrue);
    expect(demo.profile!.name, 'Milo');

    await settingsRepo.exitDemoMode();
    final afterExit = await settingsRepo.loadSettings();
    expect(afterExit.isOnboarded, isFalse);
    expect(afterExit.isDemoMode, isFalse);
  });

  test('formats baby age accurately', () {
    const profile = BabyProfile(
      name: 'Milo',
      birthDate: '2026-08-24',
      gender: BabyGender.boy,
      mascot: MascotKind.pip,
    );
    expect(profile.formattedAge(DateTime(2026, 12, 6)), '3 months, 12 days');
    expect(profile.formattedAge(DateTime(2026, 9, 7)), '14 days');
  });

  test('toggleDayNight switches immediately in 1 tap from system dark or light',
      () async {
    final vm = AppViewModel(settingsRepository: settingsRepo);
    await vm.initialize();
    expect(vm.settings.theme, AppThemePreference.system);

    // System is currently dark -> 1 tap switches straight to Day
    await vm.toggleDayNight(isCurrentlyDark: true);
    expect(vm.settings.theme, AppThemePreference.day);

    // Reset to system (currently light) -> 1 tap switches straight to Night
    await vm.setTheme(AppThemePreference.system);
    await vm.toggleDayNight(isCurrentlyDark: false);
    expect(vm.settings.theme, AppThemePreference.night);
  });

  test('tracks app version and unread changelog state in SQLite', () async {
    expect(AppChangelog.currentVersion, '0.1.2');
    expect(AppChangelog.releases.first.version, AppChangelog.currentVersion);

    final vm = AppViewModel(settingsRepository: settingsRepo);
    await vm.initialize();
    expect(vm.hasUnreadChangelog, isTrue);

    await vm.markChangelogSeen();
    expect(vm.hasUnreadChangelog, isFalse);

    final reloaded = await settingsRepo.loadSettings();
    expect(reloaded.lastSeenVersion, AppChangelog.currentVersion);
  });
}
