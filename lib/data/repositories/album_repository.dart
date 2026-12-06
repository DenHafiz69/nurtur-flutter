import 'package:sqflite/sqflite.dart';

import '../../domain/models/album_photo.dart';
import '../../domain/models/tracking_events.dart';
import '../../domain/utils/album_parsers.dart';
import '../../domain/utils/tracking_formatters.dart';
import '../services/local_database_service.dart';
import '../services/photo_pipeline_service.dart';

/// Local-first SQLite repository for `album_photos`.
class AlbumRepository {
  AlbumRepository({
    required this._databaseService,
    required this._pipelineService,
  });

  static const int localAccountId = 0;

  final LocalDatabaseService _databaseService;
  final PhotoPipelineService _pipelineService;

  Future<List<AlbumPhoto>> listPhotos({
    AlbumFilter filter = const AlbumFilter.all(),
  }) async {
    final db = await _databaseService.database;
    var where = 'account_id = ? AND deleted_at IS NULL';
    final args = <Object>[localAccountId];

    if (filter.kind == AlbumFilterKind.favorites) {
      where += ' AND favorite = 1';
    }

    final rows = await db.query(
      'album_photos',
      where: where,
      whereArgs: args,
      orderBy: 'taken_at DESC, id DESC',
    );
    var photos = rows.map(_mapRow).toList();

    if (filter.kind == AlbumFilterKind.hashtag && filter.hashtag != null) {
      photos = photos
          .where((p) => p.hashtags.contains(filter.hashtag))
          .toList();
    }
    return photos;
  }

  Future<List<String>> listDistinctHashtags() async {
    final all = await listPhotos();
    final set = <String>{};
    for (final p in all) {
      set.addAll(p.hashtags);
    }
    final list = set.toList()..sort();
    return list;
  }

