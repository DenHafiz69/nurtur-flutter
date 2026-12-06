import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/baby_profile.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../../../core/widgets/mascot_avatar.dart';
import '../../app_state/app_view_model.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({required this.appViewModel, super.key});

  final AppViewModel appViewModel;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: appViewModel,
      builder: (context, _) {
        final settings = appViewModel.settings;
        final profile = settings.profile;
        final isNight = Theme.of(context).brightness == Brightness.dark;

        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              Row(
                children: [
                  MascotAvatar(
                    mascot: profile?.mascot ?? MascotKind.pip,
                    size: 56,
                    borderRadius: 18,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile?.name ?? 'Baby',
                          style: textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          profile?.formattedAge() ?? '',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    key: const Key('home_theme_toggle'),
                    onPressed: appViewModel.toggleDayNight,
                    tooltip: isNight ? 'Switch to Day theme' : 'Switch to Night theme',
                    style: IconButton.styleFrom(
                      backgroundColor: colors.surface,
                      foregroundColor: colors.ink,
                      side: BorderSide(color: colors.line),
                      minimumSize: const Size(48, 48),
                    ),
                    icon: Icon(
                      isNight ? Icons.wb_sunny_rounded : Icons.dark_mode_rounded,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _StatusTile(
                      label: 'Feed',
                      value: 'Ready',
                      tint: colors.peach,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatusTile(
                      label: 'Diaper',
                      value: 'None yet',
                      tint: colors.butter,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatusTile(
                      label: 'Sleep',
                      value: 'Awake',
                      tint: colors.lilac,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Local SQLite ready',
                        style: textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Phase 1 foundation is active. Live nursing timers, 1-tap diapers, sleep tracking, and Quick Log sheets are coming next in Phase 2.',
                        style: textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({
    required this.label,
    required this.value,
    required this.tint,
  });

  final String label;
  final String value;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium,
          ),
        ],
      ),
    );
  }
}
