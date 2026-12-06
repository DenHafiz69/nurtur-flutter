import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:exif/exif.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/models/album_photo.dart';

/// Local-first photo processing pipeline running EXIF extraction, orientation
/// baking, and resizing (2560px full + 480px thumb) in Dart background isolates.
class PhotoPipelineService {
  PhotoPipelineService({this._customPhotoDir});

  static const int maxQueueSize = 60;
  static const int maxConcurrentWorkers = 2;
  static const int maxFullEdge = 2560;
  static const int maxThumbEdge = 480;

  final String? _customPhotoDir;

  Future<Directory> resolvePhotoDirectory() async {
    if (_customPhotoDir != null) {
      final dir = Directory(_customPhotoDir);
      if (!dir.existsSync()) await dir.create(recursive: true);
      return dir;
    }
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'nurtur_photos'));
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir;
  }

  Future<File> resolveFile(String relativeKey) async {
    final dir = await resolvePhotoDirectory();
    return File(p.join(dir.path, relativeKey));
  }

  /// Processes up to 60 source files with at most 2 concurrent Dart isolates.
  Future<List<ProcessedPhotoResult>> processBatch(
    List<String> sourcePaths,
  ) async {
    final limited = sourcePaths.take(maxQueueSize).toList();
    final photoDir = await resolvePhotoDirectory();
    final results = List<ProcessedPhotoResult?>.filled(limited.length, null);

    var nextIndex = 0;
    Future<void> worker() async {
      while (true) {
        final idx = nextIndex;
        if (idx >= limited.length) return;
        nextIndex++;
        results[idx] = await processSingleFile(
          sourcePath: limited[idx],
          outputDirPath: photoDir.path,
        );
      }
    }

    final workerCount = min(maxConcurrentWorkers, limited.length);
    await Future.wait(List.generate(workerCount, (_) => worker()));
    return results.whereType<ProcessedPhotoResult>().toList();
  }

  Future<ProcessedPhotoResult> processSingleFile({
    required String sourcePath,
    String? outputDirPath,
  }) async {
    final dirPath = outputDirPath ?? (await resolvePhotoDirectory()).path;
    final uploadId = _generateUploadId();

    return Isolate.run(
      () => _processInIsolate(
        sourcePath: sourcePath,
        outputDirPath: dirPath,
        uploadId: uploadId,
      ),
    );
  }

  static String _generateUploadId() {
    final rng = Random.secure();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static Future<ProcessedPhotoResult> _processInIsolate({
    required String sourcePath,
    required String outputDirPath,
    required String uploadId,
  }) async {
    final sourceFile = File(sourcePath);
    final rawBytes = await sourceFile.readAsBytes();

    // 1. Read EXIF date & GPS IFD 0x8825
    DateTime takenAt = (await sourceFile.lastModified()).toUtc();
    String takenAtSource = 'file_mtime';
    double? lat;
    double? lng;

    try {
      final tags = await readExifFromBytes(rawBytes);
      final dtOriginal = tags['EXIF DateTimeOriginal']?.printable ??
          tags['Image DateTime']?.printable;
      final parsedExifDate = _parseExifDateTime(dtOriginal);
      if (parsedExifDate != null) {
        takenAt = parsedExifDate.toUtc();
        takenAtSource = 'exif';
      }
      final gps = _extractGps(tags);
      lat = gps.$1;
      lng = gps.$2;
    } catch (_) {
      // Fallback gracefully when EXIF is absent or malformed
    }

    // 2. Decode, apply EXIF orientation, resize to 2560px full + 480px thumb
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw FormatException('Unsupported image file: $sourcePath');
    }
    final oriented = img.bakeOrientation(decoded);

    final fullImage = _resizeMaxEdge(oriented, maxFullEdge);
    final thumbImage = _resizeMaxEdge(oriented, maxThumbEdge);

    // Encode high-efficiency JPEG (pure Dart cross-platform fallback)
    final fullBytes = img.encodeJpg(fullImage, quality: 82);
    final thumbBytes = img.encodeJpg(thumbImage, quality: 78);

    final fullKey = '${uploadId}_full.jpg';
    final thumbKey = '${uploadId}_thumb.jpg';

    await File(p.join(outputDirPath, fullKey)).writeAsBytes(fullBytes);
    await File(p.join(outputDirPath, thumbKey)).writeAsBytes(thumbBytes);

    return ProcessedPhotoResult(
      uploadId: uploadId,
      takenAt: takenAt,
      takenAtSource: takenAtSource,
      width: fullImage.width,
      height: fullImage.height,
      bytes: fullBytes.length,
      thumbBytes: thumbBytes.length,
      contentType: 'image/jpeg',
      fullKey: fullKey,
      thumbKey: thumbKey,
      exifLat: lat,
      exifLng: lng,
    );
  }

  static img.Image _resizeMaxEdge(img.Image source, int maxEdge) {
    final longest = max(source.width, source.height);
    if (longest <= maxEdge) return source;
    if (source.width >= source.height) {
      return img.copyResize(source, width: maxEdge);
    }
    return img.copyResize(source, height: maxEdge);
  }

  static DateTime? _parseExifDateTime(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    // EXIF format: "YYYY:MM:DD HH:MM:SS"
    final match = RegExp(
      r'^(\d{4}):(\d{2}):(\d{2})\s+(\d{2}):(\d{2}):(\d{2})',
    ).firstMatch(raw.trim());
    if (match == null) return null;
    return DateTime(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
      int.parse(match.group(4)!),
      int.parse(match.group(5)!),
      int.parse(match.group(6)!),
    );
  }

  static (double?, double?) _extractGps(Map<String, IfdTag> tags) {
    final latTag = tags['GPS GPSLatitude'];
    final latRef = tags['GPS GPSLatitudeRef']?.printable.trim().toUpperCase();
    final lngTag = tags['GPS GPSLongitude'];
    final lngRef = tags['GPS GPSLongitudeRef']?.printable.trim().toUpperCase();
    if (latTag == null || lngTag == null) return (null, null);

    double? dmsToDecimal(IfdTag tag, String? ref) {
      final values = tag.values.toList();
      if (values.length < 3) return null;
      double ratioToDouble(dynamic v) {
        if (v is Ratio) {
          return v.denominator == 0 ? 0 : v.numerator / v.denominator;
        }
        return double.tryParse(v.toString()) ?? 0;
      }

      final deg = ratioToDouble(values[0]);
      final min = ratioToDouble(values[1]);
      final sec = ratioToDouble(values[2]);
      var dec = deg + (min / 60.0) + (sec / 3600.0);
      if (ref == 'S' || ref == 'W') dec = -dec;
      return dec;
    }

    final lat = dmsToDecimal(latTag, latRef);
    final lng = dmsToDecimal(lngTag, lngRef);
    if (lat == null || lng == null) return (null, null);
    return (lat, lng);
  }
}