  Future<AlbumPhoto> insertProcessedPhoto({
    required ProcessedPhotoResult processed,
    String caption = '',
    String rawHashtags = '',
    String rawLocation = '',
    bool useExifLocationIfBlank = true,
  }) async {
    final trimmedCaption = caption.trim();
    if (trimmedCaption.length > AlbumParsers.maxCaptionLength) {
      throw const TrackingValidationException(
        'Caption cannot exceed 280 characters.',
      );
    }
    final normalizedTags = AlbumParsers.normalizeHashtags(rawHashtags);
    ParsedLocation loc = AlbumParsers.parseLocation(rawLocation);
    if (loc.isEmpty &&
        useExifLocationIfBlank &&
        processed.exifLat != null &&
        processed.exifLng != null) {
      loc = ParsedLocation(
        name: '',
        lat: processed.exifLat,
        lng: processed.exifLng,
      );
    }

    final db = await _databaseService.database;
    final nowUtc = DateTime.now().toUtc();
    final id = await db.insert(
      'album_photos',
      {
        'account_id': localAccountId,
        'upload_id': processed.uploadId,
        'taken_at': TrackingFormatters.toUtcIso(processed.takenAt),
        'taken_at_source': processed.takenAtSource,
        'caption': trimmedCaption,
        'favorite': 0,
        'tag': normalizedTags,
        'location_name': loc.name,
        'location_lat': loc.lat,
        'location_lng': loc.lng,
        'width': processed.width,
        'height': processed.height,
        'bytes': processed.bytes,
        'thumb_bytes': processed.thumbBytes,
        'content_type': processed.contentType,
        'full_key': processed.fullKey,
        'thumb_key': processed.thumbKey,
        'created_at': TrackingFormatters.toUtcIso(nowUtc),
        'deleted_at': null,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    final rows = await db.query(
      'album_photos',
      where: 'id = ?',
      whereArgs: [id],
    );
    return _mapRow(rows.first);
  }

  Future<AlbumPhoto> updatePhotoDetails({
    required int id,
    required DateTime takenAt,
    required String caption,
    required String rawHashtags,
    required String rawLocation,
    required bool favorite,
  }) async {
    final trimmedCaption = caption.trim();
    if (trimmedCaption.length > AlbumParsers.maxCaptionLength) {
      throw const TrackingValidationException(
        'Caption cannot exceed 280 characters.',
      );
    }
    final normalizedTags = AlbumParsers.normalizeHashtags(rawHashtags);
    final loc = AlbumParsers.parseLocation(rawLocation);

    final db = await _databaseService.database;
    await db.update(
      'album_photos',
      {
        'taken_at': TrackingFormatters.toUtcIso(takenAt.toUtc()),
        'caption': trimmedCaption,
        'tag': normalizedTags,
        'location_name': loc.name,
        'location_lat': loc.lat,
        'location_lng': loc.lng,
        'favorite': favorite ? 1 : 0,
      },
      where: 'id = ? AND account_id = ?',
      whereArgs: [id, localAccountId],
    );
    final rows = await db.query('album_photos', where: 'id = ?', whereArgs: [id]);
    return _mapRow(rows.first);
  }

  Future<void> toggleFavorite(int id, bool favorite) async {
    final db = await _databaseService.database;
    await db.update(
      'album_photos',
      {'favorite': favorite ? 1 : 0},
      where: 'id = ? AND account_id = ?',
      whereArgs: [id, localAccountId],
    );
  }

  Future<void> softDeletePhoto(int id) async {
    final db = await _databaseService.database;
    await db.update(
      'album_photos',
      {'deleted_at': TrackingFormatters.toUtcIso(DateTime.now().toUtc())},
      where: 'id = ? AND account_id = ?',
      whereArgs: [id, localAccountId],
    );
  }

  Future<void> restorePhoto(int id) async {
    final db = await _databaseService.database;
    await db.update(
      'album_photos',
      {'deleted_at': null},
      where: 'id = ? AND account_id = ?',
      whereArgs: [id, localAccountId],
    );
  }

  /// Purges locally soft-deleted photos older than 30 days from both disk and DB.
  Future<int> purgeExpiredDeletedPhotos() async {
    final db = await _databaseService.database;
    final cutoff = TrackingFormatters.toUtcIso(
      DateTime.now().toUtc().subtract(const Duration(days: 30)),
    );
    final expired = await db.query(
      'album_photos',
      where:
          'account_id = ? AND deleted_at IS NOT NULL AND deleted_at < ?',
      whereArgs: [localAccountId, cutoff],
    );
    for (final row in expired) {
      final fullKey = (row['full_key'] as String?) ?? '';
      final thumbKey = (row['thumb_key'] as String?) ?? '';
      if (fullKey.isNotEmpty) {
        final f = await _pipelineService.resolveFile(fullKey);
        if (f.existsSync()) await f.delete();
      }
      if (thumbKey.isNotEmpty) {
        final f = await _pipelineService.resolveFile(thumbKey);
        if (f.existsSync()) await f.delete();
      }
      await db.delete('album_photos', where: 'id = ?', whereArgs: [row['id']]);
    }
    return expired.length;
  }

  AlbumPhoto _mapRow(Map<String, Object?> row) => AlbumPhoto(
        id: row['id']! as int,
        uploadId: row['upload_id']! as String,
        takenAt: TrackingFormatters.parseUtc(row['taken_at']! as String),
        takenAtSource: (row['taken_at_source'] as String?) ?? '',
        caption: (row['caption'] as String?) ?? '',
        favorite: (row['favorite'] as int? ?? 0) == 1,
        tag: (row['tag'] as String?) ?? '',
        locationName: (row['location_name'] as String?) ?? '',
        locationLat: (row['location_lat'] as num?)?.toDouble(),
        locationLng: (row['location_lng'] as num?)?.toDouble(),
        width: (row['width'] as int?) ?? 0,
        height: (row['height'] as int?) ?? 0,
        bytes: (row['bytes'] as int?) ?? 0,
        thumbBytes: (row['thumb_bytes'] as int?) ?? 0,
        contentType: (row['content_type'] as String?) ?? 'image/jpeg',
        fullKey: (row['full_key'] as String?) ?? '',
        thumbKey: (row['thumb_key'] as String?) ?? '',
        createdAt: TrackingFormatters.parseUtc(row['created_at']! as String),
      );
}
