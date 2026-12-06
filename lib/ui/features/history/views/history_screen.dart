import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/baby_profile.dart';
import '../../../../domain/models/tracking_events.dart';
import '../../../../domain/utils/tracking_formatters.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../../app_state/app_view_model.dart';
import '../../quick_log/views/event_form_sheet.dart';
import '../../tracking/view_models/tracking_view_model.dart';
import '../../tracking/widgets/tracking_cards.dart';

/// Unified reverse-chronological History grouped into collapsible day summaries.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    required this.appViewModel,
    required this.trackingViewModel,
    super.key,
  });

  final AppViewModel appViewModel;
  final TrackingViewModel trackingViewModel;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final Set<String> _expandedDays = <String>{};

  void _toggleDay(String dayKey) {
    setState(() {
      if (_expandedDays.contains(dayKey)) {
        _expandedDays.remove(dayKey);
      } else {
        _expandedDays.add(dayKey);
      }
    });
  }

  Future<void> _deleteEvent(BuildContext context, TimelineEvent event) async {
    HapticFeedback.lightImpact();
    await widget.trackingViewModel.softDelete(event.kind, event.id);
    if (!context.mounted) return;
    showUndoDeleteSnackBar(
      context: context,
      trackingViewModel: widget.trackingViewModel,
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
      listenable: Listenable.merge([
        widget.appViewModel,
        widget.trackingViewModel,
      ]),
      builder: (context, _) {
        final settings = widget.appViewModel.settings;
        final summary = widget.trackingViewModel.summary;
        final events = widget.trackingViewModel.historyEvents;

        // Group events by local calendar day heading while preserving order.
        final grouped = <String, List<TimelineEvent>>{};
        for (final event in events) {
          final heading =
              NurturBabyHeader.formatFullDayHeading(event.timestamp);
          grouped.putIfAbsent(heading, () => []).add(event);
        }

        return SafeArea(
          child: RefreshIndicator(
            onRefresh: widget.trackingViewModel.refreshAll,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
              children: [
                NurturBabyHeader(
                  profile: settings.profile,
                  summary: summary,
                  onToggleTheme: () => widget.appViewModel.toggleDayNight(
                    isCurrentlyDark:
                        Theme.of(context).brightness == Brightness.dark,
                  ),
                ),
                const SizedBox(height: 18),
                Text('History', style: textTheme.headlineMedium),
                const SizedBox(height: 2),
                Text(
                  'Every feed, diaper, and sleep.',
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 18),
                if (grouped.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'No logged events yet.',
                        style: textTheme.bodyMedium,
                      ),
                    ),
                  )
                else
                  for (final entry in grouped.entries) ...[
                    _CollapsibleDaySection(
                      dayHeading: entry.key,
                      events: entry.value,
                      isExpanded: _expandedDays.contains(entry.key),
                      onToggle: () => _toggleDay(entry.key),
                      volumeUnit: settings.volumeUnit,
                      growthUnit: settings.growthUnit,
                      onEdit: (event) => showEventFormSheet(
                        context: context,
                        kind: event.kind,
                        trackingViewModel: widget.trackingViewModel,
                        appViewModel: widget.appViewModel,
                        editing: event,
                      ),
                      onDelete: (event) => _deleteEvent(context, event),
                    ),
                    const SizedBox(height: 18),
                  ],
                if (widget.trackingViewModel.hasMoreHistory)
                  OutlinedButton(
                    onPressed: widget.trackingViewModel.loadMoreHistory,
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: colors.line),
                    ),
                    child: const Text('Load earlier days'),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CollapsibleDaySection extends StatelessWidget {
  const _CollapsibleDaySection({
    required this.dayHeading,
    required this.events,
    required this.isExpanded,
    required this.onToggle,
    required this.volumeUnit,
    required this.growthUnit,
    required this.onEdit,
    required this.onDelete,
  });

  final String dayHeading;
  final List<TimelineEvent> events;
  final bool isExpanded;
  final VoidCallback onToggle;
  final VolumeUnit volumeUnit;
  final GrowthUnit growthUnit;
  final ValueChanged<TimelineEvent> onEdit;
  final ValueChanged<TimelineEvent> onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;

    var feedCount = 0;
    var leftTotal = Duration.zero;
    var rightTotal = Duration.zero;
    var diaperCount = 0;
    var sleepTotal = Duration.zero;

    for (final e in events) {
      if (e.kind == EventKind.feed && e.feed != null) {
        feedCount++;
        leftTotal += e.feed!.durationForSide(FeedSide.left);
        rightTotal += e.feed!.durationForSide(FeedSide.right);
      } else if (e.kind == EventKind.diaper) {
        diaperCount++;
      } else if (e.kind == EventKind.sleep && e.sleep != null) {
        sleepTotal += e.sleep!.elapsedAt();
      }
    }

    final diaperText = diaperCount == 1 ? '1 diaper' : '$diaperCount diapers';
    final sleepText =
        '${TrackingFormatters.formatCompactDuration(sleepTotal)} sleep';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: Key('history_day_header_$dayHeading'),
          onTap: onToggle,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    dayHeading,
                    style: textTheme.titleLarge,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '$diaperText · $sleepText',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  isExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: colors.inkSoft,
                  size: 22,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        BreastfeedSummaryCard(
          feedCount: feedCount,
          leftTotal: leftTotal,
          rightTotal: rightTotal,
          onTap: onToggle,
        ),
        if (isExpanded) ...[
          const SizedBox(height: 10),
          for (final event in events) ...[
            EventCardRow(
              event: event,
              volumeUnit: volumeUnit,
              growthUnit: growthUnit,
              onEdit: () => onEdit(event),
              onDelete: () => onDelete(event),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}
