import 'package:material_ui/material_ui.dart';

import '../../app_state/app_view_model.dart';

class AlbumScreen extends StatelessWidget {
  const AlbumScreen({required this.appViewModel, super.key});

  final AppViewModel appViewModel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Album', style: textTheme.headlineMedium),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Private on-device baby photo journal with day grouping, hashtags, EXIF dates, and calendar navigation arrives in Phase 4.',
                  style: textTheme.bodyMedium,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
