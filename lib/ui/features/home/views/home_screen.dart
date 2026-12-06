import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/baby_profile.dart';
import '../../../../domain/models/tracking_events.dart';
import '../../../../domain/utils/tracking_formatters.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../../../core/widgets/mascot_avatar.dart';
import '../../app_state/app_view_model.dart';
import '../../quick_log/views/event_form_sheet.dart';
import '../../tracking/view_models/tracking_view_model.dart';
import '../../tracking/widgets/timeline_event_tile.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    required this.appViewModel,
    required this.trackingViewModel,
    super.key,
  });

  final AppViewModel appViewModel;
  final TrackingViewModel trackingViewModel;

  Future<void> _quickLogDiaper(BuildContext context, DiaperKind kind) async {
    HapticFeedback.lightImpact();
    await trackingViewModel.logDiaper(kind: kind);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text('${kind.label} diaper logged')));
  }

  Future<void> _quickLogBottle(BuildContext context, int amountMl) async {
    HapticFeedback.lightImpact();
    await trackingViewModel.logBottle(
      milkType: MilkType.breastMilk,
      amountMl: amountMl,
    );
    if (!context.mounted) return;
    final label = TrackingFormatters.formatVolume(
      amountMl,
      appViewModel.settings.volumeUnit,
    );
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text('Bottle ($label) logged')));
  }

  Future<void> _toggleSleep(BuildContext context) async {
    HapticFeedback.lightImpact();
    final wasSleeping = trackingViewModel.summary.activeSleep != null;
    try {
      await trackingViewModel.toggleSleep();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(wasSleeping ? 'Sleep saved' : 'Sleep timer started'),
          ),
        );
    } on TrackingValidationException catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: Listenable.merge([appViewModel, trackingViewModel]),
      builder: (context, _) {
        final settings = appViewModel.settings;
        final profile = settings.profile;
        final summary = trackingViewModel.summary;
        final todayEvents = trackingViewModel.todayEvents;
        final isNight = Theme.of(context).brightness == Brightness.dark;

        final showNursing = settings.feedingMode != FeedingMode.exclusivePump;
        final showBottlesAndPump = settings.feedingMode != FeedingMode.direct;

        return SafeArea(
          child: RefreshIndicator(
            onRefresh: trackingViewModel.refreshAll,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                // 1. Header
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
                      tooltip: isNight
                          ? 'Switch to Day theme'
                          : 'Switch to Night theme',
                      style: IconButton.styleFrom(
                        backgroundColor: colors.surface,
                        foregroundColor: colors.ink,
                        side: BorderSide(color: colors.line),
                        minimumSize: const Size(48, 48),
                      ),
                      icon: Icon(
                        isNight
                            ? Icons.wb_sunny_rounded
                            : Icons.dark_mode_rounded,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // 2. Status Strip (3 cards)
                _StatusStrip(summary: summary),
                const SizedBox(height: 16),

                // 3. Primary Nursing Timer Card (direct & hybrid modes)
                if (showNursing) ...[
                  _NursingTimerCard(
                    summary: summary,
                    onStart: (side) {
                      HapticFeedback.lightImpact();
                      trackingViewModel.startFeed(side);
                    },
                    onSwitch: () {
                      HapticFeedback.lightImpact();
                      trackingViewModel.switchFeedSide();
                    },
                    onPauseResume: () {
                      HapticFeedback.lightImpact();
                      trackingViewModel.togglePauseFeed();
                    },
                    onStop: () async {
                      HapticFeedback.mediumImpact();
                      await trackingViewModel.stopFeed();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                        ..clearSnackBars()
                        ..showSnackBar(
                          const SnackBar(content: Text('Nursing session saved')),
                        );
                    },
                  ),
                  const SizedBox(height: 16),
                ],

                // 4. Quick Log Rows (Diapers + Sleep + Adaptive Intake)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('Diapers', style: textTheme.titleMedium),
                            const Spacer(),
                            IconButton(
                              tooltip: 'Diaper details',
                              onPressed: () => showEventFormSheet(
                                context: context,
                                kind: EventKind.diaper,
                                trackingViewModel: trackingViewModel,
                                appViewModel: appViewModel,
                              ),
                              icon: Icon(
                                Icons.edit_note_rounded,
                                color: colors.inkSoft,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _QuickChipButton(
                                key: const Key('quick_diaper_wet'),
                                label: 'Wet',
                                tint: colors.sky,
                                onTap: () =>
                                    _quickLogDiaper(context, DiaperKind.wet),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _QuickChipButton(
                                key: const Key('quick_diaper_dirty'),
                                label: 'Dirty',
                                tint: colors.butter,
                                onTap: () =>
                                    _quickLogDiaper(context, DiaperKind.dirty),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _QuickChipButton(
                                key: const Key('quick_diaper_both'),
                                label: 'Both',
                                tint: colors.peach,
                                onTap: () =>
                                    _quickLogDiaper(context, DiaperKind.both),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton.tonalIcon(
                                key: const Key('quick_sleep_toggle'),
                                onPressed: () => _toggleSleep(context),
                                style: FilledButton.styleFrom(
                                  backgroundColor: summary.activeSleep != null
                                      ? colors.coral
                                      : colors.lilac,
                                  foregroundColor: summary.activeSleep != null
                                      ? colors.onCoral
                                      : colors.ink,
                                  minimumSize: const Size(48, 48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                icon: Icon(
                                  summary.activeSleep != null
                                      ? Icons.wb_sunny_rounded
                                      : Icons.bedtime_rounded,
                                  size: 20,
                                ),
                                label: Text(
                                  summary.activeSleep != null
                                      ? 'Wake up (${TrackingFormatters.formatTimer(summary.activeSleep!.elapsedAt())})'
                                      : 'Start sleep',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.outlined(
                              tooltip: 'Log past sleep',
                              onPressed: () => showEventFormSheet(
                                context: context,
                                kind: EventKind.sleep,
                                trackingViewModel: trackingViewModel,
                                appViewModel: appViewModel,
                              ),
                              style: IconButton.styleFrom(
                                minimumSize: const Size(48, 48),
                                side: BorderSide(color: colors.line),
                              ),
                              icon: const Icon(Icons.edit_calendar_rounded),
                            ),
                          ],
                        ),
                        if (showBottlesAndPump) ...[
                          const SizedBox(height: 14),
                          Text('Bottle & Pump', style: textTheme.titleMedium),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final ml in settings.volumeUnit ==
                                      VolumeUnit.oz
                                  ? const [59, 89, 118]
                                  : const [60, 90, 120])
                                _QuickChipButton(
                                  label: settings.volumeUnit == VolumeUnit.oz
                                      ? '${(ml / TrackingFormatters.mlPerOz).round()} oz'
                                      : '$ml ml',
                                  tint: colors.sky,
                                  onTap: () => _quickLogBottle(context, ml),
                                ),
                              _QuickChipButton(
                                label: 'Custom bottle',
                                tint: colors.surfaceSoft,
                                onTap: () => showEventFormSheet(
                                  context: context,
                                  kind: EventKind.bottle,
                                  trackingViewModel: trackingViewModel,
                                  appViewModel: appViewModel,
                                ),
                              ),
                              _QuickChipButton(
                                label: 'Pump',
                                tint: colors.lilac,
                                onTap: () => showEventFormSheet(
                                  context: context,
                                  kind: EventKind.pump,
                                  trackingViewModel: trackingViewModel,
                                  appViewModel: appViewModel,
                                ),
                              ),
                            ],
                          ),
                        ],
                        if (settings.trackSolids) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: _QuickChipButton(
                              label: 'Log solids',
                              tint: colors.sage,
                              onTap: () => showEventFormSheet(
                                context: context,
                                kind: EventKind.solid,
                                trackingViewModel: trackingViewModel,
                                appViewModel: appViewModel,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // 5. Today's Timeline Preview
                Text('Today', style: textTheme.titleLarge),
                const SizedBox(height: 10),
                if (todayEvents.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(
                        'No events logged today yet. Tap Left, Right, or a quick action above to start.',
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  )
                else
                  for (final event in todayEvents.take(8)) ...[
                    TimelineEventTile(
                      event: event,
                      volumeUnit: settings.volumeUnit,
                      growthUnit: settings.growthUnit,
                      onTap: () => showEventFormSheet(
                        context: context,
                        kind: event.kind,
                        trackingViewModel: trackingViewModel,
                        appViewModel: appViewModel,
                        editing: event,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _StatusStrip extends StatelessWidget {
  const _StatusStrip({required this.summary});

  final HomeStatusSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final activeFeed = summary.activeFeed;
    final lastFeed = summary.lastCompletedFeed;
    final feedValue = activeFeed != null
        ? TrackingFormatters.formatTimer(activeFeed.totalDuration())
        : (lastFeed?.endedAt != null
            ? TrackingFormatters.formatTimeAgo(lastFeed!.endedAt!)
            : 'None yet');
    final feedSub = activeFeed != null
        ? (activeFeed.isPaused
            ? 'Paused'
            : '${activeFeed.activeSide?.label ?? activeFeed.lastSide.label} side')
        : 'Start ${summary.recommendedNextSide.label}';

    final wetStr = summary.lastWetDiaper != null
        ? TrackingFormatters.formatTimeAgo(summary.lastWetDiaper!.loggedAt)
        : '—';
    final dirtyStr = summary.lastDirtyDiaper != null
        ? TrackingFormatters.formatTimeAgo(summary.lastDirtyDiaper!.loggedAt)
        : '—';

    final activeSleep = summary.activeSleep;
    final lastSleep = summary.lastCompletedSleep;
    final sleepValue = activeSleep != null
        ? TrackingFormatters.formatTimer(activeSleep.elapsedAt())
        : (lastSleep?.endedAt != null
            ? TrackingFormatters.formatCompactDuration(
                DateTime.now().toUtc().difference(lastSleep!.endedAt!),
              )
            : 'Awake');
    final split = summary.todaySleepSplit;
    final sleepSub = activeSleep != null
        ? 'Sleeping'
        : (split.total > Duration.zero
            ? 'Today ${TrackingFormatters.formatCompactDuration(split.total)}'
            : 'Wake window');

    return Row(
      children: [
        Expanded(
          child: _StatusCard(
            label: 'Feed',
            value: feedValue,
            sub: feedSub,
            tint: colors.peach,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatusCard(
            label: 'Diaper',
            value: 'W: $wetStr',
            sub: 'D: $dirtyStr',
            tint: colors.butter,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _StatusCard(
            label: 'Sleep',
            value: sleepValue,
            sub: sleepSub,
            tint: colors.lilac,
          ),
        ),
      ],
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.tint,
  });

  final String label;
  final String value;
  final String sub;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: textTheme.bodySmall),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium?.copyWith(
              fontSize: 15,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _NursingTimerCard extends StatelessWidget {
  const _NursingTimerCard({
    required this.summary,
    required this.onStart,
    required this.onSwitch,
    required this.onPauseResume,
    required this.onStop,
  });

  final HomeStatusSummary summary;
  final ValueChanged<FeedSide> onStart;
  final VoidCallback onSwitch;
  final VoidCallback onPauseResume;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    final active = summary.activeFeed;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: active == null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text('Nursing timer', style: textTheme.titleLarge),
                      const Spacer(),
                      Text(
                        'Start on ${summary.recommendedNextSide.label} next',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _SideStartButton(
                          key: const Key('nursing_start_left'),
                          side: FeedSide.left,
                          recommended:
                              summary.recommendedNextSide == FeedSide.left,
                          onTap: () => onStart(FeedSide.left),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SideStartButton(
                          key: const Key('nursing_start_right'),
                          side: FeedSide.right,
                          recommended:
                              summary.recommendedNextSide == FeedSide.right,
                          onTap: () => onStart(FeedSide.right),
                        ),
                      ),
                    ],
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        active.isPaused
                            ? 'Nursing paused'
                            : 'Nursing · ${active.activeSide?.label ?? active.lastSide.label}',
                        style: textTheme.titleMedium,
                      ),
                      const Spacer(),
                      Text(
                        'L ${TrackingFormatters.formatTimer(active.durationForSide(FeedSide.left))} · '
                        'R ${TrackingFormatters.formatTimer(active.durationForSide(FeedSide.right))}',
                        style: textTheme.bodySmall?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    TrackingFormatters.formatTimer(active.totalDuration()),
                    key: const Key('nursing_active_timer'),
                    textAlign: TextAlign.center,
                    style: textTheme.displaySmall?.copyWith(
                      fontSize: 40,
                      color: colors.timer,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('nursing_switch_button'),
                          onPressed: onSwitch,
                          child: Text(
                            'Switch to ${(active.activeSide ?? active.lastSide).opposite.label}',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          key: const Key('nursing_pause_button'),
                          onPressed: onPauseResume,
                          child: Text(active.isPaused ? 'Resume' : 'Pause'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    key: const Key('nursing_stop_button'),
                    onPressed: onStop,
                    child: const Text('Done'),
                  ),
                ],
              ),
      ),
    );
  }
}

class _SideStartButton extends StatelessWidget {
  const _SideStartButton({
    required this.side,
    required this.recommended,
    required this.onTap,
    super.key,
  });

  final FeedSide side;
  final bool recommended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    return FilledButton(
      onPressed: onTap,
      style: FilledButton.styleFrom(
        backgroundColor: recommended ? colors.coral : colors.surfaceSoft,
        foregroundColor: recommended ? colors.onCoral : colors.ink,
        side: BorderSide(color: recommended ? colors.coral : colors.line),
        minimumSize: const Size(48, 54),
      ),
      child: Text(side.label),
    );
  }
}

class _QuickChipButton extends StatelessWidget {
  const _QuickChipButton({
    required this.label,
    required this.tint,
    required this.onTap,
    super.key,
  });

  final String label;
  final Color tint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 68),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: tint,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.line),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.ink,
                fontWeight: FontWeight.w700,
              ),
        ),
      ),
    );
  }
}
