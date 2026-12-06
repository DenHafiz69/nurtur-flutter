import 'package:flutter/foundation.dart';

@immutable
class ChangelogRelease {
  const ChangelogRelease({
    required this.version,
    required this.date,
    required this.title,
    required this.highlights,
  });

  final String version;
  final String date;
  final String title;
  final List<String> highlights;
}

/// Single in-app source of truth for Nurtur's version & bundled release notes.
/// Keep in sync with `pubspec.yaml` and `CHANGELOG.md`.
abstract final class AppChangelog {
  static const String currentVersion = '0.1.3';
  static const int buildNumber = 4;

  static String get displayVersion => 'v$currentVersion';

  static const List<ChangelogRelease> releases = [
    ChangelogRelease(
      version: '0.1.3',
      date: '2026-12-06',
      title: 'Notification & Album polish',
      highlights: [
        'Added a crisp monochrome Pip sprout notification icon and made tapping the active timer notification open Nurtur.',
        'Moved Album Camera and Image Picker to bottom-right circular buttons while keeping the calendar picker at the top right.',
      ],
    ),
    ChangelogRelease(
      version: '0.1.2',
      date: '2026-12-06',
      title: 'Screen-off feed side alerts',
      highlights: [
        'Fixed Feed side alerts using Android AlarmManager + high-priority notifications so alerts chime and vibrate even with the screen off.',
        'Automatically recalculated remaining alert time on pause/resume, side switch, and Settings updates, with a 1-tap permission prompt for Android 13+/14+.',
      ],
    ),
    ChangelogRelease(
      version: '0.1.1',
      date: '2026-12-06',
      title: 'Edit sheet & feed timing fixes',
      highlights: [
        'Hid the floating + button behind edit and modal bottom sheets so it never overlaps Save.',
        'Automatically synced Feed Ended time to match Started + Left + Right minutes.',
      ],
    ),
    ChangelogRelease(
      version: '0.1.0',
      date: '2026-12-06',
      title: 'Initial local-first release',
      highlights: [
        'Local-first SQLite tracking with Day & Night themes and 3D Pip & Miko mascots.',
        'One-tap Quick Log (+) with exclusive active Nursing and Sleeping session cards.',
        'Collapsible History timeline with inline edit and soft-delete + 8-second Undo.',
        'Trends with 7d/14d/30d sleep charts, 24-hour pattern strips, offline WHO growth curves, and opt-in Mother\'s View cycle calendar.',
        'Private on-device Photo Album with EXIF dates/GPS, hashtags, and monthly photo calendar.',
        '100% offline JSON, CSV, SQL, and partitioned Photos ZIP exports plus opt-in Cloud Backup & Partner View sync.',
      ],
    ),
  ];
}
