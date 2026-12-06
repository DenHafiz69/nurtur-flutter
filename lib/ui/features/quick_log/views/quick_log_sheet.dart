import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/baby_profile.dart';
import '../../../../domain/models/tracking_events.dart';
import '../../../../domain/utils/tracking_formatters.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../../../core/widgets/mascot_avatar.dart';
import '../../app_state/app_view_model.dart';
import '../../tracking/view_models/tracking_view_model.dart';
import 'event_form_sheet.dart';

/// Instant Quick Log bottom sheet opened by tapping the floating `+` button.
/// When a sleep or nursing session is active, shows ONLY that active session
/// card so other live actions cannot be logged concurrently.
class QuickLogSheet extends StatelessWidget {
  const QuickLogSheet({
    required this.appViewModel,
    required this.trackingViewModel,
    super.key,
  });

  final AppViewModel appViewModel;
  final TrackingViewModel trackingViewModel;

  Future<void> _startNursing(BuildContext context, FeedSide side) async {
    HapticFeedback.lightImpact();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    navigator.pop();
    try {
      await trackingViewModel.startFeed(side);
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text('Nursing started (${side.label})')),
        );
    } on TrackingValidationException catch (e) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _logDiaper(BuildContext context, DiaperKind kind) async {
    HapticFeedback.lightImpact();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    navigator.pop();
    await trackingViewModel.logDiaper(kind: kind);
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text('${kind.label} diaper logged')));
  }

  Future<void> _toggleSleep(BuildContext context) async {
    HapticFeedback.lightImpact();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final wasSleeping = trackingViewModel.summary.activeSleep != null;
    navigator.pop();
    try {
      await trackingViewModel.toggleSleep();
      messenger
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(wasSleeping ? 'Sleep saved' : 'Sleep timer started'),
          ),
        );
    } on TrackingValidationException catch (e) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _logBottlePreset(BuildContext context, int ml) async {
    HapticFeedback.lightImpact();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    navigator.pop();
    await trackingViewModel.logBottle(
      milkType: MilkType.breastMilk,
      amountMl: ml,
    );
    final label = TrackingFormatters.formatVolume(
      ml,
      appViewModel.settings.volumeUnit,
    );
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text('Bottle ($label) logged')));
  }

  void _openManualPicker(BuildContext context) {
    final navigator = Navigator.of(context);
    final hostContext = navigator.context;
    navigator.pop();

    showModalBottomSheet<void>(
      context: hostContext,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final colors = ctx.nurturColors;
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
                const SizedBox(height: 14),
                Text(
                  'Log past entry / manual',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final kind in EventKind.values)
                      OutlinedButton(
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          showEventFormSheet(
                            context: hostContext,
                            kind: kind,
                            trackingViewModel: trackingViewModel,
                            appViewModel: appViewModel,
                          );
                        },
                        child: Text(kind.label),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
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
        final summary = trackingViewModel.summary;
        final babyName = settings.profile?.name ?? 'Baby';
        final mascot = settings.profile?.mascot ?? MascotKind.pip;
        final activeSleep = summary.activeSleep;
        final activeFeed = summary.activeFeed;
        final hasActiveSession = activeSleep != null || activeFeed != null;

        final showNursing = settings.feedingMode != FeedingMode.exclusivePump;
        final showBottlesAndPump = settings.feedingMode != FeedingMode.direct;
        final nextSide = summary.recommendedNextSide;

        return Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: colors.line)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                  const SizedBox(height: 14),

                  // Header row: Quick log + X close button
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Quick log', style: textTheme.headlineMedium),
                            if (!hasActiveSession) ...[
                              const SizedBox(height: 4),
                              Text(
                                'Tap to start a timer or log instantly',
                                style: textTheme.bodyMedium,
                              ),
                            ],
                          ],
                        ),
                      ),
                      InkWell(
                        onTap: () => Navigator.of(context).pop(),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: colors.surfaceSoft,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: colors.line),
                          ),
                          child: Icon(Icons.close_rounded, color: colors.ink),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // Focused SLEEPING card (blocks all other live logging)
                  if (activeSleep != null)
                    _ActiveSleepQuickCard(
                      sleep: activeSleep,
                      babyName: babyName,
                      mascot: mascot,
                      onEdit: () {
                        final nav = Navigator.of(context);
                        final host = nav.context;
                        nav.pop();
                        showEventFormSheet(
                          context: host,
                          kind: EventKind.sleep,
                          trackingViewModel: trackingViewModel,
                          appViewModel: appViewModel,
                          editing: TimelineEvent(
                            kind: EventKind.sleep,
                            id: activeSleep.id,
                            timestamp: activeSleep.startedAt,
                            sleep: activeSleep,
                          ),
                        );
                      },
                      onWakeUp: () => _toggleSleep(context),
                    )
                  // Focused NURSING card (blocks sleep, diapers, etc.)
                  else if (activeFeed != null)
                    _ActiveNursingQuickCard(
                      feed: activeFeed,
                      babyName: babyName,
                      mascot: mascot,
                      onEdit: () {
                        final nav = Navigator.of(context);
                        final host = nav.context;
                        nav.pop();
                        showEventFormSheet(
                          context: host,
                          kind: EventKind.feed,
                          trackingViewModel: trackingViewModel,
                          appViewModel: appViewModel,
                          editing: TimelineEvent(
                            kind: EventKind.feed,
                            id: activeFeed.id,
                            timestamp: activeFeed.startedAt,
                            feed: activeFeed,
                          ),
                        );
                      },
                      onSwitch: () {
                        HapticFeedback.lightImpact();
                        trackingViewModel.switchFeedSide();
                      },
                      onPauseResume: () {
                        HapticFeedback.lightImpact();
                        trackingViewModel.togglePauseFeed();
                      },
                      onDone: () async {
                        HapticFeedback.mediumImpact();
                        final nav = Navigator.of(context);
                        final messenger = ScaffoldMessenger.of(context);
                        nav.pop();
                        await trackingViewModel.stopFeed();
                        messenger
                          ..clearSnackBars()
                          ..showSnackBar(
                            const SnackBar(
                              content: Text('Nursing session saved'),
                            ),
                          );
                      },
                    )
                  // Idle state: show all quick log options
                  else ...[
                    if (showNursing) ...[
                      Text(
                        'BREASTFEED',
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _BreastfeedSideButton(
                              key: const Key('quick_log_left'),
                              side: FeedSide.left,
                              recommended: nextSide == FeedSide.left,
                              onTap: () =>
                                  _startNursing(context, FeedSide.left),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _BreastfeedSideButton(
                              key: const Key('quick_log_right'),
                              side: FeedSide.right,
                              recommended: nextSide == FeedSide.right,
                              onTap: () =>
                                  _startNursing(context, FeedSide.right),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                    ],
                    Text(
                      'DIAPER',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _DiaperButton(
                            key: const Key('quick_log_wet'),
                            icon: Icons.water_drop_outlined,
                            label: 'Wet',
                            onTap: () => _logDiaper(context, DiaperKind.wet),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _DiaperButton(
                            key: const Key('quick_log_dirty'),
                            icon: Icons.cloud_outlined,
                            label: 'Dirty',
                            onTap: () => _logDiaper(context, DiaperKind.dirty),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _DiaperButton(
                            key: const Key('quick_log_both'),
                            icon: Icons.check_rounded,
                            label: 'Both',
                            onTap: () => _logDiaper(context, DiaperKind.both),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text(
                      'SLEEP',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      key: const Key('quick_log_sleep'),
                      onTap: () => _toggleSleep(context),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: colors.line),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: colors.sage,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.bedtime_outlined,
                                color: colors.ink,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Start sleep',
                                    style: textTheme.titleMedium,
                                  ),
                                  Text(
                                    'Tap when $babyName is ready to rest',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: colors.surfaceSoft,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.arrow_forward_rounded,
                                size: 18,
                                color: colors.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (showBottlesAndPump) ...[
                      const SizedBox(height: 16),
                      Text(
                        'BOTTLE & PUMP',
                        style: textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                          letterSpacing: 0.6,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final ml in settings.volumeUnit == VolumeUnit.oz
                              ? const [59, 89, 118]
                              : const [60, 90, 120])
                            ActionChip(
                              backgroundColor: colors.sky,
                              label: Text(
                                settings.volumeUnit == VolumeUnit.oz
                                    ? '${(ml / TrackingFormatters.mlPerOz).round()} oz'
                                    : '$ml ml',
                              ),
                              onPressed: () => _logBottlePreset(context, ml),
                            ),
                          ActionChip(
                            backgroundColor: colors.lilac,
                            label: const Text('Pump'),
                            onPressed: () {
                              final nav = Navigator.of(context);
                              final host = nav.context;
                              nav.pop();
                              showEventFormSheet(
                                context: host,
                                kind: EventKind.pump,
                                trackingViewModel: trackingViewModel,
                                appViewModel: appViewModel,
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ],

                  const SizedBox(height: 16),

                  // Footer manual entry link
                  Center(
                    child: TextButton(
                      key: const Key('quick_log_manual'),
                      onPressed: () => _openManualPicker(context),
                      child: Text(
                        '+ Log past entry / manual',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.inkSoftStrong,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ActiveSleepQuickCard extends StatelessWidget {
  const _ActiveSleepQuickCard({
    required this.sleep,
    required this.babyName,
    required this.mascot,
    required this.onEdit,
    required this.onWakeUp,
  });

  final SleepRecord sleep;
  final String babyName;
  final MascotKind mascot;
  final VoidCallback onEdit;
  final VoidCallback onWakeUp;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      key: const Key('quick_log_active_sleep_card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.lilac,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              MascotAvatar(mascot: mascot, size: 52, borderRadius: 26),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SLEEPING',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        letterSpacing: 0.7,
                        color: colors.inkSoftStrong,
                      ),
                    ),
                    Text(
                      TrackingFormatters.formatTimer(sleep.elapsedAt()),
                      style: textTheme.displaySmall?.copyWith(
                        fontSize: 38,
                        color: colors.ink,
                      ),
                    ),
                    Text(
                      '$babyName is asleep',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.inkSoftStrong,
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: onEdit,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colors.line),
                  ),
                  child: Icon(Icons.edit_outlined, color: colors.ink, size: 20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            key: const Key('quick_log_wake_up_button'),
            onPressed: onWakeUp,
            style: FilledButton.styleFrom(
              backgroundColor: colors.sage,
              foregroundColor: colors.ink,
              minimumSize: const Size(48, 52),
            ),
            icon: const Icon(Icons.wb_sunny_outlined, size: 20),
            label: const Text('Wake up'),
          ),
        ],
      ),
    );
  }
}

class _ActiveNursingQuickCard extends StatelessWidget {
  const _ActiveNursingQuickCard({
    required this.feed,
    required this.babyName,
    required this.mascot,
    required this.onEdit,
    required this.onSwitch,
    required this.onPauseResume,
    required this.onDone,
  });

  final FeedRecord feed;
  final String babyName;
  final MascotKind mascot;
  final VoidCallback onEdit;
  final VoidCallback onSwitch;
  final VoidCallback onPauseResume;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    final currentSide = feed.activeSide ?? feed.lastSide;

    return Container(
      key: const Key('quick_log_active_feed_card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.peach,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              MascotAvatar(mascot: mascot, size: 52, borderRadius: 26),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      feed.isPaused
                          ? 'NURSING PAUSED'
                          : 'NURSING · ${currentSide.label.toUpperCase()}',
                      style: textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        letterSpacing: 0.7,
                        color: colors.inkSoftStrong,
                      ),
                    ),
                    Text(
                      TrackingFormatters.formatTimer(feed.totalDuration()),
                      style: textTheme.displaySmall?.copyWith(
                        fontSize: 38,
                        color: colors.timer,
                      ),
                    ),
                    Text(
                      'L ${TrackingFormatters.formatTimer(feed.durationForSide(FeedSide.left))} · '
                      'R ${TrackingFormatters.formatTimer(feed.durationForSide(FeedSide.right))}',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.inkSoftStrong,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: onEdit,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colors.line),
                  ),
                  child: Icon(Icons.edit_outlined, color: colors.ink, size: 20),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onSwitch,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: colors.surface,
                  ),
                  child: Text('Switch ${currentSide.opposite.label}'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: onPauseResume,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: colors.surface,
                  ),
                  child: Text(feed.isPaused ? 'Resume' : 'Pause'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton(
            key: const Key('quick_log_done_feed_button'),
            onPressed: onDone,
            child: const Text('Done nursing'),
          ),
        ],
      ),
    );
  }
}

class _BreastfeedSideButton extends StatelessWidget {
  const _BreastfeedSideButton({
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
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: colors.peach,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: recommended ? colors.coral : colors.line,
            width: recommended ? 1.6 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.water_drop_outlined, size: 18, color: colors.coral),
            const SizedBox(width: 6),
            Text(
              side.label,
              style: textTheme.titleMedium?.copyWith(color: colors.coral),
            ),
            if (recommended) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: colors.coral,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Next',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: colors.onCoral,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DiaperButton extends StatelessWidget {
  const _DiaperButton({
    required this.icon,
    required this.label,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 50,
        decoration: BoxDecoration(
          color: colors.butter,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.line),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: colors.ink),
            const SizedBox(width: 5),
            Text(
              label,
              style: textTheme.bodyMedium?.copyWith(
                color: colors.ink,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
