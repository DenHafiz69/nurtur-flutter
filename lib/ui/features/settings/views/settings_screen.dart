import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../data/services/export_service.dart';
import '../../../../data/services/platform_bridge_service.dart';
import '../../../../domain/data/app_changelog.dart';
import '../../../../domain/models/baby_profile.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../../../core/widgets/mascot_avatar.dart';
import '../../app_state/app_view_model.dart';
import '../../sync/view_models/sync_view_model.dart';
import '../../sync/views/backup_sync_sheet.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    required this.appViewModel,
    required this.exportService,
    required this.syncViewModel,
    super.key,
  });

  final AppViewModel appViewModel;
  final ExportService exportService;
  final SyncViewModel syncViewModel;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  final _platformBridge = PlatformBridgeService();
  AlertPermissionStatus _alertPermissions = const AlertPermissionStatus();
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshAlertPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAlertPermissions();
    }
  }

  Future<void> _refreshAlertPermissions() async {
    final status = await _platformBridge.getAlertPermissionStatus();
    if (!mounted) return;
    setState(() => _alertPermissions = status);
  }

  Future<void> _requestAlertPermissions() async {
    await _platformBridge.requestAlertPermissions();
    await _refreshAlertPermissions();
  }

  Future<void> _editBabyName(String currentName) async {
    final updated = await showDialog<String>(
      context: context,
      builder: (_) => _EditBabyNameDialog(initialName: currentName),
    );
    if (updated != null && updated.isNotEmpty) {
      await widget.appViewModel.setBabyName(updated);
    }
  }

  Future<void> _pickNightTime({required bool isStart}) async {
    final currentStr = isStart
        ? widget.appViewModel.settings.nightStart
        : widget.appViewModel.settings.nightEnd;
    final parts = currentStr.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.first) ?? (isStart ? 19 : 7),
      minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    final settings = widget.appViewModel.settings;
    await widget.appViewModel.setNightWindow(
      isStart ? formatted : settings.nightStart,
      isStart ? settings.nightEnd : formatted,
    );
  }

  Future<void> _runExport(String format) async {
    setState(() => _isExporting = true);
    try {
      final files = <XFile>[];
      switch (format) {
        case 'JSON':
          files.add(XFile((await widget.exportService.exportJson()).path));
        case 'CSV':
          files.add(XFile((await widget.exportService.exportCsv()).path));
        case 'SQL':
          files.add(XFile((await widget.exportService.exportSql()).path));
        case 'ZIP':
          final zips = await widget.exportService.exportPhotosZip();
          files.addAll(zips.map((f) => XFile(f.path)));
      }
      if (!mounted) return;
      if (files.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No album photos to export yet.')),
        );
        return;
      }
      await SharePlus.instance.share(
        ShareParams(files: files, subject: 'Nurtur $format export'),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _showWhatsNew() async {
    await widget.appViewModel.markChangelogSeen();
    if (!mounted) return;
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(ctx).size.height * 0.78,
        ),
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
              const SizedBox(height: 14),
              Row(
                children: [
                  Text('Changelog', style: textTheme.headlineMedium),
                  const Spacer(),
                  Text(
                    AppChangelog.displayVersion,
                    style: textTheme.bodySmall?.copyWith(color: colors.coral),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final release in AppChangelog.releases) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'v${release.version} · ${release.date}',
                              style: textTheme.titleMedium?.copyWith(
                                color: colors.coral,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(release.title, style: textTheme.bodySmall),
                            const SizedBox(height: 8),
                            for (final item in release.highlights)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('• ', style: textTheme.bodyMedium),
                                    Expanded(
                                      child: Text(
                                        item,
                                        style: textTheme.bodyMedium,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Got it'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = context.nurturColors;

    return ListenableBuilder(
      listenable: widget.appViewModel,
      builder: (context, _) {
        final settings = widget.appViewModel.settings;
        final profile = settings.profile;

        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              Text('Settings', style: textTheme.headlineMedium),
              const SizedBox(height: 16),

              // Baby Profile
              if (profile != null)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        MascotAvatar(
                          mascot: profile.mascot,
                          size: 56,
                          borderRadius: 18,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(profile.name, style: textTheme.titleLarge),
                              const SizedBox(height: 2),
                              Text(
                                '${profile.birthDate} · ${profile.gender.label}',
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit baby name',
                          onPressed: () => _editBabyName(profile.name),
                          icon: const Icon(Icons.edit_rounded),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 14),

              // Appearance & Mascot
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Appearance', style: textTheme.titleMedium),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<AppThemePreference>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: AppThemePreference.system,
                              label: Text(
                                'System',
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                            ButtonSegment(
                              value: AppThemePreference.day,
                              label: Text(
                                'Day',
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                            ButtonSegment(
                              value: AppThemePreference.night,
                              label: Text(
                                'Night',
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                          ],
                          selected: {settings.theme},
                          onSelectionChanged: (s) =>
                              widget.appViewModel.setTheme(s.first),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text('Companion mascot', style: textTheme.titleMedium),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<MascotKind>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: MascotKind.pip,
                              label: Text(
                                'Pip',
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                            ButtonSegment(
                              value: MascotKind.miko,
                              label: Text(
                                'Miko',
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                          ],
                          selected: {profile?.mascot ?? MascotKind.pip},
                          onSelectionChanged: (s) =>
                              widget.appViewModel.setMascot(s.first),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Night Window & Feed Alert
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Night window & alerts', style: textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _pickNightTime(isStart: true),
                              child: Text('Night ${settings.nightStart}'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => _pickNightTime(isStart: false),
                              child: Text('Morning ${settings.nightEnd}'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              settings.feedAlertMinutes == 0
                                  ? 'Feed side alert: Off'
                                  : 'Feed side alert: ${settings.feedAlertMinutes} min',
                              style: textTheme.bodyMedium,
                            ),
                          ),
                          IconButton(
                            onPressed: settings.feedAlertMinutes > 0
                                ? () => widget.appViewModel.setFeedAlertMinutes(
                                      settings.feedAlertMinutes - 5,
                                    )
                                : null,
                            icon: const Icon(Icons.remove_circle_outline_rounded),
                          ),
                          IconButton(
                            onPressed: settings.feedAlertMinutes < 120
                                ? () => widget.appViewModel.setFeedAlertMinutes(
                                      settings.feedAlertMinutes + 5,
                                    )
                                : null,
                            icon: const Icon(Icons.add_circle_outline_rounded),
                          ),
                        ],
                      ),
                      if (settings.feedAlertMinutes > 0 &&
                          !_alertPermissions.allGranted) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceSoft,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: colors.line),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.notifications_active_outlined,
                                size: 20,
                                color: colors.coral,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  !_alertPermissions.notificationsGranted
                                      ? 'Allow notifications so feed alerts ring when the screen is off.'
                                      : 'Allow exact alarms so feed alerts ring on time when the screen is off.',
                                  style: textTheme.bodySmall,
                                ),
                              ),
                              const SizedBox(width: 8),
                              TextButton(
                                onPressed: _requestAlertPermissions,
                                child: const Text('Allow'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Feeding Mode, Units & Trackers
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Feeding & Trackers', style: textTheme.titleMedium),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<FeedingMode>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: FeedingMode.direct,
                              label: Text(
                                'Direct',
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                            ButtonSegment(
                              value: FeedingMode.hybrid,
                              label: Text(
                                'Hybrid',
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                            ButtonSegment(
                              value: FeedingMode.exclusivePump,
                              label: Text(
                                'Pump',
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                          ],
                          selected: {settings.feedingMode},
                          onSelectionChanged: (s) =>
                              widget.appViewModel.setFeedingMode(s.first),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: SegmentedButton<VolumeUnit>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(
                                  value: VolumeUnit.ml,
                                  label: Text('mL'),
                                ),
                                ButtonSegment(
                                  value: VolumeUnit.oz,
                                  label: Text('oz'),
                                ),
                              ],
                              selected: {settings.volumeUnit},
                              onSelectionChanged: (s) =>
                                  widget.appViewModel.setVolumeUnit(s.first),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SegmentedButton<GrowthUnit>(
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(
                                  value: GrowthUnit.metric,
                                  label: Text('kg/cm'),
                                ),
                                ButtonSegment(
                                  value: GrowthUnit.imperial,
                                  label: Text('lb/in'),
                                ),
                              ],
                              selected: {settings.growthUnit},
                              onSelectionChanged: (s) =>
                                  widget.appViewModel.setGrowthUnit(s.first),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Solid foods'),
                        value: settings.trackSolids,
                        onChanged: widget.appViewModel.setTrackSolids,
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Mother\'s period tracking'),
                        value: settings.trackPeriods,
                        onChanged: widget.appViewModel.setTrackPeriods,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Backup & Partner View (Strictly Opt-In)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Backup & Partner View',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Optional cloud backup and true-time partner sync. Zero network calls while disabled.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        key: const Key('settings_backup_sync_button'),
                        onPressed: () => showBackupSyncSheet(
                          context: context,
                          syncViewModel: widget.syncViewModel,
                          onRestored: widget.appViewModel.initialize,
                        ),
                        icon: const Icon(Icons.cloud_sync_rounded),
                        label: const Text('Configure backup & partner sync'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // 100% Offline Exports
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Offline Exports', style: textTheme.titleMedium),
                      const SizedBox(height: 6),
                      Text(
                        'Export all data locally from SQLite with zero internet required.',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final fmt in const ['JSON', 'CSV', 'SQL', 'ZIP'])
                            OutlinedButton(
                              onPressed:
                                  _isExporting ? null : () => _runExport(fmt),
                              child: Text(fmt == 'ZIP' ? 'Photos ZIP' : fmt),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // About & Open Source
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text('Open Source', style: textTheme.titleMedium),
                          const SizedBox(width: 8),
                          Text(
                            AppChangelog.displayVersion,
                            style: textTheme.bodySmall,
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: _showWhatsNew,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (widget.appViewModel.hasUnreadChangelog) ...[
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      color: colors.coral,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                const Text('What\'s New'),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Nurtur is local-first, offline by default, and free open-source software licensed under GNU GPL v3.0.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.inkSoftStrong,
                        ),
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

class _EditBabyNameDialog extends StatefulWidget {
  const _EditBabyNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditBabyNameDialog> createState() => _EditBabyNameDialogState();
}

class _EditBabyNameDialogState extends State<_EditBabyNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Baby name'),
      content: TextField(
        controller: _controller,
        maxLength: 40,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(counterText: ''),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
