import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/nurtur_colors.dart';
import '../view_models/sync_view_model.dart';

Future<void> showBackupSyncSheet({
  required BuildContext context,
  required SyncViewModel syncViewModel,
  VoidCallback? onRestored,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _BackupSyncSheet(
      syncViewModel: syncViewModel,
      onRestored: onRestored,
    ),
  );
}

class _BackupSyncSheet extends StatefulWidget {
  const _BackupSyncSheet({
    required this.syncViewModel,
    this.onRestored,
  });

  final SyncViewModel syncViewModel;
  final VoidCallback? onRestored;

  @override
  State<_BackupSyncSheet> createState() => _BackupSyncSheetState();
}

class _BackupSyncSheetState extends State<_BackupSyncSheet> {
  late final TextEditingController _serverController;
  late final TextEditingController _pairingController;

  @override
  void initState() {
    super.initState();
    final cfg = widget.syncViewModel.config;
    _serverController = TextEditingController(text: cfg.serverUrl);
    _pairingController = TextEditingController(text: cfg.pairingCode);
  }

  @override
  void dispose() {
    _serverController.dispose();
    _pairingController.dispose();
    super.dispose();
  }

  Future<void> _saveEndpointSettings() async {
    await widget.syncViewModel.updateConfig(
      serverUrl: _serverController.text.trim(),
      pairingCode: _pairingController.text.trim(),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Backup & sync settings saved.')),
    );
  }

  Future<void> _createAndShareBackup() async {
    final file = await widget.syncViewModel.createLocalBackup();
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'Nurtur SQLite Backup',
      ),
    );
  }

  Future<void> _promptRestoreJson() async {
    final jsonText = await showDialog<String>(
      context: context,
      builder: (_) => const _RestoreJsonDialog(),
    );
    if (jsonText == null || jsonText.trim().isEmpty || !mounted) return;

    try {
      final restored = await widget.syncViewModel.restoreFromJson(jsonText);
      widget.onRestored?.call();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Restored $restored records from backup.')),
      );
    } on FormatException catch (e) {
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
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return ListenableBuilder(
      listenable: widget.syncViewModel,
      builder: (context, _) {
        final cfg = widget.syncViewModel.config;
        return Container(
          decoration: BoxDecoration(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(top: BorderSide(color: colors.line)),
          ),
          padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + bottomInset),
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
                  Text('Backup & Partner Sync', style: textTheme.titleLarge),
                  const SizedBox(height: 6),
                  Text(
                    'Strictly opt-in. Nurtur makes zero network requests while both options stay off.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Cloud Backup'),
                    subtitle: const Text(
                      'Back up SQLite snapshot to your own storage or server',
                    ),
                    value: cfg.backupEnabled,
                    onChanged: (v) =>
                        widget.syncViewModel.updateConfig(backupEnabled: v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('True-Time Partner View'),
                    subtitle: Text(
                      'Live household sync · ${widget.syncViewModel.pendingOutboxCount} pending',
                    ),
                    value: cfg.partnerSyncEnabled,
                    onChanged: (v) => widget.syncViewModel
                        .updateConfig(partnerSyncEnabled: v),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _serverController,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Self-hosted sync / backup URL (optional)',
                      hintText: 'https://nurtur.example.com',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _pairingController,
                          decoration: const InputDecoration(
                            labelText: 'Household pairing code',
                            hintText: 'NURTUR-XXXX-XXXX',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        onPressed: () async {
                          final code =
                              await widget.syncViewModel.generateNewPairingCode();
                          _pairingController.text = code;
                        },
                        child: const Text('Generate'),
                      ),
                    ],
                  ),
                  if (widget.syncViewModel.statusMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      widget.syncViewModel.statusMessage!,
                      style: textTheme.bodySmall?.copyWith(color: colors.coral),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton(
                        onPressed: widget.syncViewModel.isBusy
                            ? null
                            : _saveEndpointSettings,
                        child: const Text('Save config'),
                      ),
                      OutlinedButton(
                        onPressed: widget.syncViewModel.isBusy
                            ? null
                            : _createAndShareBackup,
                        child: const Text('Backup now'),
                      ),
                      OutlinedButton(
                        onPressed: widget.syncViewModel.isBusy
                            ? null
                            : _promptRestoreJson,
                        child: const Text('Restore'),
                      ),
                      OutlinedButton(
                        onPressed: widget.syncViewModel.isBusy
                            ? null
                            : widget.syncViewModel.syncNow,
                        child: const Text('Sync now'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RestoreJsonDialog extends StatefulWidget {
  const _RestoreJsonDialog();

  @override
  State<_RestoreJsonDialog> createState() => _RestoreJsonDialogState();
}

class _RestoreJsonDialogState extends State<_RestoreJsonDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Restore from JSON backup'),
      content: TextField(
        controller: _controller,
        maxLines: 6,
        decoration: const InputDecoration(
          hintText: 'Paste Nurtur JSON backup contents here',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_controller.text),
          child: const Text('Restore'),
        ),
      ],
    );
  }
}
