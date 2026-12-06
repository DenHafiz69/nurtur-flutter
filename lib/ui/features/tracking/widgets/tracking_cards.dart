import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/baby_profile.dart';
import '../../../../domain/models/tracking_events.dart';
import '../../../../domain/utils/tracking_formatters.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../../../core/widgets/mascot_avatar.dart';

/// Shared greeting + baby profile header + Last feed pill used on Home & History.
class NurturBabyHeader extends StatelessWidget {
  const NurturBabyHeader({
    required this.profile,
    required this.summary,
    required this.onToggleTheme,
    super.key,
  });

  final BabyProfile? profile;
  final HomeStatusSummary summary;
  final VoidCallback onToggleTheme;

  static String greeting(DateTime now) {
    if (now.hour < 12) return 'Good morning';
    if (now.hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  static String format12Hour(DateTime utcTime) {
    final local = utcTime.toLocal();
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final mm = local.minute.toString().padLeft(2, '0');
    final suffix = local.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$mm $suffix';
  }

  static String formatFullDayHeading(DateTime utcTime, [DateTime? nowLocal]) {
    final local = utcTime.toLocal();
    final now = (nowLocal ?? DateTime.now()).toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';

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
    return '${weekdays[local.weekday - 1]}, ${months[local.month - 1]} ${local.day}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    final isNight = Theme.of(context).brightness == Brightness.dark;
    final now = DateTime.now();

    final ageText = profile?.formattedAge(now) ?? '';
    final genderText = profile?.gender.label ?? '';
    final subtitleParts = <String>[
      if (ageText.isNotEmpty) '$ageText old',
      if (genderText.isNotEmpty) genderText,
    ];

    final activeFeed = summary.activeFeed;
    final lastFeed = summary.lastCompletedFeed;
    final lastPillText = activeFeed != null
        ? 'Active: ${activeFeed.activeSide?.label ?? activeFeed.lastSide.label} · ${TrackingFormatters.formatTimer(activeFeed.totalDuration())}'
        : (lastFeed?.endedAt != null
            ? 'Last: ${lastFeed!.lastSide.label} · ${TrackingFormatters.formatTimeAgo(lastFeed.endedAt!)}'
            : 'Tap + on Home to log your first feed');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                  Text(greeting(now), style: textTheme.bodySmall),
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
              onPressed: onToggleTheme,
              tooltip:
                  isNight ? 'Switch to Day theme' : 'Switch to Night theme',
              style: IconButton.styleFrom(
                backgroundColor: colors.surface,
                foregroundColor: colors.ink,
                side: BorderSide(color: colors.line),
                minimumSize: const Size(48, 48),
                shape: const CircleBorder(),
              ),
              icon: Icon(
                isNight ? Icons.wb_sunny_outlined : Icons.wb_sunny_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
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
      ],
    );
  }
}

/// Reusable white Breastfeed daily summary card with count badge and TOTAL/LEFT/RIGHT.
class BreastfeedSummaryCard extends StatelessWidget {
  const BreastfeedSummaryCard({
    required this.feedCount,
    required this.leftTotal,
    required this.rightTotal,
    this.onTap,
    super.key,
  });

  final int feedCount;
  final Duration leftTotal;
  final Duration rightTotal;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    final total = leftTotal + rightTotal;

    final content = Padding(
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
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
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
                child: _MetricCol(
                  label: 'TOTAL',
                  value: TrackingFormatters.formatCompactDuration(total),
                ),
              ),
              Expanded(
                child: _MetricCol(
                  label: 'LEFT',
                  value: TrackingFormatters.formatCompactDuration(leftTotal),
                ),
              ),
              Expanded(
                child: _MetricCol(
                  label: 'RIGHT',
                  value: TrackingFormatters.formatCompactDuration(rightTotal),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: colors.line),
      ),
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(22),
              child: content,
            )
          : content,
    );
  }
}

class _MetricCol extends StatelessWidget {
  const _MetricCol({required this.label, required this.value});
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
          style: textTheme.bodySmall?.copyWith(fontSize: 11, letterSpacing: 0.4),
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

/// Reusable white event card row with circular icon, 12-hour time, Edit & Delete.
class EventCardRow extends StatelessWidget {
  const EventCardRow({
    required this.event,
    required this.volumeUnit,
    required this.growthUnit,
    required this.onEdit,
    required this.onDelete,
    super.key,
  });

  final TimelineEvent event;
  final VolumeUnit volumeUnit;
  final GrowthUnit growthUnit;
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
                    '${NurturBabyHeader.format12Hour(event.timestamp)} · ${info.title}',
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
            _SquareIconBtn(
              icon: Icons.edit_outlined,
              tooltip: 'Edit',
              bg: colors.surfaceSoft,
              fg: colors.inkSoftStrong,
              onTap: onEdit,
            ),
            const SizedBox(width: 6),
            _SquareIconBtn(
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
          subtitle: parts.isEmpty ? f.lastSide.label : parts.join(' · '),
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
            ? '${NurturBabyHeader.format12Hour(s.startedAt)}–${NurturBabyHeader.format12Hour(s.endedAt!)}'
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

class _SquareIconBtn extends StatelessWidget {
  const _SquareIconBtn({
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
