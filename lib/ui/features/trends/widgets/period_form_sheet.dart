import 'package:material_ui/material_ui.dart';

import '../../../../data/repositories/period_repository.dart';
import '../../../../domain/models/tracking_events.dart';
import '../../../../domain/models/trends_models.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../view_models/trends_view_model.dart';

Future<void> showPeriodFormSheet({
  required BuildContext context,
  required TrendsViewModel viewModel,
  PeriodRecord? editing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => PeriodFormSheet(viewModel: viewModel, editing: editing),
  );
}

class PeriodFormSheet extends StatefulWidget {
  const PeriodFormSheet({
    required this.viewModel,
    this.editing,
    super.key,
  });

  final TrendsViewModel viewModel;
  final PeriodRecord? editing;

  @override
  State<PeriodFormSheet> createState() => _PeriodFormSheetState();
}

class _PeriodFormSheetState extends State<PeriodFormSheet> {
  late DateTime _startDate;
  DateTime? _endDate;
  final _notesController = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final edit = widget.editing;
    if (edit != null) {
      _startDate = PeriodRepository.parseYmd(edit.startDate) ?? today;
      _endDate = edit.endDate.isNotEmpty
          ? PeriodRepository.parseYmd(edit.endDate)
          : null;
      _notesController.text = edit.notes;
    } else {
      _startDate = today.subtract(const Duration(days: 4));
      _endDate = today;
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isEnd}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = isEnd ? (_endDate ?? today) : _startDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(today.year - 5),
      lastDate: today,
    );
    if (picked == null) return;
    setState(() {
      if (isEnd) {
        _endDate = picked;
      } else {
        _startDate = picked;
      }
      _error = null;
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.viewModel.saveManualOrEditPeriod(
        id: widget.editing?.id,
        startDate: PeriodRepository.formatYmd(_startDate),
        endDate: _endDate != null ? PeriodRepository.formatYmd(_endDate!) : '',
        notes: _notesController.text,
      );
      if (mounted) Navigator.of(context).pop();
    } on TrackingValidationException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final edit = widget.editing;
    if (edit == null) return;
    final navigator = Navigator.of(context);
    final hostContext = navigator.context;
    await widget.viewModel.softDeletePeriod(edit.id);
    navigator.pop();
    if (hostContext.mounted) {
      ScaffoldMessenger.of(hostContext)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 8),
            content: const Text('Period deleted'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () => widget.viewModel.restorePeriod(edit.id),
            ),
          ),
        );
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
              Text(
                widget.editing == null ? 'Log past period' : 'Edit period',
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Start date'),
                trailing: TextButton(
                  onPressed: () => _pickDate(isEnd: false),
                  child: Text(PeriodRepository.formatYmd(_startDate)),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('End date'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton(
                      onPressed: () => _pickDate(isEnd: true),
                      child: Text(
                        _endDate != null
                            ? PeriodRepository.formatYmd(_endDate!)
                            : 'Ongoing',
                      ),
                    ),
                    if (_endDate != null)
                      IconButton(
                        tooltip: 'Mark ongoing',
                        onPressed: () => setState(() => _endDate = null),
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _notesController,
                maxLength: 500,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  counterText: '',
                ),
              ),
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
                  if (widget.editing != null) ...[
                    TextButton(
                      onPressed: _saving ? null : _delete,
                      style: TextButton.styleFrom(
                        foregroundColor: colors.danger,
                      ),
                      child: const Text('Delete'),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _saving ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _saving ? null : _save,
                      child: Text(_saving ? 'Saving...' : 'Save'),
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
