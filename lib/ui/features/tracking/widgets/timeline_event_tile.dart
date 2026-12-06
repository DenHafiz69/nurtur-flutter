import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/baby_profile.dart';
import '../../../../domain/models/tracking_events.dart';
import '../../../../domain/utils/tracking_formatters.dart';
import '../../../core/theme/nurtur_colors.dart';

/// Shared compact timeline row used on Home (Today preview) and History.
class TimelineEventTile extends StatelessWidget {
  const TimelineEventTile({
    required this.event,
    required this.volumeUnit,
    required this.growthUnit,
    required this.onTap,
    super.key,
  });

  final TimelineEvent event;
  final VolumeUnit volumeUnit;
  final GrowthUnit growthUnit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    final visual = _describe(colors);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: colors.line),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: visual.tint,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(visual.icon, color: colors.ink, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    visual.title,
                    style: textTheme.titleMedium?.copyWith(fontSize: 15),
                  ),
                  if (visual.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      visual.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              TrackingFormatters.formatClockTime(event.timestamp),
              style: textTheme.bodySmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  _EventVisual _describe(NurturColors colors) {
    switch (event.kind) {
      case EventKind.feed:
        final f = event.feed!;
        final l = TrackingFormatters.formatCompactDuration(
          f.durationForSide(FeedSide.left),
        );
        final r = TrackingFormatters.formatCompactDuration(
          f.durationForSide(FeedSide.right),
        );
        final total = TrackingFormatters.formatCompactDuration(
          f.totalDuration(),
        );
        final subtitle = f.isActive
            ? (f.isPaused ? 'Paused · $total' : 'Active · $total')
            : 'Total $total (L $l · R $r)${f.notes.isNotEmpty ? ' · ${f.notes}' : ''}';
        return _EventVisual(
          icon: Icons.child_care_rounded,
          tint: colors.peach,
          title: 'Nursing (${f.lastSide.label})',
          subtitle: subtitle,
        );
      case EventKind.diaper:
        final d = event.diaper!;
        final parts = <String>[
          if (d.color != StoolColor.none) d.color.label,
          if (d.consistency != StoolConsistency.none) d.consistency.label,
          if (d.notes.isNotEmpty) d.notes,
        ];
        return _EventVisual(
          icon: Icons.water_drop_rounded,
          tint: d.kind == DiaperKind.wet ? colors.sky : colors.butter,
          title: '${d.kind.label} diaper',
          subtitle: parts.join(' · '),
        );
      case EventKind.sleep:
        final s = event.sleep!;
        final dur = TrackingFormatters.formatCompactDuration(s.elapsedAt());
        final subtitle = s.isActive
            ? 'Sleeping · $dur'
            : '$dur${s.notes.isNotEmpty ? ' · ${s.notes}' : ''}';
        return _EventVisual(
          icon: Icons.bedtime_rounded,
          tint: colors.lilac,
          title: s.isActive ? 'Sleeping now' : 'Sleep',
          subtitle: subtitle,
        );
      case EventKind.bottle:
        final b = event.bottle!;
        final vol = TrackingFormatters.formatVolume(b.amountMl, volumeUnit);
        return _EventVisual(
          icon: Icons.local_drink_rounded,
          tint: colors.sky,
          title: 'Bottle · $vol',
          subtitle:
              '${b.milkType.label}${b.notes.isNotEmpty ? ' · ${b.notes}' : ''}',
        );
      case EventKind.pump:
        final p = event.pump!;
        final parts = <String>[
          p.side.label,
          if (p.amountMl > 0)
            TrackingFormatters.formatVolume(p.amountMl, volumeUnit),
          if (p.durationMinutes > 0) '${p.durationMinutes}m',
          if (p.notes.isNotEmpty) p.notes,
        ];
        return _EventVisual(
          icon: Icons.opacity_rounded,
          tint: colors.lilac,
          title: 'Pumping',
          subtitle: parts.join(' · '),
        );
      case EventKind.solid:
        final s = event.solid!;
        final parts = <String>[
          if (s.portion != SolidPortion.none) s.portion.label,
          if (s.reaction != SolidReaction.none) 'Reaction: ${s.reaction.label}',
          if (s.notes.isNotEmpty) s.notes,
        ];
        return _EventVisual(
          icon: Icons.restaurant_rounded,
          tint: colors.sage,
          title: 'Solids · ${s.food}',
          subtitle: parts.join(' · '),
        );
      case EventKind.growth:
        final g = event.growth!;
        final parts = <String>[
          if (g.weightG > 0)
            TrackingFormatters.formatWeight(g.weightG, growthUnit),
          if (g.heightMm > 0)
            TrackingFormatters.formatLength(g.heightMm, growthUnit),
          if (g.headMm > 0)
            'Head ${TrackingFormatters.formatLength(g.headMm, growthUnit)}',
          if (g.notes.isNotEmpty) g.notes,
        ];
        return _EventVisual(
          icon: Icons.straighten_rounded,
          tint: colors.surfaceSoft,
          title: 'Growth',
          subtitle: parts.join(' · '),
        );
    }
  }
}

class _EventVisual {
  const _EventVisual({
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final Color tint;
  final String title;
  final String subtitle;
}
