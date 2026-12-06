import '../models/baby_profile.dart';
import '../models/tracking_events.dart';

abstract final class TrackingFormatters {
  static const double mlPerOz = 29.5735;
  static const double gramsPerLb = 453.59237;
  static const double mmPerInch = 25.4;

  static String toUtcIso(DateTime dt) => dt.toUtc().toIso8601String();

  static DateTime parseUtc(String raw) => DateTime.parse(raw).toUtc();

  static String formatTimer(Duration d) {
    final totalSecs = d.inSeconds < 0 ? 0 : d.inSeconds;
    final hours = totalSecs ~/ 3600;
    final mins = (totalSecs % 3600) ~/ 60;
    final secs = totalSecs % 60;
    final mm = mins.toString().padLeft(2, '0');
    final ss = secs.toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$mm:$ss';
    }
    return '$mm:$ss';
  }

  static String formatCompactDuration(Duration d) {
    final totalMins = d.inMinutes < 0 ? 0 : d.inMinutes;
    if (totalMins == 0) {
      return d.inSeconds > 0 ? '<1m' : '0m';
    }
    final hours = totalMins ~/ 60;
    final mins = totalMins % 60;
    if (hours == 0) return '${mins}m';
    if (mins == 0) return '${hours}h';
    return '${hours}h ${mins}m';
  }

  static String formatTimeAgo(DateTime utcTime, [DateTime? nowUtc]) {
    final now = (nowUtc ?? DateTime.now()).toUtc();
    final diff = now.difference(utcTime.toUtc());
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) {
      final h = diff.inHours;
      final m = diff.inMinutes % 60;
      return m == 0 ? '${h}h ago' : '${h}h ${m}m ago';
    }
    return '${diff.inDays}d ago';
  }

  static String formatClockTime(DateTime utcTime) {
    final local = utcTime.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  static String formatLocalDayHeading(DateTime utcTime, [DateTime? nowLocal]) {
    final local = utcTime.toLocal();
    final now = (nowLocal ?? DateTime.now()).toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final diffDays = today.difference(day).inDays;
    if (diffDays == 0) return 'Today';
    if (diffDays == 1) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[local.month - 1]} ${local.day}, ${local.year}';
  }

  static String formatVolume(int amountMl, VolumeUnit unit) {
    if (unit == VolumeUnit.oz) {
      final oz = amountMl / mlPerOz;
      return '${oz.toStringAsFixed(1)} oz';
    }
    return '$amountMl ml';
  }

  static int ozToMl(double oz) => (oz * mlPerOz).round();

  static String formatWeight(int weightG, GrowthUnit unit) {
    if (unit == GrowthUnit.imperial) {
      return '${(weightG / gramsPerLb).toStringAsFixed(2)} lb';
    }
    return '${(weightG / 1000.0).toStringAsFixed(2)} kg';
  }

  static String formatLength(int mm, GrowthUnit unit) {
    if (unit == GrowthUnit.imperial) {
      return '${(mm / mmPerInch).toStringAsFixed(1)} in';
    }
    return '${(mm / 10.0).toStringAsFixed(1)} cm';
  }

  /// Splits a sleep interval proportionally across local night and day windows
  /// using user-configured `nightStart` (e.g. `19:00`) and `nightEnd` (`07:00`).
  static SleepSplit splitSleepDayNight({
    required DateTime startLocal,
    required DateTime endLocal,
    String nightStart = '19:00',
    String nightEnd = '07:00',
  }) {
    if (!endLocal.isAfter(startLocal)) {
      return const SleepSplit(night: Duration.zero, day: Duration.zero);
    }

    final startMinutes = _parseHhMm(nightStart, fallbackMinutes: 19 * 60);
    final endMinutes = _parseHhMm(nightEnd, fallbackMinutes: 7 * 60);

    var nightSeconds = 0;
    var daySeconds = 0;

    // Walk in 1-minute slices (fast & exact across DST/midnight boundaries).
    var cursor = startLocal;
    while (cursor.isBefore(endLocal)) {
      final next = cursor.add(const Duration(minutes: 1));
      final sliceEnd = next.isAfter(endLocal) ? endLocal : next;
      final secs = sliceEnd.difference(cursor).inSeconds;
      final minuteOfDay = cursor.hour * 60 + cursor.minute;

      final bool isNight;
      if (startMinutes > endMinutes) {
        // Overnight window e.g. 19:00..07:00
        isNight = minuteOfDay >= startMinutes || minuteOfDay < endMinutes;
      } else {
        isNight = minuteOfDay >= startMinutes && minuteOfDay < endMinutes;
      }

      if (isNight) {
        nightSeconds += secs;
      } else {
        daySeconds += secs;
      }
      cursor = sliceEnd;
    }

    return SleepSplit(
      night: Duration(seconds: nightSeconds),
      day: Duration(seconds: daySeconds),
    );
  }

  static int _parseHhMm(String raw, {required int fallbackMinutes}) {
    final parts = raw.split(':');
    if (parts.length != 2) return fallbackMinutes;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return fallbackMinutes;
    }
    return h * 60 + m;
  }
}
