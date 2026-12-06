import 'package:sqflite/sqflite.dart';

import '../../domain/models/tracking_events.dart';
import '../../domain/utils/tracking_formatters.dart';
import '../services/local_database_service.dart';

typedef Clock = DateTime Function();

/// Local-first SQLite repository implementing all Phase 2 domain rules from
/// SPECS.md Section 4.3 (timers, 2s deduplication, sleep overlap, soft delete).
class TrackingRepository {
  TrackingRepository({
    required this._databaseService,
    Clock? clock,
  })  : _clock = clock ?? (() => DateTime.now().toUtc());

  static const int localAccountId = 0;
  static const Duration deduplicationWindow = Duration(seconds: 2);
  static const Duration feedWindowTolerance = Duration(seconds: 60);

  final LocalDatabaseService _databaseService;
  final Clock _clock;

  DateTime _nowUtc() => _clock().toUtc();

  // ---------------------------------------------------------------------------
  // A. Nursing Feeds (`feeds` + `feed_segments`)
  // ---------------------------------------------------------------------------

  Future<FeedRecord?> getActiveFeed() async {
    final db = await _databaseService.database;
    final rows = await db.query(
      'feeds',
      where: 'account_id = ? AND ended_at IS NULL AND deleted_at IS NULL',
      whereArgs: [localAccountId],
      orderBy: 'started_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _hydrateFeed(db, rows.first);
  }

  Future<FeedRecord> startFeed(FeedSide side) async {
    final db = await _databaseService.database;
    final existing = await getActiveFeed();
    if (existing != null) {
      throw const TrackingValidationException(
        'A nursing session is already active.',
      );
    }
    final activeSleep = await getActiveSleep();
    if (activeSleep != null) {
      throw const TrackingValidationException(
        'Wake baby up before starting a nursing session.',
      );
    }

    final nowIso = TrackingFormatters.toUtcIso(_nowUtc());
    return db.transaction((txn) async {
      final feedId = await txn.insert('feeds', {
        'account_id': localAccountId,
        'started_at': nowIso,
        'ended_at': null,
        'last_side': side.storageValue,
        'notes': '',
        'created_at': nowIso,
        'deleted_at': null,
      });
      await txn.insert('feed_segments', {
        'account_id': localAccountId,
        'feed_id': feedId,
        'side': side.storageValue,
        'started_at': nowIso,
        'ended_at': null,
      });
      return (await _fetchFeedById(txn, feedId))!;
    });
  }

  Future<FeedRecord> switchFeedSide(FeedSide otherSide) async {
    final db = await _databaseService.database;
    final active = await getActiveFeed();
    if (active == null) {
      throw const TrackingValidationException('No active nursing session.');
    }
    if (active.activeSide == otherSide) {
      throw TrackingValidationException(
        'Already nursing on ${otherSide.label} side.',
      );
    }

    final nowIso = TrackingFormatters.toUtcIso(_nowUtc());
    return db.transaction((txn) async {
      await txn.update(
        'feed_segments',
        {'ended_at': nowIso},
        where: 'feed_id = ? AND ended_at IS NULL',
        whereArgs: [active.id],
      );
      await txn.insert('feed_segments', {
        'account_id': localAccountId,
        'feed_id': active.id,
        'side': otherSide.storageValue,
        'started_at': nowIso,
        'ended_at': null,
      });
      await txn.update(
        'feeds',
        {'last_side': otherSide.storageValue},
        where: 'id = ?',
        whereArgs: [active.id],
      );
      return (await _fetchFeedById(txn, active.id))!;
    });
  }

  Future<FeedRecord> pauseFeed() async {
    final db = await _databaseService.database;
    final active = await getActiveFeed();
    if (active == null) {
      throw const TrackingValidationException('No active nursing session.');
    }
    if (active.isPaused) return active;

    final nowIso = TrackingFormatters.toUtcIso(_nowUtc());
    return db.transaction((txn) async {
      await txn.update(
        'feed_segments',
        {'ended_at': nowIso},
        where: 'feed_id = ? AND ended_at IS NULL',
        whereArgs: [active.id],
      );
      return (await _fetchFeedById(txn, active.id))!;
    });
  }

  Future<FeedRecord> resumeFeed([FeedSide? side]) async {
    final db = await _databaseService.database;
    final active = await getActiveFeed();
    if (active == null) {
      throw const TrackingValidationException('No active nursing session.');
    }
    final targetSide = side ?? active.lastSide;
    if (!active.isPaused) {
      if (active.activeSide == targetSide) return active;
      return switchFeedSide(targetSide);
    }

    final nowIso = TrackingFormatters.toUtcIso(_nowUtc());
    return db.transaction((txn) async {
      await txn.insert('feed_segments', {
        'account_id': localAccountId,
        'feed_id': active.id,
        'side': targetSide.storageValue,
        'started_at': nowIso,
        'ended_at': null,
      });
      await txn.update(
        'feeds',
        {'last_side': targetSide.storageValue},
        where: 'id = ?',
        whereArgs: [active.id],
      );
      return (await _fetchFeedById(txn, active.id))!;
    });
  }

  Future<FeedRecord> stopFeed() async {
    final db = await _databaseService.database;
    final active = await getActiveFeed();
    if (active == null) {
      throw const TrackingValidationException('No active nursing session.');
    }

    final nowIso = TrackingFormatters.toUtcIso(_nowUtc());
    return db.transaction((txn) async {
      await txn.update(
        'feed_segments',
        {'ended_at': nowIso},
        where: 'feed_id = ? AND ended_at IS NULL',
        whereArgs: [active.id],
      );
      await txn.update(
        'feeds',
        {'ended_at': nowIso},
        where: 'id = ?',
        whereArgs: [active.id],
      );
      return (await _fetchFeedById(txn, active.id))!;
    });
  }

  Future<FeedRecord> saveManualOrEditFeed({
    int? id,
    required DateTime startedAt,
    required DateTime endedAt,
    required int leftMinutes,
    required int rightMinutes,
    required FeedSide lastSide,
    String notes = '',
  }) async {
    final startUtc = startedAt.toUtc();
    final endUtc = endedAt.toUtc();
    final nowUtc = _nowUtc();

    if (startUtc.isAfter(nowUtc.add(const Duration(minutes: 1)))) {
      throw const TrackingValidationException(
        'Start time cannot be in the future.',
      );
    }
    if (!endUtc.isAfter(startUtc)) {
      throw const TrackingValidationException(
        'End time must be after start time.',
      );
    }
    if (leftMinutes < 0 || rightMinutes < 0) {
      throw const TrackingValidationException(
        'Nursing durations cannot be negative.',
      );
    }
    if (leftMinutes == 0 && rightMinutes == 0) {
      throw const TrackingValidationException(
        'Enter at least 1 minute on Left or Right.',
      );
    }
    final submitted = Duration(minutes: leftMinutes + rightMinutes);
    final window = endUtc.difference(startUtc) + feedWindowTolerance;
    if (submitted > window) {
      throw const TrackingValidationException(
        'Left + Right minutes exceed the start-to-end window.',
      );
    }
    _validateNotes(notes);

    final db = await _databaseService.database;
    final startIso = TrackingFormatters.toUtcIso(startUtc);
    final endIso = TrackingFormatters.toUtcIso(endUtc);
    final nowIso = TrackingFormatters.toUtcIso(nowUtc);

    return db.transaction((txn) async {
      late final int feedId;
      if (id == null) {
        feedId = await txn.insert('feeds', {
          'account_id': localAccountId,
          'started_at': startIso,
          'ended_at': endIso,
          'last_side': lastSide.storageValue,
          'notes': notes.trim(),
          'created_at': nowIso,
          'deleted_at': null,
        });
      } else {
        feedId = id;
        await txn.update(
          'feeds',
          {
            'started_at': startIso,
            'ended_at': endIso,
            'last_side': lastSide.storageValue,
            'notes': notes.trim(),
          },
          where: 'id = ? AND account_id = ?',
          whereArgs: [feedId, localAccountId],
        );
        await txn.delete(
          'feed_segments',
          where: 'feed_id = ?',
          whereArgs: [feedId],
        );
      }

      var cursor = startUtc;
      if (leftMinutes > 0) {
        final segEnd = cursor.add(Duration(minutes: leftMinutes));
        await txn.insert('feed_segments', {
          'account_id': localAccountId,
          'feed_id': feedId,
          'side': FeedSide.left.storageValue,
          'started_at': TrackingFormatters.toUtcIso(cursor),
          'ended_at': TrackingFormatters.toUtcIso(segEnd),
        });
        cursor = segEnd;
      }
      if (rightMinutes > 0) {
        final segEnd = cursor.add(Duration(minutes: rightMinutes));
        await txn.insert('feed_segments', {
          'account_id': localAccountId,
          'feed_id': feedId,
          'side': FeedSide.right.storageValue,
          'started_at': TrackingFormatters.toUtcIso(cursor),
          'ended_at': TrackingFormatters.toUtcIso(segEnd),
        });
      }

      return (await _fetchFeedById(txn, feedId))!;
    });
  }

  // ---------------------------------------------------------------------------
  // B. Diapers (`diapers`)
  // ---------------------------------------------------------------------------

  Future<DiaperRecord> logDiaper({
    required DiaperKind kind,
    DateTime? loggedAt,
    StoolColor color = StoolColor.none,
    StoolConsistency consistency = StoolConsistency.none,
    String notes = '',
  }) async {
    _validateNotes(notes);
    final nowUtc = _nowUtc();
    final tsUtc = (loggedAt ?? nowUtc).toUtc();
    final db = await _databaseService.database;

    // 2-second deduplication for rapid double-taps of same kind
    final cutoff = TrackingFormatters.toUtcIso(
      nowUtc.subtract(deduplicationWindow),
    );
    final dupes = await db.query(
      'diapers',
      where:
          'account_id = ? AND type = ? AND deleted_at IS NULL AND created_at >= ?',
      whereArgs: [localAccountId, kind.storageValue, cutoff],
      orderBy: 'id DESC',
      limit: 1,
    );
    if (dupes.isNotEmpty && loggedAt == null && notes.isEmpty) {
      return _mapDiaper(dupes.first);
    }

    final id = await db.insert('diapers', {
      'account_id': localAccountId,
      'logged_at': TrackingFormatters.toUtcIso(tsUtc),
      'type': kind.storageValue,
      'color': color.storageValue,
      'consistency': consistency.storageValue,
      'notes': notes.trim(),
      'created_at': TrackingFormatters.toUtcIso(nowUtc),
      'deleted_at': null,
    });
    return DiaperRecord(
      id: id,
      loggedAt: tsUtc,
      kind: kind,
      color: color,
      consistency: consistency,
      notes: notes.trim(),
    );
  }

  Future<DiaperRecord> updateDiaper({
    required int id,
    required DateTime loggedAt,
    required DiaperKind kind,
    StoolColor color = StoolColor.none,
    StoolConsistency consistency = StoolConsistency.none,
    String notes = '',
  }) async {
    _validateNotes(notes);
    final tsUtc = loggedAt.toUtc();
    final db = await _databaseService.database;
    await db.update(
      'diapers',
      {
        'logged_at': TrackingFormatters.toUtcIso(tsUtc),
        'type': kind.storageValue,
        'color': color.storageValue,
        'consistency': consistency.storageValue,
        'notes': notes.trim(),
      },
      where: 'id = ? AND account_id = ?',
      whereArgs: [id, localAccountId],
    );
    return DiaperRecord(
      id: id,
      loggedAt: tsUtc,
      kind: kind,
      color: color,
      consistency: consistency,
      notes: notes.trim(),
    );
  }

  // ---------------------------------------------------------------------------
  // C. Sleep (`sleeps`)
  // ---------------------------------------------------------------------------

  Future<SleepRecord?> getActiveSleep() async {
    final db = await _databaseService.database;
    final rows = await db.query(
      'sleeps',
      where: 'account_id = ? AND ended_at IS NULL AND deleted_at IS NULL',
      whereArgs: [localAccountId],
      orderBy: 'started_at DESC',
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapSleep(rows.first);
  }

  Future<SleepRecord> startSleep() async {
    final existing = await getActiveSleep();
    if (existing != null) {
      throw const TrackingValidationException(
        'A sleep session is already active.',
      );
    }
    final activeFeed = await getActiveFeed();
    if (activeFeed != null) {
      throw const TrackingValidationException(
        'Finish the active nursing session before starting sleep.',
      );
    }
    final nowUtc = _nowUtc();
    final nowIso = TrackingFormatters.toUtcIso(nowUtc);
    final db = await _databaseService.database;
    final id = await db.insert('sleeps', {
      'account_id': localAccountId,
      'started_at': nowIso,
      'ended_at': null,
      'notes': '',
      'created_at': nowIso,
      'deleted_at': null,
    });
    return SleepRecord(id: id, startedAt: nowUtc);
  }

  Future<SleepRecord> stopSleep() async {
    final active = await getActiveSleep();
    if (active == null) {
      throw const TrackingValidationException('No active sleep session.');
    }
    final nowUtc = _nowUtc();
    final endUtc = nowUtc.isAfter(active.startedAt)
        ? nowUtc
        : active.startedAt.add(const Duration(seconds: 1));
    await _ensureNoSleepOverlap(
      startUtc: active.startedAt,
      endUtc: endUtc,
      excludeId: active.id,
    );
    final db = await _databaseService.database;
    await db.update(
      'sleeps',
      {'ended_at': TrackingFormatters.toUtcIso(endUtc)},
      where: 'id = ?',
      whereArgs: [active.id],
    );
    return SleepRecord(
      id: active.id,
      startedAt: active.startedAt,
      endedAt: endUtc,
      notes: active.notes,
    );
  }

  Future<SleepRecord> saveManualOrEditSleep({
    int? id,
    required DateTime startedAt,
    required DateTime endedAt,
    String notes = '',
  }) async {
    final startUtc = startedAt.toUtc();
    final endUtc = endedAt.toUtc();
    final maxAllowed = _nowUtc().add(const Duration(minutes: 1));

    if (startUtc.isAfter(maxAllowed) || endUtc.isAfter(maxAllowed)) {
      throw const TrackingValidationException(
        'Sleep times cannot be in the future.',
      );
    }
    if (!endUtc.isAfter(startUtc)) {
      throw const TrackingValidationException(
        'Wake time must be after sleep start time.',
      );
    }
    _validateNotes(notes);
    await _ensureNoSleepOverlap(
      startUtc: startUtc,
      endUtc: endUtc,
      excludeId: id,
    );

    final db = await _databaseService.database;
    final startIso = TrackingFormatters.toUtcIso(startUtc);
    final endIso = TrackingFormatters.toUtcIso(endUtc);
    if (id == null) {
      final newId = await db.insert('sleeps', {
        'account_id': localAccountId,
        'started_at': startIso,
        'ended_at': endIso,
        'notes': notes.trim(),
        'created_at': TrackingFormatters.toUtcIso(_nowUtc()),
        'deleted_at': null,
      });
      return SleepRecord(
        id: newId,
        startedAt: startUtc,
        endedAt: endUtc,
        notes: notes.trim(),
      );
    } else {
      await db.update(
        'sleeps',
        {
          'started_at': startIso,
          'ended_at': endIso,
          'notes': notes.trim(),
        },
        where: 'id = ? AND account_id = ?',
        whereArgs: [id, localAccountId],
      );
      return SleepRecord(
        id: id,
        startedAt: startUtc,
        endedAt: endUtc,
        notes: notes.trim(),
      );
    }
  }

  Future<void> _ensureNoSleepOverlap({
    required DateTime startUtc,
    required DateTime endUtc,
    int? excludeId,
  }) async {
    final db = await _databaseService.database;
    final rows = await db.query(
      'sleeps',
      where: 'account_id = ? AND deleted_at IS NULL',
      whereArgs: [localAccountId],
    );
    final nowUtc = _nowUtc();
    for (final row in rows) {
      final rowId = row['id']! as int;
      if (excludeId != null && rowId == excludeId) continue;
      final bStart = TrackingFormatters.parseUtc(row['started_at']! as String);
      final bEndRaw = row['ended_at'] as String?;
      final bEnd = bEndRaw != null
          ? TrackingFormatters.parseUtc(bEndRaw)
          : nowUtc;
      if (startUtc.isBefore(bEnd) && bStart.isBefore(endUtc)) {
        throw const TrackingValidationException(
          'Sleep session overlaps an existing sleep record.',
        );
      }
    }
  }

  // ---------------------------------------------------------------------------
  // D. Bottles (`bottles`)
  // ---------------------------------------------------------------------------

  Future<BottleRecord> logBottle({
    required MilkType milkType,
    required int amountMl,
    DateTime? loggedAt,
    String notes = '',
  }) async {
    if (amountMl < 1 || amountMl > 1000) {
      throw const TrackingValidationException(
        'Bottle amount must be between 1 and 1000 mL.',
      );
    }
    _validateNotes(notes);
    final nowUtc = _nowUtc();
    final tsUtc = (loggedAt ?? nowUtc).toUtc();
    final db = await _databaseService.database;

    final cutoff = TrackingFormatters.toUtcIso(
      nowUtc.subtract(deduplicationWindow),
    );
    final dupes = await db.query(
      'bottles',
      where:
          'account_id = ? AND milk_type = ? AND amount_ml = ? AND deleted_at IS NULL AND created_at >= ?',
      whereArgs: [localAccountId, milkType.storageValue, amountMl, cutoff],
      orderBy: 'id DESC',
      limit: 1,
    );
    if (dupes.isNotEmpty && loggedAt == null && notes.isEmpty) {
      return _mapBottle(dupes.first);
    }

    final id = await db.insert('bottles', {
      'account_id': localAccountId,
      'logged_at': TrackingFormatters.toUtcIso(tsUtc),
      'milk_type': milkType.storageValue,
      'amount_ml': amountMl,
      'notes': notes.trim(),
      'created_at': TrackingFormatters.toUtcIso(nowUtc),
      'deleted_at': null,
    });
    return BottleRecord(
      id: id,
      loggedAt: tsUtc,
      milkType: milkType,
      amountMl: amountMl,
      notes: notes.trim(),
    );
  }

  Future<BottleRecord> updateBottle({
    required int id,
    required DateTime loggedAt,
    required MilkType milkType,
    required int amountMl,
    String notes = '',
  }) async {
    if (amountMl < 1 || amountMl > 1000) {
      throw const TrackingValidationException(
        'Bottle amount must be between 1 and 1000 mL.',
      );
    }
    _validateNotes(notes);
    final tsUtc = loggedAt.toUtc();
    final db = await _databaseService.database;
    await db.update(
      'bottles',
      {
        'logged_at': TrackingFormatters.toUtcIso(tsUtc),
        'milk_type': milkType.storageValue,
        'amount_ml': amountMl,
        'notes': notes.trim(),
      },
      where: 'id = ? AND account_id = ?',
      whereArgs: [id, localAccountId],
    );
    return BottleRecord(
      id: id,
      loggedAt: tsUtc,
      milkType: milkType,
      amountMl: amountMl,
      notes: notes.trim(),
    );
  }

  // ---------------------------------------------------------------------------
  // E. Pumping (`pumps`)
  // ---------------------------------------------------------------------------

  Future<PumpRecord> logPump({
    required PumpSide side,
    int amountMl = 0,
    int durationMinutes = 0,
    DateTime? loggedAt,
    String notes = '',
  }) async {
    _validatePump(amountMl, durationMinutes, notes);
    final nowUtc = _nowUtc();
    final tsUtc = (loggedAt ?? nowUtc).toUtc();
    final db = await _databaseService.database;

    final id = await db.insert('pumps', {
      'account_id': localAccountId,
      'logged_at': TrackingFormatters.toUtcIso(tsUtc),
      'side': side.storageValue,
      'amount_ml': amountMl,
      'duration_minutes': durationMinutes,
      'notes': notes.trim(),
      'created_at': TrackingFormatters.toUtcIso(nowUtc),
      'deleted_at': null,
    });
    return PumpRecord(
      id: id,
      loggedAt: tsUtc,
      side: side,
      amountMl: amountMl,
      durationMinutes: durationMinutes,
      notes: notes.trim(),
    );
  }

  Future<PumpRecord> updatePump({
    required int id,
    required DateTime loggedAt,
    required PumpSide side,
    int amountMl = 0,
    int durationMinutes = 0,
    String notes = '',
  }) async {
    _validatePump(amountMl, durationMinutes, notes);
    final tsUtc = loggedAt.toUtc();
    final db = await _databaseService.database;
    await db.update(
      'pumps',
      {
        'logged_at': TrackingFormatters.toUtcIso(tsUtc),
        'side': side.storageValue,
        'amount_ml': amountMl,
        'duration_minutes': durationMinutes,
        'notes': notes.trim(),
      },
      where: 'id = ? AND account_id = ?',
      whereArgs: [id, localAccountId],
    );
    return PumpRecord(
      id: id,
      loggedAt: tsUtc,
      side: side,
      amountMl: amountMl,
      durationMinutes: durationMinutes,
      notes: notes.trim(),
    );
  }

  void _validatePump(int amountMl, int durationMinutes, String notes) {
    if (amountMl < 0 || amountMl > 1000) {
      throw const TrackingValidationException(
        'Pump amount must be between 0 and 1000 mL.',
      );
    }
    if (durationMinutes < 0 || durationMinutes > 180) {
      throw const TrackingValidationException(
        'Pump duration must be between 0 and 180 minutes.',
      );
    }
    if (amountMl <= 0 && durationMinutes <= 0) {
      throw const TrackingValidationException(
        'Enter an amount or duration greater than 0.',
      );
    }
    _validateNotes(notes);
  }

  // ---------------------------------------------------------------------------
  // F. Solids (`solids`)
  // ---------------------------------------------------------------------------

  Future<SolidRecord> logSolid({
    required String food,
    SolidPortion portion = SolidPortion.none,
    SolidReaction reaction = SolidReaction.none,
    DateTime? loggedAt,
    String notes = '',
  }) async {
    final trimmed = food.trim();
    if (trimmed.isEmpty || trimmed.length > 120) {
      throw const TrackingValidationException(
        'Food name is required (max 120 characters).',
      );
    }
    _validateNotes(notes);
    final nowUtc = _nowUtc();
    final tsUtc = (loggedAt ?? nowUtc).toUtc();
    final db = await _databaseService.database;

    final id = await db.insert('solids', {
      'account_id': localAccountId,
      'logged_at': TrackingFormatters.toUtcIso(tsUtc),
      'food': trimmed,
      'portion': portion.storageValue,
      'reaction': reaction.storageValue,
      'notes': notes.trim(),
      'created_at': TrackingFormatters.toUtcIso(nowUtc),
      'deleted_at': null,
    });
    return SolidRecord(
      id: id,
      loggedAt: tsUtc,
      food: trimmed,
      portion: portion,
      reaction: reaction,
      notes: notes.trim(),
    );
  }

  Future<SolidRecord> updateSolid({
    required int id,
    required DateTime loggedAt,
    required String food,
    SolidPortion portion = SolidPortion.none,
    SolidReaction reaction = SolidReaction.none,
    String notes = '',
  }) async {
    final trimmed = food.trim();
    if (trimmed.isEmpty || trimmed.length > 120) {
      throw const TrackingValidationException(
        'Food name is required (max 120 characters).',
      );
    }
    _validateNotes(notes);
    final tsUtc = loggedAt.toUtc();
    final db = await _databaseService.database;
    await db.update(
      'solids',
      {
        'logged_at': TrackingFormatters.toUtcIso(tsUtc),
        'food': trimmed,
        'portion': portion.storageValue,
        'reaction': reaction.storageValue,
        'notes': notes.trim(),
      },
      where: 'id = ? AND account_id = ?',
      whereArgs: [id, localAccountId],
    );
    return SolidRecord(
      id: id,
      loggedAt: tsUtc,
      food: trimmed,
      portion: portion,
      reaction: reaction,
      notes: notes.trim(),
    );
  }

  // ---------------------------------------------------------------------------
  // G. Growth Measurements (`growth`)
  // ---------------------------------------------------------------------------

  Future<GrowthRecord> logGrowth({
    int weightG = 0,
    int heightMm = 0,
    int headMm = 0,
    DateTime? loggedAt,
    String notes = '',
  }) async {
    final nowUtc = _nowUtc();
    final tsUtc = (loggedAt ?? nowUtc).toUtc();
    _validateGrowth(tsUtc, nowUtc, weightG, heightMm, headMm, notes);
    final db = await _databaseService.database;

    final id = await db.insert('growth', {
      'account_id': localAccountId,
      'logged_at': TrackingFormatters.toUtcIso(tsUtc),
      'weight_g': weightG,
      'height_mm': heightMm,
      'head_mm': headMm,
      'notes': notes.trim(),
      'created_at': TrackingFormatters.toUtcIso(nowUtc),
      'deleted_at': null,
    });
    return GrowthRecord(
      id: id,
      loggedAt: tsUtc,
      weightG: weightG,
      heightMm: heightMm,
      headMm: headMm,
      notes: notes.trim(),
    );
  }

  Future<GrowthRecord> updateGrowth({
    required int id,
    required DateTime loggedAt,
    int weightG = 0,
    int heightMm = 0,
    int headMm = 0,
    String notes = '',
  }) async {
    final nowUtc = _nowUtc();
    final tsUtc = loggedAt.toUtc();
    _validateGrowth(tsUtc, nowUtc, weightG, heightMm, headMm, notes);
    final db = await _databaseService.database;
    await db.update(
      'growth',
      {
        'logged_at': TrackingFormatters.toUtcIso(tsUtc),
        'weight_g': weightG,
        'height_mm': heightMm,
        'head_mm': headMm,
        'notes': notes.trim(),
      },
      where: 'id = ? AND account_id = ?',
      whereArgs: [id, localAccountId],
    );
    return GrowthRecord(
      id: id,
      loggedAt: tsUtc,
      weightG: weightG,
      heightMm: heightMm,
      headMm: headMm,
      notes: notes.trim(),
    );
  }

  void _validateGrowth(
    DateTime tsUtc,
    DateTime nowUtc,
    int weightG,
    int heightMm,
    int headMm,
    String notes,
  ) {
    if (tsUtc.isAfter(nowUtc.add(const Duration(hours: 24)))) {
      throw const TrackingValidationException(
        'Growth measurement date cannot be more than 24 hours in the future.',
      );
    }
    if (weightG < 0 || weightG > 100000) {
      throw const TrackingValidationException('Weight out of valid range.');
    }
    if (heightMm < 0 || heightMm > 2500) {
      throw const TrackingValidationException('Height out of valid range.');
    }
    if (headMm < 0 || headMm > 1000) {
      throw const TrackingValidationException(
        'Head circumference out of valid range.',
      );
    }
    if (weightG <= 0 && heightMm <= 0 && headMm <= 0) {
      throw const TrackingValidationException(
        'Enter at least one measurement (weight, height, or head).',
      );
    }
    _validateNotes(notes);
  }

  // ---------------------------------------------------------------------------
  // Soft Delete & Undo
  // ---------------------------------------------------------------------------

  Future<void> softDelete(EventKind kind, int id) async {
    final db = await _databaseService.database;
    await db.update(
      kind.tableName,
      {'deleted_at': TrackingFormatters.toUtcIso(_nowUtc())},
      where: 'id = ? AND account_id = ?',
      whereArgs: [id, localAccountId],
    );
  }

  Future<void> restoreDeleted(EventKind kind, int id) async {
    final db = await _databaseService.database;
    await db.update(
      kind.tableName,
      {'deleted_at': null},
      where: 'id = ? AND account_id = ?',
      whereArgs: [id, localAccountId],
    );
  }

  // ---------------------------------------------------------------------------
  // Dashboard & Unified Timeline Queries
  // ---------------------------------------------------------------------------

  Future<HomeStatusSummary> getHomeSummary({
    String nightStart = '19:00',
    String nightEnd = '07:00',
  }) async {
    final db = await _databaseService.database;
    final activeFeed = await getActiveFeed();

    final lastFeedRows = await db.query(
      'feeds',
      where: 'account_id = ? AND ended_at IS NOT NULL AND deleted_at IS NULL',
      whereArgs: [localAccountId],
      orderBy: 'ended_at DESC',
      limit: 1,
    );
    final lastCompletedFeed = lastFeedRows.isEmpty
        ? null
        : await _hydrateFeed(db, lastFeedRows.first);

    final lastWetRows = await db.query(
      'diapers',
      where:
          "account_id = ? AND type IN ('wet', 'both') AND deleted_at IS NULL",
      whereArgs: [localAccountId],
      orderBy: 'logged_at DESC',
      limit: 1,
    );
    final lastDirtyRows = await db.query(
      'diapers',
      where:
          "account_id = ? AND type IN ('dirty', 'both') AND deleted_at IS NULL",
      whereArgs: [localAccountId],
      orderBy: 'logged_at DESC',
      limit: 1,
    );

    final activeSleep = await getActiveSleep();
    final lastSleepRows = await db.query(
      'sleeps',
      where: 'account_id = ? AND ended_at IS NOT NULL AND deleted_at IS NULL',
      whereArgs: [localAccountId],
      orderBy: 'ended_at DESC',
      limit: 1,
    );

    // Compute today's sleep split in local time
    final nowLocal = _nowUtc().toLocal();
    final dayStartLocal = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final dayEndLocal = dayStartLocal.add(const Duration(days: 1));
    final recentSleeps = await db.query(
      'sleeps',
      where: 'account_id = ? AND deleted_at IS NULL',
      whereArgs: [localAccountId],
      orderBy: 'started_at DESC',
      limit: 30,
    );

    var nightTotal = Duration.zero;
    var dayTotal = Duration.zero;
    for (final row in recentSleeps) {
      final s = _mapSleep(row);
      final sStart = s.startedAt.toLocal();
      final sEnd = (s.endedAt ?? _nowUtc()).toLocal();
      if (!sEnd.isAfter(dayStartLocal) || !sStart.isBefore(dayEndLocal)) {
        continue;
      }
      final clampedStart = sStart.isBefore(dayStartLocal) ? dayStartLocal : sStart;
      final clampedEnd = sEnd.isAfter(dayEndLocal) ? dayEndLocal : sEnd;
      final split = TrackingFormatters.splitSleepDayNight(
        startLocal: clampedStart,
        endLocal: clampedEnd,
        nightStart: nightStart,
        nightEnd: nightEnd,
      );
      nightTotal += split.night;
      dayTotal += split.day;
    }

    return HomeStatusSummary(
      activeFeed: activeFeed,
      lastCompletedFeed: lastCompletedFeed,
      lastWetDiaper: lastWetRows.isEmpty ? null : _mapDiaper(lastWetRows.first),
      lastDirtyDiaper:
          lastDirtyRows.isEmpty ? null : _mapDiaper(lastDirtyRows.first),
      activeSleep: activeSleep,
      lastCompletedSleep:
          lastSleepRows.isEmpty ? null : _mapSleep(lastSleepRows.first),
      todaySleepSplit: SleepSplit(night: nightTotal, day: dayTotal),
    );
  }

  Future<List<TimelineEvent>> getTimelinePage({
    EventKind? kindFilter,
    DateTime? beforeUtc,
    int limit = 25,
  }) async {
    final db = await _databaseService.database;
    final beforeIso =
        beforeUtc != null ? TrackingFormatters.toUtcIso(beforeUtc) : null;
    final kinds = kindFilter != null ? [kindFilter] : EventKind.values;
    final collected = <TimelineEvent>[];

    for (final kind in kinds) {
      final tsCol = (kind == EventKind.feed || kind == EventKind.sleep)
          ? 'started_at'
          : 'logged_at';
      final where = beforeIso != null
          ? 'account_id = ? AND deleted_at IS NULL AND $tsCol < ?'
          : 'account_id = ? AND deleted_at IS NULL';
      final args = beforeIso != null
          ? [localAccountId, beforeIso]
          : [localAccountId];

      final rows = await db.query(
        kind.tableName,
        where: where,
        whereArgs: args,
        orderBy: '$tsCol DESC',
        limit: limit,
      );

      for (final row in rows) {
        switch (kind) {
          case EventKind.feed:
            final f = await _hydrateFeed(db, row);
            collected.add(
              TimelineEvent(
                kind: kind,
                id: f.id,
                timestamp: f.startedAt,
                feed: f,
              ),
            );
          case EventKind.diaper:
            final d = _mapDiaper(row);
            collected.add(
              TimelineEvent(
                kind: kind,
                id: d.id,
                timestamp: d.loggedAt,
                diaper: d,
              ),
            );
          case EventKind.sleep:
            final s = _mapSleep(row);
            collected.add(
              TimelineEvent(
                kind: kind,
                id: s.id,
                timestamp: s.startedAt,
                sleep: s,
              ),
            );
          case EventKind.bottle:
            final b = _mapBottle(row);
            collected.add(
              TimelineEvent(
                kind: kind,
                id: b.id,
                timestamp: b.loggedAt,
                bottle: b,
              ),
            );
          case EventKind.pump:
            final p = _mapPump(row);
            collected.add(
              TimelineEvent(
                kind: kind,
                id: p.id,
                timestamp: p.loggedAt,
                pump: p,
              ),
            );
          case EventKind.solid:
            final so = _mapSolid(row);
            collected.add(
              TimelineEvent(
                kind: kind,
                id: so.id,
                timestamp: so.loggedAt,
                solid: so,
              ),
            );
          case EventKind.growth:
            final g = _mapGrowth(row);
            collected.add(
              TimelineEvent(
                kind: kind,
                id: g.id,
                timestamp: g.loggedAt,
                growth: g,
              ),
            );
        }
      }
    }

    collected.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    if (collected.length > limit) {
      return collected.sublist(0, limit);
    }
    return collected;
  }

  Future<List<TimelineEvent>> getTodayEvents() async {
    final nowLocal = _nowUtc().toLocal();
    final dayStartUtc =
        DateTime(nowLocal.year, nowLocal.month, nowLocal.day).toUtc();
    final recent = await getTimelinePage(limit: 40);
    return recent.where((e) => !e.timestamp.isBefore(dayStartUtc)).toList();
  }

  /// Fetches domain records within the trailing [days] window (plus all growth
  /// measurements for the full WHO curve).
  Future<({
    List<FeedRecord> feeds,
    List<SleepRecord> sleeps,
    List<DiaperRecord> diapers,
    List<BottleRecord> bottles,
    List<PumpRecord> pumps,
    List<SolidRecord> solids,
    List<GrowthRecord> growth,
  })> getRangeData({required int days}) async {
    final db = await _databaseService.database;
    final cutoffUtc = _nowUtc().subtract(Duration(days: days + 1));
    final cutoffIso = TrackingFormatters.toUtcIso(cutoffUtc);

    final feedRows = await db.query(
      'feeds',
      where: 'account_id = ? AND deleted_at IS NULL AND started_at >= ?',
      whereArgs: [localAccountId, cutoffIso],
      orderBy: 'started_at DESC',
    );
    final feeds = <FeedRecord>[];
    for (final row in feedRows) {
      feeds.add(await _hydrateFeed(db, row));
    }

    final sleepRows = await db.query(
      'sleeps',
      where: 'account_id = ? AND deleted_at IS NULL AND started_at >= ?',
      whereArgs: [localAccountId, cutoffIso],
      orderBy: 'started_at DESC',
    );
    final diaperRows = await db.query(
      'diapers',
      where: 'account_id = ? AND deleted_at IS NULL AND logged_at >= ?',
      whereArgs: [localAccountId, cutoffIso],
      orderBy: 'logged_at DESC',
    );
    final bottleRows = await db.query(
      'bottles',
      where: 'account_id = ? AND deleted_at IS NULL AND logged_at >= ?',
      whereArgs: [localAccountId, cutoffIso],
      orderBy: 'logged_at DESC',
    );
    final pumpRows = await db.query(
      'pumps',
      where: 'account_id = ? AND deleted_at IS NULL AND logged_at >= ?',
      whereArgs: [localAccountId, cutoffIso],
      orderBy: 'logged_at DESC',
    );
    final solidRows = await db.query(
      'solids',
      where: 'account_id = ? AND deleted_at IS NULL AND logged_at >= ?',
      whereArgs: [localAccountId, cutoffIso],
      orderBy: 'logged_at DESC',
    );
    final growthRows = await db.query(
      'growth',
      where: 'account_id = ? AND deleted_at IS NULL',
      whereArgs: [localAccountId],
      orderBy: 'logged_at ASC',
    );

    return (
      feeds: feeds,
      sleeps: sleepRows.map(_mapSleep).toList(),
      diapers: diaperRows.map(_mapDiaper).toList(),
      bottles: bottleRows.map(_mapBottle).toList(),
      pumps: pumpRows.map(_mapPump).toList(),
      solids: solidRows.map(_mapSolid).toList(),
      growth: growthRows.map(_mapGrowth).toList(),
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  void _validateNotes(String notes) {
    if (notes.trim().length > 500) {
      throw const TrackingValidationException(
        'Notes cannot exceed 500 characters.',
      );
    }
  }

  Future<FeedRecord?> _fetchFeedById(DatabaseExecutor db, int id) async {
    final rows = await db.query('feeds', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return _hydrateFeed(db, rows.first);
  }

  Future<FeedRecord> _hydrateFeed(
    DatabaseExecutor db,
    Map<String, Object?> row,
  ) async {
    final feedId = row['id']! as int;
    final segRows = await db.query(
      'feed_segments',
      where: 'feed_id = ?',
      whereArgs: [feedId],
      orderBy: 'started_at ASC, id ASC',
    );
    final segments = segRows
        .map(
          (s) => FeedSegment(
            id: s['id']! as int,
            feedId: feedId,
            side: FeedSide.fromStorage(s['side']! as String),
            startedAt: TrackingFormatters.parseUtc(s['started_at']! as String),
            endedAt: s['ended_at'] != null
                ? TrackingFormatters.parseUtc(s['ended_at']! as String)
                : null,
          ),
        )
        .toList();

    return FeedRecord(
      id: feedId,
      startedAt: TrackingFormatters.parseUtc(row['started_at']! as String),
      endedAt: row['ended_at'] != null
          ? TrackingFormatters.parseUtc(row['ended_at']! as String)
          : null,
      lastSide: FeedSide.fromStorage(row['last_side']! as String),
      segments: segments,
      notes: (row['notes'] as String?) ?? '',
    );
  }

  DiaperRecord _mapDiaper(Map<String, Object?> row) => DiaperRecord(
        id: row['id']! as int,
        loggedAt: TrackingFormatters.parseUtc(row['logged_at']! as String),
        kind: DiaperKind.fromStorage(row['type']! as String),
        color: StoolColor.fromStorage((row['color'] as String?) ?? ''),
        consistency:
            StoolConsistency.fromStorage((row['consistency'] as String?) ?? ''),
        notes: (row['notes'] as String?) ?? '',
      );

  SleepRecord _mapSleep(Map<String, Object?> row) => SleepRecord(
        id: row['id']! as int,
        startedAt: TrackingFormatters.parseUtc(row['started_at']! as String),
        endedAt: row['ended_at'] != null
            ? TrackingFormatters.parseUtc(row['ended_at']! as String)
            : null,
        notes: (row['notes'] as String?) ?? '',
      );

  BottleRecord _mapBottle(Map<String, Object?> row) => BottleRecord(
        id: row['id']! as int,
        loggedAt: TrackingFormatters.parseUtc(row['logged_at']! as String),
        milkType: MilkType.fromStorage(row['milk_type']! as String),
        amountMl: row['amount_ml']! as int,
        notes: (row['notes'] as String?) ?? '',
      );

  PumpRecord _mapPump(Map<String, Object?> row) => PumpRecord(
        id: row['id']! as int,
        loggedAt: TrackingFormatters.parseUtc(row['logged_at']! as String),
        side: PumpSide.fromStorage(row['side']! as String),
        amountMl: row['amount_ml']! as int,
        durationMinutes: row['duration_minutes']! as int,
        notes: (row['notes'] as String?) ?? '',
      );

  SolidRecord _mapSolid(Map<String, Object?> row) => SolidRecord(
        id: row['id']! as int,
        loggedAt: TrackingFormatters.parseUtc(row['logged_at']! as String),
        food: row['food']! as String,
        portion: SolidPortion.fromStorage((row['portion'] as String?) ?? ''),
        reaction: SolidReaction.fromStorage((row['reaction'] as String?) ?? ''),
        notes: (row['notes'] as String?) ?? '',
      );

  GrowthRecord _mapGrowth(Map<String, Object?> row) => GrowthRecord(
        id: row['id']! as int,
        loggedAt: TrackingFormatters.parseUtc(row['logged_at']! as String),
        weightG: row['weight_g']! as int,
        heightMm: row['height_mm']! as int,
        headMm: row['head_mm']! as int,
        notes: (row['notes'] as String?) ?? '',
      );
}
