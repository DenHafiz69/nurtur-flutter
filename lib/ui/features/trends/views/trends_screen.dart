import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/period_repository.dart';
import '../../../../domain/data/who_growth_standards.dart';
import '../../../../domain/models/baby_profile.dart';
import '../../../../domain/models/trends_models.dart';
import '../../../../domain/utils/tracking_formatters.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../../app_state/app_view_model.dart';
import '../view_models/trends_view_model.dart';
import '../widgets/period_form_sheet.dart';
import '../widgets/trends_charts.dart';

class TrendsScreen extends StatelessWidget {
  const TrendsScreen({
    required this.appViewModel,
    required this.trendsViewModel,
    super.key,
  });

  final AppViewModel appViewModel;
  final TrendsViewModel trendsViewModel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: Listenable.merge([appViewModel, trendsViewModel]),
      builder: (context, _) {
        final settings = appViewModel.settings;
        final showMotherToggle = settings.trackPeriods;
        final mode = trendsViewModel.viewMode;

        return SafeArea(
          child: RefreshIndicator(
            onRefresh: trendsViewModel.refresh,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                Row(
                  children: [
                    Text('Trends', style: textTheme.headlineMedium),
                    const Spacer(),
                    SegmentedButton<TrendsRange>(
                      showSelectedIcon: false,
                      segments: [
                        for (final r in TrendsRange.values)
                          ButtonSegment(value: r, label: Text(r.label)),
                      ],
                      selected: {trendsViewModel.range},
                      onSelectionChanged: (s) =>
                          trendsViewModel.setRange(s.first),
                    ),
                  ],
                ),
                if (showMotherToggle) ...[
                  const SizedBox(height: 14),
                  SegmentedButton<TrendsViewMode>(
                    key: const Key('trends_view_switcher'),
                    segments: const [
                      ButtonSegment(
                        value: TrendsViewMode.baby,
                        label: Text('Baby\'s View'),
                      ),
                      ButtonSegment(
                        value: TrendsViewMode.mother,
                        label: Text('Mother\'s View'),
                      ),
                    ],
                    selected: {mode},
                    onSelectionChanged: (s) =>
                        trendsViewModel.setViewMode(s.first),
                  ),
                ],
                const SizedBox(height: 16),
                if (mode == TrendsViewMode.baby)
                  _BabyTrendsBody(
                    settings: settings,
                    viewModel: trendsViewModel,
                  )
                else
                  _MotherTrendsBody(
                    settings: settings,
                    viewModel: trendsViewModel,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BabyTrendsBody extends StatelessWidget {
  const _BabyTrendsBody({required this.settings, required this.viewModel});

  final AppSettings settings;
  final TrendsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    final snap = viewModel.babySnapshot;
    if (snap == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final totalNursingMins =
        (snap.leftNursingSeconds + snap.rightNursingSeconds) ~/ 60;
    final leftPct = (snap.leftNursingRatio * 100).round();
    final rightPct = 100 - leftPct;

    final totalWet = snap.dailyDiapers.fold(0, (a, b) => a + b.totalWet);
    final totalDirty = snap.dailyDiapers.fold(0, (a, b) => a + b.totalDirty);
    final avgWet = (totalWet / snap.range.days).toStringAsFixed(1);
    final avgDirty = (totalDirty / snap.range.days).toStringAsFixed(1);

    final metric = viewModel.growthMetric;
    final points = snap.pointsFor(metric);
    final gender = settings.profile?.gender ?? BabyGender.girl;
    String? latestGrowthBadge;
    if (points.isNotEmpty) {
      final latest = points.last;
      final pct = WhoGrowthStandards.estimatePercentile(
        gender: gender,
        metric: metric,
        ageMonths: latest.ageMonths,
        valueMetric: latest.valueMetric,
      );
      final formattedVal = metric == GrowthMetric.weight
          ? TrackingFormatters.formatWeight(
              (latest.valueMetric * 1000).round(),
              settings.growthUnit,
            )
          : TrackingFormatters.formatLength(
              (latest.valueMetric * 10).round(),
              settings.growthUnit,
            );
      latestGrowthBadge =
          '$formattedVal · ${WhoGrowthStandards.formatPercentileLabel(pct)}';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Sleep Summary & Stacked Daily Bar Chart
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Sleep summary', style: textTheme.titleLarge),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _KpiTile(
                          label: 'Avg / day',
                          value: TrackingFormatters.formatCompactDuration(
                            snap.avgSleepPerDay,
                          ),
                          tint: colors.lilac,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _KpiTile(
                          label: 'Longest night',
                          value: TrackingFormatters.formatCompactDuration(
                            snap.longestNightStretch,
                          ),
                          tint: colors.surfaceSoft,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _KpiTile(
                          label: 'Avg wake',
                          value: TrackingFormatters.formatCompactDuration(
                            snap.avgWakeWindow,
                          ),
                          tint: colors.sky,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SleepStackedBarChart(
                  buckets: snap.dailySleep,
                  avgPerDay: snap.avgSleepPerDay,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 2. 24-Hour Pattern Strip
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('24-hour pattern', style: textTheme.titleLarge),
                const SizedBox(height: 12),
                Pattern24hStripChart(days: snap.patternDays),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 3. Milk & Feeding Trends + L/R Balance Bar
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Milk & feeding', style: textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                  'Total nursing: ${totalNursingMins}m across ${snap.range.label}',
                  style: textTheme.bodyMedium,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text('L $leftPct%', style: textTheme.bodySmall),
                    const Spacer(),
                    Text('R $rightPct%', style: textTheme.bodySmall),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    height: 12,
                    child: Row(
                      children: [
                        Expanded(
                          flex: leftPct.clamp(1, 99),
                          child: Container(color: colors.coral),
                        ),
                        Expanded(
                          flex: rightPct.clamp(1, 99),
                          child: Container(color: colors.peach),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 4. Diaper Summary
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Diapers', style: textTheme.titleLarge),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _KpiTile(
                        label: 'Wet / day',
                        value: avgWet,
                        tint: colors.sky,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _KpiTile(
                        label: 'Dirty / day',
                        value: avgDirty,
                        tint: colors.butter,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),

        // 5. Solids Summary (when enabled)
        if (settings.trackSolids) ...[
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Solids', style: textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(
                    snap.solidsSummary.totalEntries == 0
                        ? 'No solids logged in this window.'
                        : '${snap.solidsSummary.totalEntries} entries · Recent: ${snap.solidsSummary.recentFoods.join(', ')}',
                    style: textTheme.bodyMedium,
                  ),
                  if (snap.solidsSummary.flaggedReactions.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Flagged reactions: ${snap.solidsSummary.flaggedReactions.join(', ')}',
                      style: textTheme.bodySmall?.copyWith(color: colors.danger),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],

        // 6. Growth Curves (WHO Child Growth Standards)
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('WHO growth curves', style: textTheme.titleLarge),
                    const Spacer(),
                    if (latestGrowthBadge != null)
                      Text(latestGrowthBadge, style: textTheme.bodySmall),
                  ],
                ),
                const SizedBox(height: 10),
                SegmentedButton<GrowthMetric>(
                  showSelectedIcon: false,
                  segments: [
                    for (final m in GrowthMetric.values)
                      ButtonSegment(value: m, label: Text(m.label)),
                  ],
                  selected: {metric},
                  onSelectionChanged: (s) =>
                      viewModel.setGrowthMetric(s.first),
                ),
                const SizedBox(height: 14),
                WhoGrowthChart(
                  gender: gender,
                  metric: metric,
                  points: points,
                ),
                const SizedBox(height: 6),
                Text(
                  'Informational WHO reference bands (P3, P15, P50, P85, P97).',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MotherTrendsBody extends StatelessWidget {
  const _MotherTrendsBody({required this.settings, required this.viewModel});

  final AppSettings settings;
  final TrendsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    final snap = viewModel.motherSnapshot;
    if (snap == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final cycle = snap.cycleSummary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Monthly Cycle Calendar
        CycleCalendarCard(
          month: viewModel.calendarMonth,
          summary: cycle,
          onPrevMonth: () => viewModel.changeCalendarMonth(-1),
          onNextMonth: () => viewModel.changeCalendarMonth(1),
        ),
        const SizedBox(height: 14),

        // 2. Cycle & Period Summary Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Cycle summary', style: textTheme.titleLarge),
                const SizedBox(height: 12),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _KpiTile(
                          label: 'Cycle day',
                          value: cycle.currentCycleDay != null
                              ? 'Day ${cycle.currentCycleDay}'
                              : '—',
                          tint: colors.peach,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _KpiTile(
                          label: 'Avg period',
                          value: '${cycle.averagePeriodLengthDays}d',
                          tint: colors.surfaceSoft,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _KpiTile(
                          label: 'Avg cycle',
                          value: '${cycle.averageCycleLengthDays}d',
                          tint: colors.sage,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  key: const Key('mother_period_cta'),
                  onPressed: () async {
                    if (cycle.activePeriod != null) {
                      await viewModel.endPeriodToday();
                    } else {
                      await viewModel.startPeriodToday();
                    }
                  },
                  child: Text(
                    cycle.activePeriod != null
                        ? 'End period today'
                        : 'Start period today',
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => showPeriodFormSheet(
                    context: context,
                    viewModel: viewModel,
                  ),
                  child: const Text('Log past period'),
                ),
                if (cycle.periods.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Text('Recent periods', style: textTheme.titleMedium),
                  const SizedBox(height: 6),
                  for (final p in cycle.periods.take(5))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        p.isActive
                            ? '${p.startDate} · Ongoing'
                            : '${p.startDate} to ${p.endDate}',
                      ),
                      subtitle: p.notes.isNotEmpty ? Text(p.notes) : null,
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => showPeriodFormSheet(
                        context: context,
                        viewModel: viewModel,
                        editing: p,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 3. Pumping & Supply Card with Period Day Markers
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Pumping & supply', style: textTheme.titleLarge),
                const SizedBox(height: 8),
                Text(
                  'Coral markers highlight period days alongside daily pumping or nursing output.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                for (final d in snap.dailySupply.reversed.take(7))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: snap.periodDateStrings.contains(
                                    PeriodRepository.formatYmd(d.dayLocal))
                                ? colors.coral
                                : colors.line,
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 48,
                          child: Text(
                            '${d.dayLocal.month}/${d.dayLocal.day}',
                            style: textTheme.bodySmall,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            d.pumpMl > 0
                                ? '${TrackingFormatters.formatVolume(d.pumpMl, settings.volumeUnit)} pumped · ${d.nursingMinutes}m nursing'
                                : '${d.nursingMinutes}m nursing',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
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
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
