import '../../domain/models/tracking_events.dart';
import '../../domain/models/trends_models.dart';
import '../../domain/utils/tracking_formatters.dart';
import '../services/local_database_service.dart';

typedef LocalDateClock = DateTime Function();

/// Local-first SQLite repository for Mother's Period Tracking (`periods`).
/// Stores timezone-safe `YYYY-MM-DD` calendar strings and never exposes rows
/// to Baby's History timeline.
class PeriodRepository {
  PeriodRepository({
    required this._databaseService,
    LocalDateClock? localClock,
  })  : _localClock = localClock ?? DateTime.now;

  static const int localAccountId = 0;
  static const int maxPeriodDays = 60;

  final LocalDatabaseService _databaseService;
  final LocalDateClock _localClock;

  DateTime _todayLocal() {
    final now = _localClock();
    return DateTime(now.year, now.month, now.day);
  }

  static String formatYmd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static DateTime? parseYmd(String raw) {
    final parts = raw.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    final dt = DateTime(y, m, d);
    if (dt.year != y || dt.month != m || dt.day != d) return null;
    return dt;
  }

  Future<List<PeriodRecord>> listPeriods() async {
    final db = await _databaseService.database;
    final rows = await db.query(
      'periods',
      where: 'account_id = ? AND deleted_at IS NULL',
      whereArgs: [localAccountId],
      orderBy: 'start_date DESC',
    );
    return rows.map(_mapRow).toList();
  }

  Future<PeriodRecord?> getActivePeriod() async {
    final db = await _databaseService.database;
    final rows = await db.query(
      'periods',
      where: "account_id = ? AND end_date = '' AND deleted_at IS NULL",
      whereArgs: [localAccountId],
      orderBy: 'start_date DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapRow(rows.first);
  }

  Future<PeriodRecord> startPeriodToday({String notes = ''}) async {
    final active = await getActivePeriod();
    if (active != null) {
      throw const TrackingValidationException(
        'A period is already active.',
      );
    }
    return saveManualOrEditPeriod(
      startDate: formatYmd(_todayLocal()),
      endDate: '',
      notes: notes,
    );
  }

  Future<PeriodRecord> endPeriodToday() async {
    final active = await getActivePeriod();
    if (active == null) {
      throw const TrackingValidationException('No active period to end.');
    }
    return saveManualOrEditPeriod(
      id: active.id,
      startDate: active.startDate,
      endDate: formatYmd(_todayLocal()),
      notes: active.notes,
    );
  }

  Future<PeriodRecord> saveManualOrEditPeriod({
    int? id,
    required String startDate,
    String endDate = '',
    String notes = '',
  }) async {
    final start = parseYmd(startDate);
    if (start == null) {
      throw const TrackingValidationException(
        'Start date must be a valid YYYY-MM-DD date.',
      );
    }
    final today = _todayLocal();
    if (start.isAfter(today)) {
      throw const TrackingValidationException(
        'Start date cannot be in the future.',
      );
    }

    DateTime? end;
    if (endDate.isNotEmpty) {
      end = parseYmd(endDate);
      if (end == null) {
        throw const TrackingValidationException(
          'End date must be a valid YYYY-MM-DD date.',
        );
      }
      if (end.isAfter(today)) {
        throw const TrackingValidationException(
          'End date cannot be in the future.',
        );
      }
      if (end.isBefore(start)) {
        throw const TrackingValidationException(
          'End date cannot be before start date.',
        );
      }
      final spanDays = end.difference(start).inDays + 1;
      if (spanDays > maxPeriodDays) {
        throw const TrackingValidationException(
          'A single period cannot exceed 60 days.',
        );
      }
    } else {
      final spanDays = today.difference(start).inDays + 1;
      if (spanDays > maxPeriodDays) {
        throw const TrackingValidationException(
          'Active period cannot exceed 60 days without an end date.',
        );
      }
    }

    if (notes.trim().length > 500) {
      throw const TrackingValidationException(
        'Notes cannot exceed 500 characters.',
      );
    }

    final existing = await listPeriods();
    final effectiveEnd = end ?? today;

    for (final other in existing) {
      if (id != null && other.id == id) continue;
      if (endDate.isEmpty && other.isActive) {
        throw const TrackingValidationException(
          'Only one active period can exist at a time.',
        );
      }
      final oStart = parseYmd(other.startDate)!;
      final oEnd = other.isActive ? today : parseYmd(other.endDate)!;
      final overlaps =
          !start.isAfter(oEnd) && !oStart.isAfter(effectiveEnd);
      if (overlaps) {
        throw const TrackingValidationException(
          'Period dates overlap an existing logged period.',
        );
      }
    }

    final db = await _databaseService.database;
    if (id == null) {
      final newId = await db.insert('periods', {
        'account_id': localAccountId,
        'start_date': startDate,
        'end_date': endDate,
        'notes': notes.trim(),
        'created_at': TrackingFormatters.toUtcIso(DateTime.now().toUtc()),
        'deleted_at': null,
      });
      return PeriodRecord(
        id: newId,
        startDate: startDate,
        endDate: endDate,
        notes: notes.trim(),
      );
    } else {
      await db.update(
        'periods',
        {
          'start_date': startDate,
          'end_date': endDate,
          'notes': notes.trim(),
        },
        where: 'id = ? AND account_id = ?',
        whereArgs: [id, localAccountId],
      );
      return PeriodRecord(
        id: id,
        startDate: startDate,
        endDate: endDate,
        notes: notes.trim(),
      );
    }
  }

  Future<void> softDeletePeriod(int id) async {
    final db = await _databaseService.database;
    await db.update(
      'periods',
      {'deleted_at': TrackingFormatters.toUtcIso(DateTime.now().toUtc())},
      where: 'id = ? AND account_id = ?',
      whereArgs: [id, localAccountId],
    );
  }

  Future<void> restorePeriod(int id) async {
    final db = await _databaseService.database;
    await db.update(
      'periods',
      {'deleted_at': null},
      where: 'id = ? AND account_id = ?',
      whereArgs: [id, localAccountId],
    );
  }

  PeriodRecord _mapRow(Map<String, Object?> row) => PeriodRecord(
        id: row['id']! as int,
        startDate: row['start_date']! as String,
        endDate: (row['end_date'] as String?) ?? '',
        notes: (row['notes'] as String?) ?? '',
      );
}
