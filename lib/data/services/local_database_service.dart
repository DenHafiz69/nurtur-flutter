import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Local-first SQLite database service implementing the canonical schema in
/// SPECS.md Section 5.
class LocalDatabaseService {
  LocalDatabaseService({
    DatabaseFactory? factory,
    this._customPath,
  })  : _factory = factory ?? databaseFactory;

  static const int schemaVersion = 2;
  static const String databaseFileName = 'nurtur.db';

  final DatabaseFactory _factory;
  final String? _customPath;
  Database? _database;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    final dbPath = await _resolvePath();
    _database = await _factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return _database!;
  }

  Future<String> _resolvePath() async {
    if (_customPath != null) return _customPath;
    final dir = await getApplicationDocumentsDirectory();
    return p.join(dir.path, databaseFileName);
  }

  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();

    batch.execute('''
      CREATE TABLE accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        created_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    batch.execute('''
      CREATE TABLE settings (
        account_id INTEGER NOT NULL DEFAULT 0,
        key TEXT NOT NULL,
        value TEXT NOT NULL,
        PRIMARY KEY (account_id, key)
      )
    ''');

    batch.execute('''
      CREATE TABLE feeds (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL DEFAULT 0,
        started_at TEXT NOT NULL,
        ended_at TEXT,
        last_side TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    batch.execute('''
      CREATE TABLE feed_segments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL DEFAULT 0,
        feed_id INTEGER NOT NULL,
        side TEXT NOT NULL,
        started_at TEXT NOT NULL,
        ended_at TEXT,
        FOREIGN KEY (feed_id) REFERENCES feeds(id) ON DELETE CASCADE
      )
    ''');

    batch.execute('''
      CREATE TABLE diapers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL DEFAULT 0,
        logged_at TEXT NOT NULL,
        type TEXT NOT NULL,
        color TEXT NOT NULL DEFAULT '',
        consistency TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    batch.execute('''
      CREATE TABLE sleeps (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL DEFAULT 0,
        started_at TEXT NOT NULL,
        ended_at TEXT,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    batch.execute('''
      CREATE TABLE bottles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL DEFAULT 0,
        logged_at TEXT NOT NULL,
        milk_type TEXT NOT NULL,
        amount_ml INTEGER NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    batch.execute('''
      CREATE TABLE pumps (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL DEFAULT 0,
        logged_at TEXT NOT NULL,
        side TEXT NOT NULL,
        amount_ml INTEGER NOT NULL DEFAULT 0,
        duration_minutes INTEGER NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    batch.execute('''
      CREATE TABLE solids (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL DEFAULT 0,
        logged_at TEXT NOT NULL,
        food TEXT NOT NULL,
        portion TEXT NOT NULL DEFAULT '',
        reaction TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    batch.execute('''
      CREATE TABLE growth (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL DEFAULT 0,
        logged_at TEXT NOT NULL,
        weight_g INTEGER NOT NULL DEFAULT 0,
        height_mm INTEGER NOT NULL DEFAULT 0,
        head_mm INTEGER NOT NULL DEFAULT 0,
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    batch.execute('''
      CREATE TABLE periods (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL DEFAULT 0,
        start_date TEXT NOT NULL,
        end_date TEXT NOT NULL DEFAULT '',
        notes TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    batch.execute('''
      CREATE TABLE album_photos (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_id INTEGER NOT NULL DEFAULT 0,
        upload_id TEXT NOT NULL,
        taken_at TEXT NOT NULL,
        taken_at_source TEXT NOT NULL DEFAULT '',
        caption TEXT NOT NULL DEFAULT '',
        favorite INTEGER NOT NULL DEFAULT 0,
        tag TEXT NOT NULL DEFAULT '',
        location_name TEXT NOT NULL DEFAULT '',
        location_lat REAL,
        location_lng REAL,
        width INTEGER NOT NULL DEFAULT 0,
        height INTEGER NOT NULL DEFAULT 0,
        bytes INTEGER NOT NULL DEFAULT 0,
        thumb_bytes INTEGER NOT NULL DEFAULT 0,
        content_type TEXT NOT NULL DEFAULT 'image/webp',
        full_key TEXT NOT NULL DEFAULT '',
        thumb_key TEXT NOT NULL DEFAULT '',
        created_at TEXT NOT NULL,
        deleted_at TEXT,
        UNIQUE (account_id, upload_id)
      )
    ''');

    // Helpful indices for timeline & active-session queries
    batch.execute(
      'CREATE INDEX idx_feeds_account_started ON feeds (account_id, started_at DESC)',
    );
    batch.execute(
      'CREATE INDEX idx_feed_segments_feed ON feed_segments (feed_id)',
    );
    batch.execute(
      'CREATE INDEX idx_diapers_account_logged ON diapers (account_id, logged_at DESC)',
    );
    batch.execute(
      'CREATE INDEX idx_sleeps_account_started ON sleeps (account_id, started_at DESC)',
    );
    batch.execute(
      'CREATE INDEX idx_bottles_account_logged ON bottles (account_id, logged_at DESC)',
    );
    batch.execute(
      'CREATE INDEX idx_pumps_account_logged ON pumps (account_id, logged_at DESC)',
    );
    batch.execute(
      'CREATE INDEX idx_solids_account_logged ON solids (account_id, logged_at DESC)',
    );
    batch.execute(
      'CREATE INDEX idx_growth_account_logged ON growth (account_id, logged_at DESC)',
    );
    batch.execute(
      'CREATE INDEX idx_periods_account_start ON periods (account_id, start_date DESC)',
    );
    batch.execute(
      'CREATE INDEX idx_album_photos_account_taken ON album_photos (account_id, taken_at DESC)',
    );

    _createSyncOutbox(batch);

    await batch.commit(noResult: true);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      final batch = db.batch();
      _createSyncOutbox(batch);
      await batch.commit(noResult: true);
    }
  }

  void _createSyncOutbox(Batch batch) {
    batch.execute('''
      CREATE TABLE IF NOT EXISTS sync_outbox (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        entity_kind TEXT NOT NULL,
        entity_id INTEGER NOT NULL,
        operation TEXT NOT NULL,
        client_uuid TEXT NOT NULL UNIQUE,
        payload_json TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        synced_at TEXT
      )
    ''');
    batch.execute(
      'CREATE INDEX IF NOT EXISTS idx_sync_outbox_pending ON sync_outbox (synced_at, updated_at ASC)',
    );
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
