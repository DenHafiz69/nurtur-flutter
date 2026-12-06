import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:nurtur/data/repositories/album_repository.dart';
import 'package:nurtur/data/repositories/tracking_repository.dart';
import 'package:nurtur/data/services/export_service.dart';
import 'package:nurtur/data/services/local_database_service.dart';
import 'package:nurtur/data/services/photo_pipeline_service.dart';
import 'package:nurtur/domain/models/album_photo.dart';
import 'package:nurtur/domain/models/tracking_events.dart';
import 'package:nurtur/domain/utils/album_parsers.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('normalizes hashtags to #lowercase-kebab and enforces limits', () {
    expect(
      AlbumParsers.normalizeHashtags('First Smile, #PARK, bath_time, #park'),
      '#first #smile #park #bath_time',
    );
    expect(
      () => AlbumParsers.normalizeHashtags('a b c d e f g h i'),
      throwsA(isA<TrackingValidationException>()),
    );
  });

  test('parses Google Maps URLs, GPS coordinates, and rejects non-Google URLs',
      () {
    final fromBang = AlbumParsers.parseLocation(
      'https://www.google.com/maps/place/Central+Park/@40.78,-73.96,15z/data=!3d40.785091!4d-73.968285',
    );
    expect(fromBang.name, 'Central Park');
    expect(fromBang.lat, closeTo(40.785091, 0.0001));
    expect(fromBang.lng, closeTo(-73.968285, 0.0001));

    final fromCoords = AlbumParsers.parseLocation('3.1390, 101.6869');
    expect(fromCoords.hasCoordinates, isTrue);
    expect(fromCoords.lat, closeTo(3.139, 0.0001));

    final fromNamed =
        AlbumParsers.parseLocation('KLCC Park (3.1558, 101.7145)');
    expect(fromNamed.name, 'KLCC Park');
    expect(fromNamed.lng, closeTo(101.7145, 0.0001));

    expect(
      () => AlbumParsers.parseLocation('https://example.com/not-google'),
      throwsA(isA<TrackingValidationException>()),
    );
  });

  test('processes photos in isolate and exports JSON, CSV, SQL, & partitioned ZIP',
      () async {
    final tempRoot = await Directory.systemTemp.createTemp('nurtur_p4_test_');
    addTearDown(() async {
      if (tempRoot.existsSync()) await tempRoot.delete(recursive: true);
    });

    // Create 2 synthetic source JPEG images
    final src1 = File(p.join(tempRoot.path, 'src1.jpg'));
    final src2 = File(p.join(tempRoot.path, 'src2.jpg'));
    final sampleImg = img.Image(width: 600, height: 400);
    img.fill(sampleImg, color: img.ColorRgb8(255, 217, 199));
    final jpgBytes = img.encodeJpg(sampleImg, quality: 80);
    await src1.writeAsBytes(jpgBytes);
    await src2.writeAsBytes(jpgBytes);

    final dbService = LocalDatabaseService(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    addTearDown(dbService.close);

    final pipeline = PhotoPipelineService(
      customPhotoDir: p.join(tempRoot.path, 'photos'),
    );
    final albumRepo = AlbumRepository(
      databaseService: dbService,
      pipelineService: pipeline,
    );
    final trackingRepo = TrackingRepository(databaseService: dbService);
    final exportService = ExportService(
      databaseService: dbService,
      photoPipelineService: pipeline,
      customExportDir: p.join(tempRoot.path, 'exports'),
    );

    final processed = await pipeline.processBatch([src1.path, src2.path]);
    expect(processed.length, 2);
    expect(processed.first.width, 600);
    expect(processed.first.thumbBytes, greaterThan(0));

    final p1 = await albumRepo.insertProcessedPhoto(
      processed: processed[0],
      caption: 'Morning smile',
      rawHashtags: '#smile #morning',
      rawLocation: 'Home',
    );
    await albumRepo.insertProcessedPhoto(
      processed: processed[1],
      caption: 'Nap time',
      rawHashtags: '#nap',
    );

    final smileOnly = await albumRepo.listPhotos(
      filter: const AlbumFilter.hashtag('#smile'),
    );
    expect(smileOnly.length, 1);
    expect(smileOnly.first.id, p1.id);

    await trackingRepo.logDiaper(kind: DiaperKind.wet, notes: 'quick check');

    // JSON export
    final jsonFile = await exportService.exportJson();
    final decoded =
        jsonDecode(await jsonFile.readAsString()) as Map<String, dynamic>;
    expect((decoded['diapers'] as List).length, 1);
    expect((decoded['album_photos'] as List).length, 2);

    // CSV export
    final csvFile = await exportService.exportCsv();
    final csvText = await csvFile.readAsString();
    expect(csvText, contains('kind,timestamp,ended_at'));
    expect(csvText, contains('diaper'));

    // SQL export
    final sqlFile = await exportService.exportSql();
    final sqlText = await sqlFile.readAsString();
    expect(sqlText, contains('BEGIN TRANSACTION;'));
    expect(sqlText, contains('INSERT INTO diapers'));

    // Partitioned uncompressed ZIP export (force tiny limit -> 2 parts)
    final zips = await exportService.exportPhotosZip(
      maxPartBytes: processed[0].bytes + 300,
    );
    expect(zips.length, 2);
    expect(zips[0].path, contains('-part-1-of-2.zip'));
    expect(zips[1].path, contains('-part-2-of-2.zip'));
    final decodedZip = ZipDecoder().decodeBytes(await zips[0].readAsBytes());
    expect(decodedZip.files.length, 1);
  });
}
