import 'package:flutter/foundation.dart';

@immutable
class ParsedLocation {
  const ParsedLocation({
    required this.name,
    this.lat,
    this.lng,
  });

  final String name;
  final double? lat;
  final double? lng;

  bool get hasCoordinates => lat != null && lng != null;
  bool get isEmpty => name.isEmpty && !hasCoordinates;

  String get displayLabel {
    if (name.isNotEmpty) return name;
    if (hasCoordinates) {
      return '${lat!.toStringAsFixed(5)}, ${lng!.toStringAsFixed(5)}';
    }
    return '';
  }

  Uri? get mapsUri {
    if (hasCoordinates) {
      return Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${lat!.toStringAsFixed(6)},${lng!.toStringAsFixed(6)}',
      );
    }
    if (name.isNotEmpty) {
      return Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(name)}',
      );
    }
    return null;
  }
}

@immutable
class AlbumPhoto {
  const AlbumPhoto({
    required this.id,
    required this.uploadId,
    required this.takenAt,
    required this.takenAtSource,
    required this.caption,
    required this.favorite,
    required this.tag,
    required this.locationName,
    required this.width,
    required this.height,
    required this.bytes,
    required this.thumbBytes,
    required this.contentType,
    required this.fullKey,
    required this.thumbKey,
    required this.createdAt,
    this.locationLat,
    this.locationLng,
  });

  final int id;
  final String uploadId;
  final DateTime takenAt;
  final String takenAtSource;
  final String caption;
  final bool favorite;
  final String tag; // Space-separated normalized #hashtags
  final String locationName;
  final double? locationLat;
  final double? locationLng;
  final int width;
  final int height;
  final int bytes;
  final int thumbBytes;
  final String contentType;
  final String fullKey;
  final String thumbKey;
  final DateTime createdAt;

  List<String> get hashtags => tag
      .split(' ')
      .map((t) => t.trim())
      .where((t) => t.isNotEmpty)
      .toList();

  ParsedLocation get location => ParsedLocation(
        name: locationName,
        lat: locationLat,
        lng: locationLng,
      );

  AlbumPhoto copyWith({
    DateTime? takenAt,
    String? caption,
    bool? favorite,
    String? tag,
    String? locationName,
    double? locationLat,
    double? locationLng,
    bool clearCoords = false,
  }) {
    return AlbumPhoto(
      id: id,
      uploadId: uploadId,
      takenAt: takenAt ?? this.takenAt,
      takenAtSource: takenAtSource,
      caption: caption ?? this.caption,
      favorite: favorite ?? this.favorite,
      tag: tag ?? this.tag,
      locationName: locationName ?? this.locationName,
      locationLat: clearCoords ? null : (locationLat ?? this.locationLat),
      locationLng: clearCoords ? null : (locationLng ?? this.locationLng),
      width: width,
      height: height,
      bytes: bytes,
      thumbBytes: thumbBytes,
      contentType: contentType,
      fullKey: fullKey,
      thumbKey: thumbKey,
      createdAt: createdAt,
    );
  }
}

@immutable
class ProcessedPhotoResult {
  const ProcessedPhotoResult({
    required this.uploadId,
    required this.takenAt,
    required this.takenAtSource,
    required this.width,
    required this.height,
    required this.bytes,
    required this.thumbBytes,
    required this.contentType,
    required this.fullKey,
    required this.thumbKey,
    this.exifLat,
    this.exifLng,
  });

  final String uploadId;
  final DateTime takenAt;
  final String takenAtSource;
  final int width;
  final int height;
  final int bytes;
  final int thumbBytes;
  final String contentType;
  final String fullKey;
  final String thumbKey;
  final double? exifLat;
  final double? exifLng;
}

enum AlbumFilterKind { all, favorites, hashtag }

@immutable
class AlbumFilter {
  const AlbumFilter.all()
      : kind = AlbumFilterKind.all,
        hashtag = null;

  const AlbumFilter.favorites()
      : kind = AlbumFilterKind.favorites,
        hashtag = null;

  const AlbumFilter.hashtag(String tag)
      : kind = AlbumFilterKind.hashtag,
        hashtag = tag;

  final AlbumFilterKind kind;
  final String? hashtag;

  @override
  bool operator ==(Object other) =>
      other is AlbumFilter && other.kind == kind && other.hashtag == hashtag;

  @override
  int get hashCode => Object.hash(kind, hashtag);
}
