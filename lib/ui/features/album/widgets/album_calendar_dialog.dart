import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/album_photo.dart';
import '../../../core/theme/nurtur_colors.dart';

/// Telegram-style monthly calendar modal showing a circular photo glimpse on
/// days that have photos. Returns the selected `YYYY-MM-DD` day key.
Future<String?> showAlbumCalendarDialog({
  required BuildContext context,
  required Map<String, AlbumPhoto> dayCoverPhotos,
  required File? Function(String key) fileResolver,
}) {
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AlbumCalendarSheet(
      dayCoverPhotos: dayCoverPhotos,
      fileResolver: fileResolver,
    ),
  );
}

class _AlbumCalendarSheet extends StatefulWidget {
  const _AlbumCalendarSheet({
    required this.dayCoverPhotos,
    required this.fileResolver,
  });

  final Map<String, AlbumPhoto> dayCoverPhotos;
  final File? Function(String key) fileResolver;

  @override
  State<_AlbumCalendarSheet> createState() => _AlbumCalendarSheetState();
}

class _AlbumCalendarSheetState extends State<_AlbumCalendarSheet> {
  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month, 1);
  }

  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  String _ymd(int y, int m, int d) =>
      '${y.toString().padLeft(4, '0')}-${m.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    final first = DateTime(_month.year, _month.month, 1);
    final leading = first.weekday - 1;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final cells = ((leading + daysInMonth + 6) ~/ 7) * 7;

    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: colors.line)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: colors.line,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                IconButton(
                  onPressed: () => setState(
                    () => _month = DateTime(_month.year, _month.month - 1, 1),
                  ),
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    '${_months[_month.month - 1]} ${_month.year}',
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: () => setState(
                    () => _month = DateTime(_month.year, _month.month + 1, 1),
                  ),
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
              ),
              itemCount: cells,
              itemBuilder: (context, idx) {
                final dayNum = idx - leading + 1;
                if (dayNum < 1 || dayNum > daysInMonth) {
                  return const SizedBox.shrink();
                }
                final key = _ymd(_month.year, _month.month, dayNum);
                final cover = widget.dayCoverPhotos[key];
                final file =
                    cover != null ? widget.fileResolver(cover.thumbKey) : null;
                final hasThumb = file != null && file.existsSync();

                return InkWell(
                  onTap: cover != null
                      ? () => Navigator.of(context).pop(key)
                      : null,
                  customBorder: const CircleBorder(),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: cover != null
                          ? Border.all(color: colors.coral, width: 1.5)
                          : null,
                      image: hasThumb
                          ? DecorationImage(
                              image: FileImage(file),
                              fit: BoxFit.cover,
                              colorFilter: ColorFilter.mode(
                                Colors.black.withValues(alpha: 0.35),
                                BlendMode.darken,
                              ),
                            )
                          : null,
                    ),
                    child: Text(
                      '$dayNum',
                      style: textTheme.bodySmall?.copyWith(
                        color: hasThumb ? Colors.white : colors.inkSoft,
                        fontWeight:
                            cover != null ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
