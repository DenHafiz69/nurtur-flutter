import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/baby_profile.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../../app_state/app_view_model.dart';

/// Unified Quick Log (+) bottom sheet adapting to feeding mode and trackers.
class QuickLogSheet extends StatelessWidget {
  const QuickLogSheet({required this.appViewModel, super.key});

  final AppViewModel appViewModel;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final settings = appViewModel.settings;
    final showNursing = settings.feedingMode != FeedingMode.exclusivePump;
    final showBottlesAndPump = settings.feedingMode != FeedingMode.direct;

    final actions = <_QuickLogEntry>[
      if (showNursing)
        _QuickLogEntry('Nursing', Icons.child_care_rounded, colors.peach),
      _QuickLogEntry('Diaper', Icons.water_drop_rounded, colors.butter),
      _QuickLogEntry('Sleep', Icons.bedtime_rounded, colors.lilac),
      if (showBottlesAndPump)
        _QuickLogEntry('Bottle', Icons.local_drink_rounded, colors.sky),
      if (showBottlesAndPump)
        _QuickLogEntry('Pump', Icons.opacity_rounded, colors.lilac),
      if (settings.trackSolids)
        _QuickLogEntry('Solids', Icons.restaurant_rounded, colors.sage),
      _QuickLogEntry('Growth', Icons.straighten_rounded, colors.surfaceSoft),
    ];

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.line,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Quick Log',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final action in actions)
                  InkWell(
                    onTap: () {
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            '${action.label} logging arrives in Phase 2.',
                          ),
                        ),
                      );
                    },
                    borderRadius: BorderRadius.circular(18),
                    child: Container(
                      width: 102,
                      padding: const EdgeInsets.symmetric(
                        vertical: 14,
                        horizontal: 10,
                      ),
                      decoration: BoxDecoration(
                        color: action.tint,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: colors.line),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(action.icon, color: colors.ink, size: 24),
                          const SizedBox(height: 6),
                          Text(
                            action.label,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: colors.ink),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickLogEntry {
  const _QuickLogEntry(this.label, this.icon, this.tint);
  final String label;
  final IconData icon;
  final Color tint;
}
