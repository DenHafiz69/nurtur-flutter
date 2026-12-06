import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'data/services/export_service.dart';
import 'ui/core/router/app_router.dart';
import 'ui/core/theme/nurtur_theme.dart';
import 'ui/features/album/view_models/album_view_model.dart';
import 'ui/features/app_state/app_view_model.dart';
import 'ui/features/sync/view_models/sync_view_model.dart';
import 'ui/features/tracking/view_models/tracking_view_model.dart';
import 'ui/features/trends/view_models/trends_view_model.dart';

class NurturApp extends StatefulWidget {
  const NurturApp({
    required this.appViewModel,
    required this.trackingViewModel,
    required this.trendsViewModel,
    required this.albumViewModel,
    required this.exportService,
    required this.syncViewModel,
    super.key,
  });

  final AppViewModel appViewModel;
  final TrackingViewModel trackingViewModel;
  final TrendsViewModel trendsViewModel;
  final AlbumViewModel albumViewModel;
  final ExportService exportService;
  final SyncViewModel syncViewModel;

  @override
  State<NurturApp> createState() => _NurturAppState();
}

class _NurturAppState extends State<NurturApp> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = createAppRouter(
      widget.appViewModel,
      widget.trackingViewModel,
      widget.trendsViewModel,
      widget.albumViewModel,
      widget.exportService,
      widget.syncViewModel,
    );
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appViewModel,
      builder: (context, _) {
        return MaterialApp.router(
          title: 'Nurtur',
          debugShowCheckedModeBanner: false,
          theme: NurturTheme.light(),
          darkTheme: NurturTheme.dark(),
          themeMode: widget.appViewModel.settings.theme.themeMode,
          routerConfig: _router,
        );
      },
    );
  }
}
