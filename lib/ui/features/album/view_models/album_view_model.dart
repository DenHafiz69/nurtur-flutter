import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import '../../../../data/repositories/album_repository.dart';
import '../../../../data/services/photo_pipeline_service.dart';
import '../../../../domain/models/album_photo.dart';

class AlbumViewModel extends ChangeNotifier {
  AlbumViewModel({
    required this._albumRepository,
    required this._pipelineService,
  });

  final AlbumRepository _albumRepository;
  final PhotoPipelineService _pipelineService;

  List<AlbumPhoto> _photos = const [];
  List<AlbumPhoto> get photos => _photos;

  List<String> _hashtags = const [];
  List<String> get hashtags => _hashtags;

  AlbumFilter _filter = const AlbumFilter.all();
  AlbumFilter get filter => _filter;

  String? _photoDirPath;
  String? get photoDirPath => _photoDirPath;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  File? fileForKey(String key) {
    final dir = _photoDirPath;
    if (dir == null || key.isEmpty) return null;
    return File(p.join(dir, key));
  }

  Future<void> refresh() async {
    _photoDirPath ??= (await _pipelineService.resolvePhotoDirectory()).path;
    _photos = await _albumRepository.listPhotos(filter: _filter);
    _hashtags = await _albumRepository.listDistinctHashtags();
    notifyListeners();
  }

  Future<void> setFilter(AlbumFilter filter) async {
    if (_filter == filter) return;
    _filter = filter;
    await refresh();
  }

  Future<List<ProcessedPhotoResult>> preprocessPaths(
    List<String> sourcePaths,
  ) async {
    _isBusy = true;
    notifyListeners();
    try {
      return await _pipelineService.processBatch(sourcePaths);
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> saveProcessedBatch({
    required List<ProcessedPhotoResult> items,
    required String caption,
    required String rawHashtags,
    required String rawLocation,
    required bool useExifIfBlank,
  }) async {
    _isBusy = true;
    notifyListeners();
    try {
      for (final item in items) {
        await _albumRepository.insertProcessedPhoto(
          processed: item,
          caption: caption,
          rawHashtags: rawHashtags,
          rawLocation: rawLocation,
          useExifLocationIfBlank: useExifIfBlank,
        );
      }
      await refresh();
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> updateDetails({
    required int id,
    required DateTime takenAt,
    required String caption,
    required String rawHashtags,
    required String rawLocation,
    required bool favorite,
  }) async {
    await _albumRepository.updatePhotoDetails(
      id: id,
      takenAt: takenAt,
      caption: caption,
      rawHashtags: rawHashtags,
      rawLocation: rawLocation,
      favorite: favorite,
    );
    await refresh();
  }

  Future<void> toggleFavorite(AlbumPhoto photo) async {
    await _albumRepository.toggleFavorite(photo.id, !photo.favorite);
    await refresh();
  }

  Future<void> softDeletePhoto(int id) async {
    await _albumRepository.softDeletePhoto(id);
    await refresh();
  }

  Future<void> restorePhoto(int id) async {
    await _albumRepository.restorePhoto(id);
    await refresh();
  }
}
