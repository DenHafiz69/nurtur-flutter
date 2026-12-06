import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/models/tracking_events.dart';
import '../../domain/utils/tracking_formatters.dart';

@immutable
class AlertPermissionStatus {
  const AlertPermissionStatus({
    this.notificationsGranted = true,
    this.exactAlarmsGranted = true,
  });

  final bool notificationsGranted;
  final bool exactAlarmsGranted;

  bool get allGranted => notificationsGranted && exactAlarmsGranted;
}

/// Bridges Flutter to lightweight native Android/iOS capabilities:
/// - Ongoing Chronometer Notification (Android) / Live Activity (iOS)
/// - Feed Alert local notifications
/// - Home Screen Widget Status Strip snapshot
class PlatformBridgeService {
  PlatformBridgeService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('com.nurtur.nurtur/platform');

  final MethodChannel _channel;

  Future<void> updateLiveTimer({
    required String kind, // 'feed' | 'sleep'
    required String title,
    required DateTime startedAtUtc,
    String subtitle = '',
  }) async {
    try {
      await _channel.invokeMethod<void>('updateLiveTimer', {
        'kind': kind,
        'title': title,
        'subtitle': subtitle,
        'startedAtEpochMs': startedAtUtc.toUtc().millisecondsSinceEpoch,
      });
    } on MissingPluginException {
      // Gracefully no-op in tests or unsupported platforms.
    } on PlatformException {
      // Non-fatal if notification permission not granted.
    }
  }

  Future<void> clearLiveTimer() async {
    try {
      await _channel.invokeMethod<void>('clearLiveTimer');
    } on MissingPluginException {
      // No-op in tests.
    } on PlatformException {
      // Non-fatal.
    }
  }

  Future<void> scheduleFeedAlert({
    required DateTime fireAtUtc,
    required int alertMinutes,
    required String sideLabel,
  }) async {
    final targetUtc = fireAtUtc.toUtc();
    if (alertMinutes <= 0 || !targetUtc.isAfter(DateTime.now().toUtc())) {
      await cancelFeedAlert();
      return;
    }
    try {
      await _channel.invokeMethod<void>('scheduleFeedAlert', {
        'fireAtEpochMs': targetUtc.millisecondsSinceEpoch,
        'minutes': alertMinutes,
        'side': sideLabel,
      });
    } on MissingPluginException {
      // No-op in tests.
    } on PlatformException {
      // Non-fatal.
    }
  }

  Future<void> cancelFeedAlert() async {
    try {
      await _channel.invokeMethod<void>('cancelFeedAlert');
    } on MissingPluginException {
      // No-op in tests.
    } on PlatformException {
      // Non-fatal.
    }
  }

  Future<AlertPermissionStatus> getAlertPermissionStatus() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getAlertPermissionStatus',
      );
      if (raw == null) return const AlertPermissionStatus();
      return AlertPermissionStatus(
        notificationsGranted: raw['notificationsGranted'] as bool? ?? true,
        exactAlarmsGranted: raw['exactAlarmsGranted'] as bool? ?? true,
      );
    } on MissingPluginException {
      return const AlertPermissionStatus();
    } on PlatformException {
      return const AlertPermissionStatus();
    }
  }

  Future<void> requestAlertPermissions() async {
    try {
      await _channel.invokeMethod<void>('requestAlertPermissions');
    } on MissingPluginException {
      // No-op in tests.
    } on PlatformException {
      // Non-fatal.
    }
  }

  /// Persists a compact Status Strip snapshot for Android Glance / iOS WidgetKit.
  Future<void> updateWidgetSnapshot(HomeStatusSummary summary) async {
    try {
      final lastFeed = summary.lastCompletedFeed?.endedAt;
      final lastWet = summary.lastWetDiaper?.loggedAt;
      final lastSleepEnd = summary.lastCompletedSleep?.endedAt;

      await _channel.invokeMethod<void>('updateWidgetSnapshot', {
        'nextSide': summary.recommendedNextSide.label,
        'lastFeedLabel': lastFeed != null
            ? TrackingFormatters.formatTimeAgo(lastFeed)
            : 'None yet',
        'lastWetLabel': lastWet != null
            ? TrackingFormatters.formatTimeAgo(lastWet)
            : 'None yet',
        'sleepLabel': summary.activeSleep != null
            ? 'Sleeping'
            : (lastSleepEnd != null
                ? 'Awake ${TrackingFormatters.formatCompactDuration(DateTime.now().toUtc().difference(lastSleepEnd))}'
                : 'Awake'),
        'updatedAtEpochMs': DateTime.now().toUtc().millisecondsSinceEpoch,
      });
    } on MissingPluginException {
      // No-op in tests.
    } on PlatformException {
      // Non-fatal.
    }
  }
}
