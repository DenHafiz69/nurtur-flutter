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
  static const String currentVersion = '0.1.1';
  static const int buildNumber = 2;

  static String get displayVersion => 'v$currentVersion';

  static const List<ChangelogRelease> releases = [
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
