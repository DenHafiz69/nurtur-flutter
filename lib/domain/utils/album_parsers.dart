import '../models/album_photo.dart';
import '../models/tracking_events.dart';

/// Hashtag normalization and smart Location parsing per SPECS.md Section 4.6.
abstract final class AlbumParsers {
  static const int maxHashtags = 8;
  static const int maxHashtagLength = 32;
  static const int maxHashtagsTotalLength = 200;
  static const int maxCaptionLength = 280;
  static const int maxLocationLength = 250;

  /// Normalizes space- or comma-separated hashtags to `#lowercase-kebab`.
  /// Enforces up to 8 tags, max 32 chars each, max 200 chars total.
  static String normalizeHashtags(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';

    final tokens = trimmed.split(RegExp(r'[\s,]+'));
    final normalized = <String>[];
    for (final token in tokens) {
      if (token.isEmpty) continue;
      final stripped = token.replaceFirst(RegExp(r'^#+'), '').toLowerCase();
      final kebab = stripped
          .replaceAll(RegExp(r'[^a-z0-9_-]+'), '-')
          .replaceAll(RegExp(r'-{2,}'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
      if (kebab.isEmpty) continue;
      final tag = '#$kebab';
      if (tag.length > maxHashtagLength) {
        throw const TrackingValidationException(
          'Each hashtag can be at most 32 characters.',
        );
      }
      if (!normalized.contains(tag)) {
        normalized.add(tag);
      }
      if (normalized.length > maxHashtags) {
        throw const TrackingValidationException(
          'You can add up to 8 hashtags per photo.',
        );
      }
    }

    final joined = normalized.join(' ');
    if (joined.length > maxHashtagsTotalLength) {
      throw const TrackingValidationException(
        'Hashtags cannot exceed 200 characters total.',
      );
    }
    return joined;
  }

  /// Parses Google Maps URLs, raw GPS coordinates (`lat, lng`),
  /// `"Place Name (lat, lng)"`, or plain place names. Rejects non-Google URLs.
  static ParsedLocation parseLocation(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return const ParsedLocation(name: '');
    if (trimmed.length > maxLocationLength) {
      throw const TrackingValidationException(
        'Location cannot exceed 250 characters.',
      );
    }

    // URL check: only Google Maps domains are accepted
    final looksLikeUrl = RegExp(r'^https?://', caseSensitive: false).hasMatch(
      trimmed,
    );
    if (looksLikeUrl) {
      final uri = Uri.tryParse(trimmed);
      if (uri == null || !_isGoogleMapsHost(uri.host)) {
        throw const TrackingValidationException(
          'Only Google Maps URLs, coordinates, or place names are supported.',
        );
      }
      return _parseGoogleMapsUrl(uri, trimmed);
    }

    // "Place Name (lat, lng)"
    final namedCoord = RegExp(
      r'^(.+?)\s*\(\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*\)$',
    ).firstMatch(trimmed);
    if (namedCoord != null) {
      final lat = double.tryParse(namedCoord.group(2)!);
      final lng = double.tryParse(namedCoord.group(3)!);
      if (_validCoords(lat, lng)) {
        return ParsedLocation(
          name: namedCoord.group(1)!.trim(),
          lat: lat,
          lng: lng,
        );
      }
    }

    // Raw "lat, lng"
    final rawCoord = RegExp(
      r'^\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*$',
    ).firstMatch(trimmed);
    if (rawCoord != null) {
      final lat = double.tryParse(rawCoord.group(1)!);
      final lng = double.tryParse(rawCoord.group(2)!);
      if (_validCoords(lat, lng)) {
        return ParsedLocation(name: '', lat: lat, lng: lng);
      }
    }

    // Plain place name
    return ParsedLocation(name: trimmed);
  }

  static bool _isGoogleMapsHost(String host) {
    final h = host.toLowerCase();
    return h == 'maps.app.goo.gl' ||
        h == 'goo.gl' ||
        h == 'maps.google.com' ||
        h == 'google.com' ||
        h == 'www.google.com' ||
        h.endsWith('.google.com') ||
        RegExp(r'^(www\.|maps\.)?google\.[a-z.]+$').hasMatch(h);
  }

  static ParsedLocation _parseGoogleMapsUrl(Uri uri, String raw) {
    String name = '';
    double? lat;
    double? lng;

    // Extract /maps/place/<Name>/
    final placeMatch = RegExp(r'/maps/place/([^/]+)').firstMatch(uri.path);
    if (placeMatch != null) {
      name = Uri.decodeComponent(placeMatch.group(1)!.replaceAll('+', ' '))
          .trim();
    }

    // Priority 1: !3d<lat>!4d<lng>
    final bang = RegExp(r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)')
        .firstMatch(raw);
    if (bang != null) {
      lat = double.tryParse(bang.group(1)!);
      lng = double.tryParse(bang.group(2)!);
    }

    // Priority 2: @<lat>,<lng>
    if (!_validCoords(lat, lng)) {
      final at = RegExp(r'@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)')
          .firstMatch(raw);
      if (at != null) {
        lat = double.tryParse(at.group(1)!);
        lng = double.tryParse(at.group(2)!);
      }
    }

    // Priority 3: ?q=<lat>,<lng> or ?query=<lat>,<lng>
    if (!_validCoords(lat, lng)) {
      final q = uri.queryParameters['q'] ?? uri.queryParameters['query'] ?? '';
      final qCoord = RegExp(
        r'(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)',
      ).firstMatch(q);
      if (qCoord != null) {
        lat = double.tryParse(qCoord.group(1)!);
        lng = double.tryParse(qCoord.group(2)!);
      } else if (q.isNotEmpty && name.isEmpty) {
        name = q;
      }
    }

    if (!_validCoords(lat, lng)) {
      lat = null;
      lng = null;
    }

    return ParsedLocation(
      name: name.isNotEmpty ? name : (lat == null ? raw : ''),
      lat: lat,
      lng: lng,
    );
  }

  static bool _validCoords(double? lat, double? lng) =>
      lat != null &&
      lng != null &&
      lat >= -90 &&
      lat <= 90 &&
      lng >= -180 &&
      lng <= 180;
}
