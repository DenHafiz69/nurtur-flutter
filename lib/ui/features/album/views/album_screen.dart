import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/period_repository.dart';
import '../../../../domain/models/album_photo.dart';
import '../../../../domain/models/tracking_events.dart';
import '../../../../domain/utils/tracking_formatters.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../../app_state/app_view_model.dart';
import '../view_models/album_view_model.dart';
import '../widgets/album_calendar_dialog.dart';
import '../widgets/photo_details_sheet.dart';
import 'photo_viewer_screen.dart';

class AlbumScreen extends StatefulWidget {
  const AlbumScreen({
    required this.appViewModel,
    required this.albumViewModel,
    super.key,
  });

  final AppViewModel appViewModel;
  final AlbumViewModel albumViewModel;

  @override
  State<AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends State<AlbumScreen> {
  final _picker = ImagePicker();
  String? _highlightedDayKey;

  Future<void> _importPhotos({required bool fromCamera}) async {
    final paths = <String>[];
    if (fromCamera) {
      final shot = await _picker.pickImage(source: ImageSource.camera);
      if (shot != null) paths.add(shot.path);
    } else {
      final picked = await _picker.pickMultiImage(limit: 60);
      paths.addAll(picked.map((x) => x.path));
    }
    if (paths.isEmpty || !mounted) return;

    final processed = await widget.albumViewModel.preprocessPaths(paths);
    if (processed.isEmpty || !mounted) return;

    final singleExifLoc = processed.length == 1 &&
            processed.first.exifLat != null &&
            processed.first.exifLng != null
        ? '${processed.first.exifLat!.toStringAsFixed(5)}, ${processed.first.exifLng!.toStringAsFixed(5)}'
        : '';

    final draft = await showPhotoDetailsSheet(
      context: context,
      title: processed.length == 1
          ? 'Add photo details'
          : 'Details for ${processed.length} photos',
      presetHashtags: widget.albumViewModel.hashtags,
      initialLocation: singleExifLoc,
    );
    if (draft == null || !mounted) return;

    try {
      await widget.albumViewModel.saveProcessedBatch(
        items: processed,
        caption: draft.caption,
        rawHashtags: draft.rawHashtags,
        rawLocation: draft.rawLocation,
        // Respect clearing EXIF GPS on single photo; fall back per photo on batch
        useExifIfBlank: processed.length > 1,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            processed.length == 1
                ? 'Photo saved locally'
                : '${processed.length} photos saved locally',
          ),
        ),
      );
    } on TrackingValidationException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: Listenable.merge([widget.appViewModel, widget.albumViewModel]),
      builder: (context, _) {
        final photos = widget.albumViewModel.photos;
        final filter = widget.albumViewModel.filter;
        final hashtags = widget.albumViewModel.hashtags;

        // Group photos by local YYYY-MM-DD day key
        final grouped = <String, List<AlbumPhoto>>{};
        final dayCovers = <String, AlbumPhoto>{};
        for (final photo in photos) {
          final local = photo.takenAt.toLocal();
          final dayKey = PeriodRepository.formatYmd(local);
          grouped.putIfAbsent(dayKey, () => []).add(photo);
          dayCovers.putIfAbsent(dayKey, () => photo);
        }

        final visibleEntries = _highlightedDayKey != null &&
                grouped.containsKey(_highlightedDayKey)
            ? [MapEntry(_highlightedDayKey!, grouped[_highlightedDayKey!]!)]
            : grouped.entries.toList();

        return SafeArea(
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 16, 10),
                    child: Row(
                      children: [
                        Text('Album', style: textTheme.headlineMedium),
                        const Spacer(),
                        IconButton(
                          key: const Key('album_calendar_button'),
                          tooltip: 'Calendar jump',
                          onPressed: () async {
                            final chosen = await showAlbumCalendarDialog(
                              context: context,
                              dayCoverPhotos: dayCovers,
                              fileResolver: widget.albumViewModel.fileForKey,
                            );
                            if (chosen != null) {
                              setState(() => _highlightedDayKey = chosen);
                            }
                          },
                          icon: const Icon(Icons.calendar_month_rounded),
                        ),
                      ],
                    ),
                  ),
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    if (_highlightedDayKey != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: InputChip(
                          label: Text(_highlightedDayKey!),
                          onDeleted: () =>
                              setState(() => _highlightedDayKey = null),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('All'),
                        selected: filter == const AlbumFilter.all(),
                        selectedColor: colors.peach,
                        onSelected: (_) => widget.albumViewModel
                            .setFilter(const AlbumFilter.all()),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('Favorites'),
                        selected: filter == const AlbumFilter.favorites(),
                        selectedColor: colors.butter,
                        onSelected: (_) => widget.albumViewModel
                            .setFilter(const AlbumFilter.favorites()),
                      ),
                    ),
                    for (final tag in hashtags)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(tag),
                          selected: filter == AlbumFilter.hashtag(tag),
                          selectedColor: colors.peach,
                          onSelected: (_) => widget.albumViewModel
                              .setFilter(AlbumFilter.hashtag(tag)),
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.albumViewModel.isBusy)
                const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Expanded(
                child: visibleEntries.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Your private on-device baby album is empty.',
                                textAlign: TextAlign.center,
                                style: textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: () =>
                                    _importPhotos(fromCamera: false),
                                icon: const Icon(
                                  Icons.add_photo_alternate_rounded,
                                ),
                                label: const Text('Add photos'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 148),
                        children: [
                          for (final entry in visibleEntries) ...[
                            Padding(
                              padding: const EdgeInsets.only(
                                top: 10,
                                bottom: 8,
                              ),
                              child: Text(
                                TrackingFormatters.formatLocalDayHeading(
                                  entry.value.first.takenAt,
                                ),
                                style: textTheme.titleMedium,
                              ),
                            ),
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                              ),
                              itemCount: entry.value.length,
                              itemBuilder: (context, idx) {
                                final photo = entry.value[idx];
                                final globalIdx = photos.indexOf(photo);
                                final file = widget.albumViewModel
                                    .fileForKey(photo.thumbKey);
                                final tags = photo.hashtags;
                                final tagLabel = tags.isEmpty
                                    ? ''
                                    : (tags.length == 1
                                        ? tags.first
                                        : '${tags.first} +${tags.length - 1}');

                                return InkWell(
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => PhotoViewerScreen(
                                          initialIndex:
                                              globalIdx < 0 ? 0 : globalIdx,
                                          albumViewModel:
                                              widget.albumViewModel,
                                          appViewModel: widget.appViewModel,
                                        ),
                                      ),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(14),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(14),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        if (file != null && file.existsSync())
                                          Image.file(file, fit: BoxFit.cover)
                                        else
                                          Container(
                                            color: colors.surfaceSoft,
                                            child: Icon(
                                              Icons.photo_rounded,
                                              color: colors.inkSoft,
                                            ),
                                          ),
                                        if (photo.favorite)
                                          const Positioned(
                                            top: 6,
                                            right: 6,
                                            child: Icon(
                                              Icons.star_rounded,
                                              color: Color(0xFFFFC98F),
                                              size: 18,
                                            ),
                                          ),
                                        Positioned(
                                          left: 6,
                                          right: 6,
                                          bottom: 6,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: Colors.black
                                                  .withValues(alpha: 0.52),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              tagLabel.isNotEmpty
                                                  ? tagLabel
                                                  : TrackingFormatters
                                                      .formatClockTime(
                                                      photo.takenAt,
                                                    ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
              ),
            ],
          ),
              Positioned(
                right: 16,
                bottom: 16,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FloatingActionButton(
                      key: const Key('album_camera_fab'),
                      heroTag: 'album_camera_fab',
                      onPressed: widget.albumViewModel.isBusy
                          ? null
                          : () => _importPhotos(fromCamera: true),
                      tooltip: 'Take photo',
                      backgroundColor: colors.coral,
                      foregroundColor: colors.onCoral,
                      elevation: 3,
                      shape: const CircleBorder(),
                      child: const Icon(Icons.photo_camera_rounded, size: 26),
                    ),
                    const SizedBox(height: 12),
                    FloatingActionButton(
                      key: const Key('album_gallery_fab'),
                      heroTag: 'album_gallery_fab',
                      onPressed: widget.albumViewModel.isBusy
                          ? null
                          : () => _importPhotos(fromCamera: false),
                      tooltip: 'Pick photos',
                      backgroundColor: colors.coral,
                      foregroundColor: colors.onCoral,
                      elevation: 3,
                      shape: const CircleBorder(),
                      child: const Icon(
                        Icons.add_photo_alternate_rounded,
                        size: 26,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
