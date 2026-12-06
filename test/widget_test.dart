import 'package:flutter_test/flutter_test.dart';
import 'package:nurtur/app.dart';
import 'package:nurtur/data/repositories/settings_repository.dart';
import 'package:nurtur/data/services/local_database_service.dart';
import 'package:nurtur/domain/models/baby_profile.dart';
import 'package:nurtur/ui/features/app_state/app_view_model.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  testWidgets('unonboarded app opens Onboarding and enters Demo Mode shell', (
    tester,
  ) async {
    late LocalDatabaseService dbService;
    late AppViewModel appViewModel;

    await tester.runAsync(() async {
      dbService = LocalDatabaseService(
        factory: databaseFactoryFfi,
        customPath: inMemoryDatabasePath,
      );
      final settingsRepo = SettingsRepository(databaseService: dbService);
      appViewModel = AppViewModel(settingsRepository: settingsRepo);
      await appViewModel.initialize();
    });
    addTearDown(() async {
      await tester.runAsync(dbService.close);
    });

    await tester.pumpWidget(NurturApp(appViewModel: appViewModel));
    await tester.pumpAndSettle();

    // Starts on Onboarding (/welcome)
    expect(find.text('Welcome to Nurtur'), findsOneWidget);
    expect(find.text('Pip'), findsOneWidget);
    expect(find.text('Miko'), findsOneWidget);

    // Enter Demo Mode (runs real SQLite write inside runAsync)
    await tester.runAsync(appViewModel.startDemoMode);
    await tester.pumpAndSettle();

    // Lands in Home shell with Demo Mode banner and navigation tabs
    expect(find.text('Demo mode active'), findsOneWidget);
    expect(find.text('Milo'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Album'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Trends'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    // Toggle Day / Night theme from Home
    await tester.runAsync(appViewModel.toggleDayNight);
    await tester.pumpAndSettle();
    expect(appViewModel.settings.theme, AppThemePreference.night);

    // Navigate to Settings tab
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Companion mascot'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Open Source'), 200);
    expect(find.text('Open Source'), findsOneWidget);
  });
}
