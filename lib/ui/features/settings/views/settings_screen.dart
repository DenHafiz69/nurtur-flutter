import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/baby_profile.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../../../core/widgets/mascot_avatar.dart';
import '../../app_state/app_view_model.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({required this.appViewModel, super.key});

  final AppViewModel appViewModel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.nurturColors;

    return ListenableBuilder(
      listenable: appViewModel,
      builder: (context, _) {
        final settings = appViewModel.settings;
        final profile = settings.profile;

        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              Text('Settings', style: textTheme.headlineMedium),
              const SizedBox(height: 16),
              if (profile != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        MascotAvatar(
                          mascot: profile.mascot,
                          size: 56,
                          borderRadius: 18,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(profile.name, style: textTheme.titleLarge),
                              const SizedBox(height: 2),
                              Text(
                                '${profile.birthDate} · ${profile.gender.label}',
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Appearance', style: textTheme.titleMedium),
                      const SizedBox(height: 10),
                      SegmentedButton<AppThemePreference>(
                        segments: const [
                          ButtonSegment(
                            value: AppThemePreference.system,
                            label: Text('System'),
                          ),
                          ButtonSegment(
                            value: AppThemePreference.day,
                            label: Text('Day'),
                          ),
                          ButtonSegment(
                            value: AppThemePreference.night,
                            label: Text('Night'),
                          ),
                        ],
                        selected: {settings.theme},
                        onSelectionChanged: (s) =>
                            appViewModel.setTheme(s.first),
                      ),
                      const SizedBox(height: 18),
                      Text('Companion mascot', style: textTheme.titleMedium),
                      const SizedBox(height: 10),
                      SegmentedButton<MascotKind>(
                        segments: const [
                          ButtonSegment(
                            value: MascotKind.pip,
                            label: Text('Pip'),
                          ),
                          ButtonSegment(
                            value: MascotKind.miko,
                            label: Text('Miko'),
                          ),
                        ],
                        selected: {profile?.mascot ?? MascotKind.pip},
                        onSelectionChanged: (s) =>
                            appViewModel.setMascot(s.first),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Feeding & Trackers', style: textTheme.titleMedium),
                      const SizedBox(height: 10),
                      SegmentedButton<FeedingMode>(
                        segments: const [
                          ButtonSegment(
                            value: FeedingMode.direct,
                            label: Text('Direct'),
                          ),
                          ButtonSegment(
                            value: FeedingMode.hybrid,
                            label: Text('Hybrid'),
                          ),
                          ButtonSegment(
                            value: FeedingMode.exclusivePump,
                            label: Text('Pump'),
                          ),
                        ],
                        selected: {settings.feedingMode},
                        onSelectionChanged: (s) =>
                            appViewModel.setFeedingMode(s.first),
                      ),
                      const SizedBox(height: 12),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Solid foods'),
                        value: settings.trackSolids,
                        onChanged: appViewModel.setTrackSolids,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Mother\'s period tracking'),
                        value: settings.trackPeriods,
                        onChanged: appViewModel.setTrackPeriods,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Open Source', style: textTheme.titleMedium),
                      const SizedBox(height: 6),
                      Text(
                        'Nurtur is local-first, offline by default, and free open-source software licensed under GNU GPL v3.0.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.inkSoftStrong,
                        ),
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
