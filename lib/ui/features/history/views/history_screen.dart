import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/tracking_events.dart';
import '../../../../domain/utils/tracking_formatters.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../../app_state/app_view_model.dart';
import '../../quick_log/views/event_form_sheet.dart';
import '../../tracking/view_models/tracking_view_model.dart';
import '../../tracking/widgets/timeline_event_tile.dart';

/// Unified reverse-chronological baby timeline with filtering, local-day
/// grouping, cursor pagination, and tap-to-edit.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({
    required this.appViewModel,
    required this.trackingViewModel,
    super.key,
  });

  final AppViewModel appViewModel;
  final TrackingViewModel trackingViewModel;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: Listenable.merge([appViewModel, trackingViewModel]),
      builder: (context, _) {
        final settings = appViewModel.settings;
        final events = trackingViewModel.historyEvents;
        final activeFilter = trackingViewModel.historyFilter;

        // Group events by local calendar day heading while preserving order.
        final grouped = <String, List<TimelineEvent>>{};
        for (final event in events) {
          final heading =
              TrackingFormatters.formatLocalDayHeading(event.timestamp);
          grouped.putIfAbsent(heading, () => []).add(event);
        }

        return SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                child: Text('History', style: textTheme.headlineMedium),
              ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('All'),
                        selected: activeFilter == null,
                        selectedColor: colors.peach,
                        onSelected: (_) =>
                            trackingViewModel.setHistoryFilter(null),
                      ),
                    ),
                    for (final kind in EventKind.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(kind.label),
                          selected: activeFilter == kind,
                          selectedColor: colors.peach,
                          onSelected: (_) =>
                              trackingViewModel.setHistoryFilter(kind),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: events.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            activeFilter == null
                                ? 'No logged events yet.'
                                : 'No ${activeFilter.label.toLowerCase()} logged yet.',
                            style: textTheme.bodyMedium,
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: trackingViewModel.refreshAll,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
                          children: [
                            for (final entry in grouped.entries) ...[
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 12,
                                  bottom: 8,
                                ),
                                child: Text(
                                  entry.key,
                                  style: textTheme.titleMedium,
                                ),
                              ),
                              for (final event in entry.value) ...[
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
                            if (trackingViewModel.hasMoreHistory) ...[
                              const SizedBox(height: 8),
                              OutlinedButton(
                                onPressed: trackingViewModel.loadMoreHistory,
                                child: const Text('Load earlier days'),
                              ),
                            ],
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
