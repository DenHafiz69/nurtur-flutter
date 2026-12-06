import 'package:material_ui/material_ui.dart';

import '../../app_state/app_view_model.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({required this.appViewModel, super.key});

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
            Text('History', style: textTheme.headlineMedium),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Unified reverse-chronological timeline with event filters, pagination, and tap-to-edit arrives in Phase 2.',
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
