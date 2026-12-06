import 'package:material_ui/material_ui.dart';

import '../../app_state/app_view_model.dart';

class TrendsScreen extends StatelessWidget {
  const TrendsScreen({required this.appViewModel, super.key});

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
            Text('Trends', style: textTheme.headlineMedium),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Sleep charts, 24-hour pattern strips, WHO growth curves, and optional Mother\'s View cycle tracking arrive in Phase 3.',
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
