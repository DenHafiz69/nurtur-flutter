import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/repositories/settings_repository.dart';
import 'data/services/local_database_service.dart';
import 'ui/features/app_state/app_view_model.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final databaseService = LocalDatabaseService();
  final settingsRepository = SettingsRepository(
    databaseService: databaseService,
  );
  final appViewModel = AppViewModel(settingsRepository: settingsRepository);
  await appViewModel.initialize();

  runApp(NurturApp(appViewModel: appViewModel));
}
