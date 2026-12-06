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

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    required this.appViewModel,
    required this.trackingViewModel,
    super.key,
  });

  final AppViewModel appViewModel;
  final TrackingViewModel trackingViewModel;

  String _greeting(DateTime now) {
    if (now.hour < 12) return 'Good morning';
    if (now.hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String _formatFullDate(DateTime now) {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${weekdays[now.weekday - 1]}, ${months[now.month - 1]} ${now.day}';
  }

  String _format12Hour(DateTime utcTime) {
    final local = utcTime.toLocal();
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final mm = local.minute.toString().padLeft(2, '0');
    final suffix = local.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$mm $suffix';
  }

  Future<void> _deleteEvent(BuildContext context, TimelineEvent event) async {
    HapticFeedback.lightImpact();
    await trackingViewModel.softDelete(event.kind, event.id);
    if (!context.mounted) return;
    showUndoDeleteSnackBar(
      context: context,
      trackingViewModel: trackingViewModel,
      kind: event.kind,
      id: event.id,
      label: event.kind.label,
    );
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
        final now = DateTime.now();

        // Today's summary stats
        var feedCount = 0;
        var leftTotal = Duration.zero;
        var rightTotal = Duration.zero;
        var diaperCount = 0;
        for (final e in todayEvents) {
          if (e.kind == EventKind.feed && e.feed != null) {
            feedCount++;
            leftTotal += e.feed!.durationForSide(FeedSide.left);
            rightTotal += e.feed!.durationForSide(FeedSide.right);
          } else if (e.kind == EventKind.diaper) {
            diaperCount++;
          }
        }
        final totalNursing = leftTotal + rightTotal;
        final sleepTotal = summary.todaySleepSplit.total;

        // Last feed pill copy
        final lastFeed = summary.lastCompletedFeed;
        final activeFeed = summary.activeFeed;
        final lastPillText = activeFeed != null
            ? 'Active: ${activeFeed.activeSide?.label ?? activeFeed.lastSide.label} · ${TrackingFormatters.formatTimer(activeFeed.totalDuration())}'
            : (lastFeed?.endedAt != null
                ? 'Last: ${lastFeed!.lastSide.label} · ${TrackingFormatters.formatTimeAgo(lastFeed.endedAt!)}'
                : 'Tap + to log your first feed');

        final ageText = profile?.formattedAge(now) ?? '';
        final genderText = profile?.gender.label ?? '';
        final subtitleParts = <String>[
          if (ageText.isNotEmpty) '$ageText old',
          if (genderText.isNotEmpty) genderText,
        ];

        return SafeArea(
          child: RefreshIndicator(
            onRefresh: trackingViewModel.refreshAll,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 96),
              children: [
                // 1. Header
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    MascotAvatar(
                      mascot: profile?.mascot ?? MascotKind.pip,
                      size: 52,
                      borderRadius: 18,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _greeting(now),
                            style: textTheme.bodySmall,
                          ),
                          Text(
                            profile?.name ?? 'Baby',
                            style: textTheme.headlineMedium,
                          ),
                          if (subtitleParts.isNotEmpty)
                            Text(
                              subtitleParts.join(' · '),
                              style: textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const Key('home_theme_toggle'),
                      onPressed: () =>
                          appViewModel.toggleDayNight(isCurrentlyDark: isNight),
                      tooltip: isNight
                          ? 'Switch to Day theme'
                          : 'Switch to Night theme',
                      style: IconButton.styleFrom(
                        backgroundColor: colors.surface,
                        foregroundColor: colors.ink,
                        side: BorderSide(color: colors.line),
                        minimumSize: const Size(48, 48),
                        shape: const CircleBorder(),
                      ),
                      icon: Icon(
                        isNight
                            ? Icons.wb_sunny_outlined
                            : Icons.wb_sunny_rounded,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // 2. Last Feed Pill
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: colors.peach,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      lastPillText,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.ink,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // 3. Tall 3-Card Status Strip (NURSING, DIAPER, SLEEP)
                _TallStatusStrip(
                  summary: summary,
                  format12Hour: _format12Hour,
                ),

                // Active timer control banner ONLY while nursing or sleep is running
                if (summary.activeFeed != null) ...[
                  const SizedBox(height: 14),
                  _ActiveFeedBanner(
                    feed: summary.activeFeed!,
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
                          const SnackBar(
                            content: Text('Nursing session saved'),
                          ),
                        );
                    },
                  ),
                ],
                if (summary.activeSleep != null) ...[
                  const SizedBox(height: 14),
                  _ActiveSleepBanner(
                    sleep: summary.activeSleep!,
                    onWakeUp: () async {
                      HapticFeedback.mediumImpact();
                      await trackingViewModel.toggleSleep();
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context)
                        ..clearSnackBars()
                        ..showSnackBar(
                          const SnackBar(content: Text('Sleep session saved')),
                        );
                    },
                  ),
                ],

                const SizedBox(height: 22),

                // 4. Today Header + Date
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text('Today', style: textTheme.titleLarge),
                    const Spacer(),
                    Text(
                      _formatFullDate(now),
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // 5. Breastfeed Summary Card
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                    side: BorderSide(color: colors.line),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: colors.peach,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.water_drop_outlined,
                                color: colors.coral,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Text('Breastfeed', style: textTheme.titleLarge),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: colors.butter,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '$feedCount',
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.ink,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _MetricColumn(
                                label: 'TOTAL',
                                value: TrackingFormatters.formatCompactDuration(
                                  totalNursing,
                                ),
                              ),
                            ),
                            Expanded(
                              child: _MetricColumn(
                                label: 'LEFT',
                                value: TrackingFormatters.formatCompactDuration(
                                  leftTotal,
                                ),
                              ),
                            ),
                            Expanded(
                              child: _MetricColumn(
                                label: 'RIGHT',
                                value: TrackingFormatters.formatCompactDuration(
                                  rightTotal,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Subtle daily recap line
                Text(
                  '${diaperCount == 1 ? '1 diaper' : '$diaperCount diapers'} · '
                  '${TrackingFormatters.formatCompactDuration(sleepTotal)} sleep',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 14),

                // 6. Today's Event Cards with inline Edit & Delete
                if (todayEvents.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(
                        'No entries logged today yet. Tap the + button below to start a timer or log instantly.',
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  )
                else
                  for (final event in todayEvents) ...[
                    _HomeEventCard(
                      event: event,
                      volumeUnit: settings.volumeUnit,
                      growthUnit: settings.growthUnit,
                      format12Hour: _format12Hour,
                      onEdit: () => showEventFormSheet(
                        context: context,
                        kind: event.kind,
                        trackingViewModel: trackingViewModel,
                        appViewModel: appViewModel,
                        editing: event,
                      ),
                      onDelete: () => _deleteEvent(context, event),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TallStatusStrip extends StatelessWidget {
  const _TallStatusStrip({
    required this.summary,
    required this.format12Hour,
  });

  final HomeStatusSummary summary;
  final String Function(DateTime) format12Hour;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;

    final activeFeed = summary.activeFeed;
    final lastFeed = summary.lastCompletedFeed;
    final nursingMain = activeFeed != null
        ? TrackingFormatters.formatTimer(activeFeed.totalDuration())
        : (lastFeed?.endedAt != null
            ? TrackingFormatters.formatTimeAgo(lastFeed!.endedAt!)
            : 'None yet');
    final nursingSub = activeFeed != null
        ? '${activeFeed.activeSide?.label ?? activeFeed.lastSide.label} side'
        : (lastFeed != null
            ? '${lastFeed.lastSide.label} side'
            : 'Next: ${summary.recommendedNextSide.label}');

    final wet = summary.lastWetDiaper;
    final dirty = summary.lastDirtyDiaper;
    final latestDiaper = (wet != null && dirty != null)
        ? (wet.loggedAt.isAfter(dirty.loggedAt) ? wet : dirty)
        : (wet ?? dirty);
    final diaperMain = latestDiaper != null
        ? TrackingFormatters.formatTimeAgo(latestDiaper.loggedAt)
        : 'None yet';
    final diaperLine1 = latestDiaper?.kind.label ?? 'Ready';
    final diaperLine2 = dirty != null && latestDiaper != dirty
        ? 'Dirty · ${TrackingFormatters.formatTimeAgo(dirty.loggedAt)}'
        : (wet != null && latestDiaper != wet
            ? 'Wet · ${TrackingFormatters.formatTimeAgo(wet.loggedAt)}'
            : '');

    final activeSleep = summary.activeSleep;
    final lastSleep = summary.lastCompletedSleep;
    final sleepMain = activeSleep != null
        ? TrackingFormatters.formatTimer(activeSleep.elapsedAt())
        : (lastSleep?.endedAt != null
            ? TrackingFormatters.formatCompactDuration(
                DateTime.now().toUtc().difference(lastSleep!.endedAt!),
              )
            : 'Awake');
    final sleepLine1 = activeSleep != null ? 'Sleeping' : 'Awake';
    final sleepLine2 = activeSleep != null
        ? 'since ${format12Hour(activeSleep.startedAt)}'
        : (lastSleep?.endedAt != null
            ? 'since ${format12Hour(lastSleep!.endedAt!)}'
            : '');

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _TallCard(
              tint: colors.peach,
              icon: Icons.water_drop_outlined,
              iconColor: colors.coral,
              category: 'NURSING',
              headline: nursingMain,
              line1: nursingSub,
              line2: '',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _TallCard(
              tint: colors.butter,
              icon: Icons.baby_changing_station_rounded,
              iconColor: colors.ink,
              category: 'DIAPER',
              headline: diaperMain,
              line1: diaperLine1,
              line2: diaperLine2,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _TallCard(
              tint: activeSleep != null ? colors.lilac : colors.sage,
              icon: activeSleep != null
                  ? Icons.bedtime_outlined
                  : Icons.wb_sunny_outlined,
              iconColor: colors.ink,
              category: 'SLEEP',
              headline: sleepMain,
              line1: sleepLine1,
              line2: sleepLine2,
            ),
          ),
        ],
      ),
    );
  }
}

class _TallCard extends StatelessWidget {
  const _TallCard({
    required this.tint,
    required this.icon,
    required this.iconColor,
    required this.category,
    required this.headline,
    required this.line1,
    required this.line2,
  });

  final Color tint;
  final IconData icon;
  final Color iconColor;
  final String category;
  final String headline;
  final String line1;
  final String line2;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colors.line.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: colors.surface,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 16, color: iconColor),
          ),
          const SizedBox(height: 10),
          Text(
            category,
            style: textTheme.bodySmall?.copyWith(
              fontSize: 10,
              letterSpacing: 0.5,
              color: colors.inkSoftStrong,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            headline,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium?.copyWith(
              fontSize: 15,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            line1,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              fontSize: 12,
              color: colors.inkSoftStrong,
            ),
          ),
          if (line2.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              line2,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                fontSize: 11,
                color: colors.inkSoft,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ActiveFeedBanner extends StatelessWidget {
  const _ActiveFeedBanner({
    required this.feed,
    required this.onSwitch,
    required this.onPauseResume,
    required this.onStop,
  });

  final FeedRecord feed;
  final VoidCallback onSwitch;
  final VoidCallback onPauseResume;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  feed.isPaused
                      ? 'Nursing paused'
                      : 'Nursing · ${feed.activeSide?.label ?? feed.lastSide.label}',
                  style: textTheme.titleMedium,
                ),
                const Spacer(),
                Text(
                  TrackingFormatters.formatTimer(feed.totalDuration()),
                  style: textTheme.titleLarge?.copyWith(
                    color: colors.timer,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onSwitch,
                    child: Text(
                      'Switch ${(feed.activeSide ?? feed.lastSide).opposite.label}',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onPauseResume,
                    child: Text(feed.isPaused ? 'Resume' : 'Pause'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: onStop,
                    child: const Text('Done'),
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

class _ActiveSleepBanner extends StatelessWidget {
  const _ActiveSleepBanner({
    required this.sleep,
    required this.onWakeUp,
  });

  final SleepRecord sleep;
  final VoidCallback onWakeUp;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    return Card(
      color: colors.lilac,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(Icons.bedtime_rounded, color: colors.ink),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Sleeping · ${TrackingFormatters.formatTimer(sleep.elapsedAt())}',
                style: textTheme.titleMedium?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            FilledButton(
              onPressed: onWakeUp,
              child: const Text('Wake up'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(
            fontSize: 11,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: textTheme.titleMedium?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _HomeEventCard extends StatelessWidget {
  const _HomeEventCard({
    required this.event,
    required this.volumeUnit,
    required this.growthUnit,
    required this.format12Hour,
    required this.onEdit,
    required this.onDelete,
  });

  final TimelineEvent event;
  final VolumeUnit volumeUnit;
  final GrowthUnit growthUnit;
  final String Function(DateTime) format12Hour;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    final info = _describe(colors);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: colors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: info.tint,
                shape: BoxShape.circle,
              ),
              child: Icon(info.icon, color: info.iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${format12Hour(event.timestamp)} · ${info.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.titleMedium?.copyWith(fontSize: 15),
                  ),
                  if (info.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      info.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            _ActionSquareButton(
              icon: Icons.edit_outlined,
              tooltip: 'Edit',
              bg: colors.surfaceSoft,
              fg: colors.inkSoftStrong,
              onTap: onEdit,
            ),
            const SizedBox(width: 6),
            _ActionSquareButton(
              icon: Icons.delete_outline_rounded,
              tooltip: 'Delete',
              bg: colors.surface,
              fg: colors.danger,
              onTap: onDelete,
            ),
          ],
        ),
      ),
    );
  }

  ({IconData icon, Color tint, Color iconColor, String title, String subtitle})
      _describe(NurturColors colors) {
    switch (event.kind) {
      case EventKind.feed:
        final f = event.feed!;
        final l = f.durationForSide(FeedSide.left);
        final r = f.durationForSide(FeedSide.right);
        final parts = <String>[
          if (l > Duration.zero)
            'L ${TrackingFormatters.formatCompactDuration(l)}',
          if (r > Duration.zero)
            'R ${TrackingFormatters.formatCompactDuration(r)}',
        ];
        return (
          icon: Icons.water_drop_outlined,
          tint: colors.peach,
          iconColor: colors.coral,
          title: 'Nursed',
          subtitle: parts.isEmpty
              ? f.lastSide.label
              : parts.join(' · '),
        );
      case EventKind.diaper:
        final d = event.diaper!;
        return (
          icon: Icons.baby_changing_station_rounded,
          tint: d.kind == DiaperKind.wet ? colors.sky : colors.butter,
          iconColor: colors.ink,
          title: '${d.kind.label} diaper',
          subtitle: d.notes,
        );
      case EventKind.sleep:
        final s = event.sleep!;
        final dur = TrackingFormatters.formatCompactDuration(s.elapsedAt());
        final range = s.endedAt != null
            ? '${format12Hour(s.startedAt)}–${format12Hour(s.endedAt!)}'
            : 'Sleeping now';
        return (
          icon: Icons.bedtime_outlined,
          tint: colors.lilac,
          iconColor: colors.ink,
          title: 'Slept',
          subtitle: '$dur · $range',
        );
      case EventKind.bottle:
        final b = event.bottle!;
        return (
          icon: Icons.local_drink_outlined,
          tint: colors.sky,
          iconColor: colors.ink,
          title: 'Bottle',
          subtitle:
              '${TrackingFormatters.formatVolume(b.amountMl, volumeUnit)} · ${b.milkType.label}',
        );
      case EventKind.pump:
        final p = event.pump!;
        return (
          icon: Icons.opacity_rounded,
          tint: colors.lilac,
          iconColor: colors.ink,
          title: 'Pumped',
          subtitle:
              '${p.side.label} · ${TrackingFormatters.formatVolume(p.amountMl, volumeUnit)}',
        );
      case EventKind.solid:
        final s = event.solid!;
        return (
          icon: Icons.restaurant_rounded,
          tint: colors.sage,
          iconColor: colors.ink,
          title: 'Solids',
          subtitle: s.food,
        );
      case EventKind.growth:
        final g = event.growth!;
        return (
          icon: Icons.straighten_rounded,
          tint: colors.surfaceSoft,
          iconColor: colors.ink,
          title: 'Growth',
          subtitle: g.weightG > 0
              ? TrackingFormatters.formatWeight(g.weightG, growthUnit)
              : TrackingFormatters.formatLength(g.heightMm, growthUnit),
        );
    }
  }
}

class _ActionSquareButton extends StatelessWidget {
  const _ActionSquareButton({
    required this.icon,
    required this.tooltip,
    required this.bg,
    required this.fg,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final Color bg;
  final Color fg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: colors.line),
          ),
          child: Icon(icon, size: 18, color: fg),
        ),
      ),
    );
  }
}
