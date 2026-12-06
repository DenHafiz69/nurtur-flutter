import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/repositories/period_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/repositories/tracking_repository.dart';
import 'data/services/local_database_service.dart';
import 'ui/features/app_state/app_view_model.dart';
import 'ui/features/tracking/view_models/tracking_view_model.dart';
import 'ui/features/trends/view_models/trends_view_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final databaseService = LocalDatabaseService();
  final settingsRepository = SettingsRepository(
    databaseService: databaseService,
  );
  final trackingRepository = TrackingRepository(
    databaseService: databaseService,
  );
  final periodRepository = PeriodRepository(
    databaseService: databaseService,
  );

  final appViewModel = AppViewModel(settingsRepository: settingsRepository);
  await appViewModel.initialize();

  final trackingViewModel = TrackingViewModel(
    repository: trackingRepository,
    appViewModel: appViewModel,
  );
  final trendsViewModel = TrendsViewModel(
    trackingRepository: trackingRepository,
    periodRepository: periodRepository,
    appViewModel: appViewModel,
  );
  await trackingViewModel.refreshAll();
  await trendsViewModel.refresh();

  runApp(
    NurturApp(
      appViewModel: appViewModel,
      trackingViewModel: trackingViewModel,
      trendsViewModel: trendsViewModel,
    ),
  );
}
