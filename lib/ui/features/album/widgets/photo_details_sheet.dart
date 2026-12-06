import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/tracking_events.dart';
import '../../../core/theme/nurtur_colors.dart';

class PhotoDetailsDraft {
  const PhotoDetailsDraft({
    required this.caption,
    required this.rawHashtags,
    required this.rawLocation,
    required this.takenAt,
    required this.favorite,
  });

  final String caption;
  final String rawHashtags;
  final String rawLocation;
  final DateTime takenAt;
  final bool favorite;
}

/// Bottom sheet for setting photo details before import or when editing.
Future<PhotoDetailsDraft?> showPhotoDetailsSheet({
  required BuildContext context,
  required List<String> presetHashtags,
  String title = 'Photo details',
  String initialCaption = '',
  String initialHashtags = '',
  String initialLocation = '',
  DateTime? initialTakenAt,
  bool initialFavorite = false,
  bool showDateTime = false,
}) {
  return showModalBottomSheet<PhotoDetailsDraft>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PhotoDetailsSheet(
      title: title,
      presetHashtags: presetHashtags,
      initialCaption: initialCaption,
      initialHashtags: initialHashtags,
      initialLocation: initialLocation,
      initialTakenAt: initialTakenAt ?? DateTime.now(),
      initialFavorite: initialFavorite,
      showDateTime: showDateTime,
    ),
  );
}

class _PhotoDetailsSheet extends StatefulWidget {
  const _PhotoDetailsSheet({
    required this.title,
    required this.presetHashtags,
    required this.initialCaption,
    required this.initialHashtags,
    required this.initialLocation,
    required this.initialTakenAt,
    required this.initialFavorite,
    required this.showDateTime,
  });

  final String title;
  final List<String> presetHashtags;
  final String initialCaption;
  final String initialHashtags;
  final String initialLocation;
  final DateTime initialTakenAt;
  final bool initialFavorite;
  final bool showDateTime;

  @override
  State<_PhotoDetailsSheet> createState() => _PhotoDetailsSheetState();
}

class _PhotoDetailsSheetState extends State<_PhotoDetailsSheet> {
  late final TextEditingController _captionController;
  late final TextEditingController _hashtagsController;
  late final TextEditingController _locationController;
  late DateTime _takenAt;
  late bool _favorite;
  String? _error;

  @override
  void initState() {
    super.initState();
    _captionController = TextEditingController(text: widget.initialCaption);
    _hashtagsController = TextEditingController(text: widget.initialHashtags);
    _locationController = TextEditingController(text: widget.initialLocation);
    _takenAt = widget.initialTakenAt;
    _favorite = widget.initialFavorite;
  }

  @override
  void dispose() {
    _captionController.dispose();
    _hashtagsController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  void _togglePresetTag(String tag) {
    final current = _hashtagsController.text
        .split(RegExp(r'[\s,]+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (current.contains(tag)) {
      current.remove(tag);
    } else {
      current.add(tag);
    }
    _hashtagsController.text = current.join(' ');
    setState(() {});
  }

  void _submit() {
    try {
      Navigator.of(context).pop(
        PhotoDetailsDraft(
          caption: _captionController.text.trim(),
          rawHashtags: _hashtagsController.text.trim(),
          rawLocation: _locationController.text.trim(),
          takenAt: _takenAt,
          favorite: _favorite,
        ),
      );
    } on TrackingValidationException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: colors.line)),
      ),
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.line,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(widget.title, style: textTheme.titleLarge),
              const SizedBox(height: 14),
              TextField(
                controller: _captionController,
                maxLength: 280,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Caption (optional)',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _hashtagsController,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Hashtags (up to 8)',
                  hintText: '#first-smile #park',
                  counterText: '',
                ),
              ),
              if (widget.presetHashtags.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in widget.presetHashtags.take(10))
                      FilterChip(
                        label: Text(tag),
                        selected: _hashtagsController.text.contains(tag),
                        selectedColor: colors.peach,
                        onSelected: (_) => _togglePresetTag(tag),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _locationController,
                maxLength: 250,
                decoration: const InputDecoration(
                  labelText: 'Location (place, GPS, or Google Maps URL)',
                  counterText: '',
                ),
              ),
              if (widget.showDateTime) ...[
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Favorite'),
                  value: _favorite,
                  onChanged: (v) => setState(() => _favorite = v),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: textTheme.bodySmall?.copyWith(color: colors.danger),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _submit,
                      child: const Text('Save'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
