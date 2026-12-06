import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../domain/models/album_photo.dart';
import '../../../../domain/models/tracking_events.dart';
import '../../../../domain/utils/tracking_formatters.dart';
import '../../app_state/app_view_model.dart';
import '../view_models/album_view_model.dart';
import '../widgets/photo_details_sheet.dart';

class PhotoViewerScreen extends StatefulWidget {
  const PhotoViewerScreen({
    required this.initialIndex,
    required this.albumViewModel,
    required this.appViewModel,
    super.key,
  });

  final int initialIndex;
  final AlbumViewModel albumViewModel;
  final AppViewModel appViewModel;

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _openMaps(AlbumPhoto photo) async {
    final uri = photo.location.mapsUri;
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _sharePhoto(AlbumPhoto photo) async {
    final file = widget.albumViewModel.fileForKey(photo.fullKey);
    if (file == null || !file.existsSync()) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        text: photo.caption.isNotEmpty ? photo.caption : null,
      ),
    );
  }

  Future<void> _editPhoto(AlbumPhoto photo) async {
    final draft = await showPhotoDetailsSheet(
      context: context,
      title: 'Edit photo details',
      presetHashtags: widget.albumViewModel.hashtags,
      initialCaption: photo.caption,
      initialHashtags: photo.tag,
      initialLocation: photo.location.displayLabel,
      initialTakenAt: photo.takenAt.toLocal(),
      initialFavorite: photo.favorite,
      showDateTime: true,
    );
    if (draft == null) return;
    try {
      await widget.albumViewModel.updateDetails(
        id: photo.id,
        takenAt: draft.takenAt,
        caption: draft.caption,
        rawHashtags: draft.rawHashtags,
        rawLocation: draft.rawLocation,
        favorite: draft.favorite,
      );
    } on TrackingValidationException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _deletePhoto(AlbumPhoto photo) async {
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await widget.albumViewModel.softDeletePhoto(photo.id);
    navigator.pop();
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 8),
          content: const Text('Photo deleted'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => widget.albumViewModel.restorePhoto(photo.id),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.albumViewModel,
      builder: (context, _) {
        final photos = widget.albumViewModel.photos;
        if (photos.isEmpty) {
          return const Scaffold(
            backgroundColor: Colors.black,
            body: Center(
              child: Text(
                'No photos',
                style: TextStyle(color: Colors.white),
              ),
            ),
          );
        }

        final safeIdx = _currentIndex.clamp(0, photos.length - 1);
        final current = photos[safeIdx];
        final profile = widget.appViewModel.settings.profile;
        final ageAtCapture = profile?.formattedAge(current.takenAt.toLocal()) ?? '';

        return Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${TrackingFormatters.formatLocalDayHeading(current.takenAt)} · ${TrackingFormatters.formatClockTime(current.takenAt)}',
                  style: const TextStyle(fontSize: 15, color: Colors.white),
                ),
                if (ageAtCapture.isNotEmpty)
                  Text(
                    ageAtCapture,
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
              ],
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: photos.length,
                  onPageChanged: (i) => setState(() => _currentIndex = i),
                  itemBuilder: (context, index) {
                    final item = photos[index];
                    final file = widget.albumViewModel.fileForKey(item.fullKey);
                    if (file == null || !file.existsSync()) {
                      return const Center(
                        child: Icon(
                          Icons.broken_image_rounded,
                          color: Colors.white54,
                          size: 48,
                        ),
                      );
                    }
                    return InteractiveViewer(
                      child: Center(
                        child: Image.file(file, fit: BoxFit.contain),
                      ),
                    );
                  },
                ),
              ),
              Container(
                width: double.infinity,
                color: Colors.black87,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: SafeArea(
                  top: false,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (current.caption.isNotEmpty) ...[
                        Text(
                          current.caption,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      if (current.hashtags.isNotEmpty) ...[
                        Text(
                          current.hashtags.join(' '),
                          style: const TextStyle(
                            color: Color(0xFFFF9F87),
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                      if (!current.location.isEmpty) ...[
                        InkWell(
                          onTap: () => _openMaps(current),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.location_on_rounded,
                                color: Color(0xFFFFC98F),
                                size: 16,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  current.location.displayLabel,
                                  style: const TextStyle(
                                    color: Color(0xFFFFC98F),
                                    fontSize: 13,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          IconButton(
                            tooltip: 'Favorite',
                            onPressed: () =>
                                widget.albumViewModel.toggleFavorite(current),
                            icon: Icon(
                              current.favorite
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              color: current.favorite
                                  ? const Color(0xFFFFC98F)
                                  : Colors.white,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Save / Share',
                            onPressed: () => _sharePhoto(current),
                            icon: const Icon(
                              Icons.share_rounded,
                              color: Colors.white,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit details',
                            onPressed: () => _editPhoto(current),
                            icon: const Icon(
                              Icons.edit_rounded,
                              color: Colors.white,
                            ),
                          ),
                          IconButton(
                            tooltip: 'Delete',
                            onPressed: () => _deletePhoto(current),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              color: Color(0xFFFF9D90),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
