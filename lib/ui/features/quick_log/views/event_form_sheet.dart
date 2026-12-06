import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/baby_profile.dart';
import '../../../../domain/models/tracking_events.dart';
import '../../../../domain/utils/tracking_formatters.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../../app_state/app_view_model.dart';
import '../../tracking/view_models/tracking_view_model.dart';

/// Opens a draggable create/edit bottom sheet for any baby event kind,
/// with soft-delete + 8-second Undo toast support when editing.
Future<void> showEventFormSheet({
  required BuildContext context,
  required EventKind kind,
  required TrackingViewModel trackingViewModel,
  required AppViewModel appViewModel,
  TimelineEvent? editing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => EventFormSheet(
      kind: kind,
      trackingViewModel: trackingViewModel,
      appViewModel: appViewModel,
      editing: editing,
    ),
  );
}

void showUndoDeleteSnackBar({
  required BuildContext context,
  required TrackingViewModel trackingViewModel,
  required EventKind kind,
  required int id,
  required String label,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.clearSnackBars();
  messenger.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 8),
      content: Text('$label deleted'),
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () {
          trackingViewModel.restoreDeleted(kind, id);
        },
      ),
    ),
  );
}

class EventFormSheet extends StatefulWidget {
  const EventFormSheet({
    required this.kind,
    required this.trackingViewModel,
    required this.appViewModel,
    this.editing,
    super.key,
  });

  final EventKind kind;
  final TrackingViewModel trackingViewModel;
  final AppViewModel appViewModel;
  final TimelineEvent? editing;

  @override
  State<EventFormSheet> createState() => _EventFormSheetState();
}

class _EventFormSheetState extends State<EventFormSheet> {
  late DateTime _primaryTime;
  late DateTime _endTime;
  final _notesController = TextEditingController();

  // Feed fields
  final _leftMinController = TextEditingController();
  final _rightMinController = TextEditingController();
  FeedSide _lastSide = FeedSide.left;

  // Diaper fields
  DiaperKind _diaperKind = DiaperKind.wet;
  StoolColor _stoolColor = StoolColor.none;
  StoolConsistency _stoolConsistency = StoolConsistency.none;

  // Bottle fields
  MilkType _milkType = MilkType.breastMilk;
  final _bottleAmountController = TextEditingController();

  // Pump fields
  PumpSide _pumpSide = PumpSide.both;
  final _pumpAmountController = TextEditingController();
  final _pumpDurationController = TextEditingController();

  // Solids fields
  final _foodController = TextEditingController();
  SolidPortion _solidPortion = SolidPortion.none;
  SolidReaction _solidReaction = SolidReaction.none;

  // Growth fields
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();
  final _headController = TextEditingController();

  String? _errorText;
  bool _isSaving = false;

  VolumeUnit get _volumeUnit => widget.appViewModel.settings.volumeUnit;
  GrowthUnit get _growthUnit => widget.appViewModel.settings.growthUnit;
  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _primaryTime = now;
    _endTime = now;

    final edit = widget.editing;
    if (edit == null) {
      if (widget.kind == EventKind.feed) {
        _primaryTime = now.subtract(const Duration(minutes: 15));
        _leftMinController.text = '10';
        _rightMinController.text = '5';
      } else if (widget.kind == EventKind.sleep) {
        _primaryTime = now.subtract(const Duration(minutes: 45));
      } else if (widget.kind == EventKind.bottle) {
        _bottleAmountController.text =
            _volumeUnit == VolumeUnit.oz ? '3.0' : '90';
      } else if (widget.kind == EventKind.pump) {
        _pumpDurationController.text = '15';
      }
      return;
    }

    switch (widget.kind) {
      case EventKind.feed:
        final f = edit.feed!;
        _primaryTime = f.startedAt.toLocal();
        _endTime = (f.endedAt ?? DateTime.now()).toLocal();
        _leftMinController.text =
            f.durationForSide(FeedSide.left).inMinutes.toString();
        _rightMinController.text =
            f.durationForSide(FeedSide.right).inMinutes.toString();
        _syncFeedEndTimeWithMinutes();
        _lastSide = f.lastSide;
        _notesController.text = f.notes;
      case EventKind.diaper:
        final d = edit.diaper!;
        _primaryTime = d.loggedAt.toLocal();
        _diaperKind = d.kind;
        _stoolColor = d.color;
        _stoolConsistency = d.consistency;
        _notesController.text = d.notes;
      case EventKind.sleep:
        final s = edit.sleep!;
        _primaryTime = s.startedAt.toLocal();
        _endTime = (s.endedAt ?? DateTime.now()).toLocal();
        _notesController.text = s.notes;
      case EventKind.bottle:
        final b = edit.bottle!;
        _primaryTime = b.loggedAt.toLocal();
        _milkType = b.milkType;
        _bottleAmountController.text = _volumeUnit == VolumeUnit.oz
            ? (b.amountMl / TrackingFormatters.mlPerOz).toStringAsFixed(1)
            : b.amountMl.toString();
        _notesController.text = b.notes;
      case EventKind.pump:
        final p = edit.pump!;
        _primaryTime = p.loggedAt.toLocal();
        _pumpSide = p.side;
        if (p.amountMl > 0) {
          _pumpAmountController.text = _volumeUnit == VolumeUnit.oz
              ? (p.amountMl / TrackingFormatters.mlPerOz).toStringAsFixed(1)
              : p.amountMl.toString();
        }
        if (p.durationMinutes > 0) {
          _pumpDurationController.text = p.durationMinutes.toString();
        }
        _notesController.text = p.notes;
      case EventKind.solid:
        final s = edit.solid!;
        _primaryTime = s.loggedAt.toLocal();
        _foodController.text = s.food;
        _solidPortion = s.portion;
        _solidReaction = s.reaction;
        _notesController.text = s.notes;
      case EventKind.growth:
        final g = edit.growth!;
        _primaryTime = g.loggedAt.toLocal();
        if (g.weightG > 0) {
          _weightController.text = _growthUnit == GrowthUnit.imperial
              ? (g.weightG / TrackingFormatters.gramsPerLb).toStringAsFixed(2)
              : (g.weightG / 1000.0).toStringAsFixed(2);
        }
        if (g.heightMm > 0) {
          _heightController.text = _growthUnit == GrowthUnit.imperial
              ? (g.heightMm / TrackingFormatters.mmPerInch).toStringAsFixed(1)
              : (g.heightMm / 10.0).toStringAsFixed(1);
        }
        if (g.headMm > 0) {
          _headController.text = _growthUnit == GrowthUnit.imperial
              ? (g.headMm / TrackingFormatters.mmPerInch).toStringAsFixed(1)
              : (g.headMm / 10.0).toStringAsFixed(1);
        }
        _notesController.text = g.notes;
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    _leftMinController.dispose();
    _rightMinController.dispose();
    _bottleAmountController.dispose();
    _pumpAmountController.dispose();
    _pumpDurationController.dispose();
    _foodController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    _headController.dispose();
    super.dispose();
  }

  void _syncFeedEndTimeWithMinutes() {
    if (widget.kind != EventKind.feed) return;
    final left = int.tryParse(_leftMinController.text.trim()) ?? 0;
    final right = int.tryParse(_rightMinController.text.trim()) ?? 0;
    final totalMinutes = left + right;
    if (left >= 0 && right >= 0 && totalMinutes > 0) {
      _endTime = _primaryTime.add(Duration(minutes: totalMinutes));
    }
  }

  Future<void> _pickDateTime({required bool isEnd}) async {
    final base = isEnd ? _endTime : _primaryTime;
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: now.subtract(const Duration(days: 365 * 5)),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (pickedTime == null || !mounted) return;
    final combined = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      pickedTime.hour,
      pickedTime.minute,
    );
    setState(() {
      if (isEnd) {
        _endTime = combined;
      } else {
        _primaryTime = combined;
        _syncFeedEndTimeWithMinutes();
      }
      _errorText = null;
    });
  }

  int _parseVolumeMl(String raw) {
    final parsed = double.tryParse(raw.trim());
    if (parsed == null) return 0;
    return _volumeUnit == VolumeUnit.oz
        ? TrackingFormatters.ozToMl(parsed)
        : parsed.round();
  }

  Future<void> _save() async {
    setState(() {
      _isSaving = true;
      _errorText = null;
    });
    final vm = widget.trackingViewModel;
    final editId = widget.editing?.id;
    final notes = _notesController.text;

    try {
      switch (widget.kind) {
        case EventKind.feed:
          _syncFeedEndTimeWithMinutes();
          await vm.saveManualOrEditFeed(
            id: editId,
            startedAt: _primaryTime,
            endedAt: _endTime,
            leftMinutes: int.tryParse(_leftMinController.text.trim()) ?? 0,
            rightMinutes: int.tryParse(_rightMinController.text.trim()) ?? 0,
            lastSide: _lastSide,
            notes: notes,
          );
        case EventKind.diaper:
          if (editId == null) {
            await vm.logDiaper(
              kind: _diaperKind,
              loggedAt: _primaryTime,
              color: _stoolColor,
              consistency: _stoolConsistency,
              notes: notes,
            );
          } else {
            await vm.updateDiaper(
              id: editId,
              loggedAt: _primaryTime,
              kind: _diaperKind,
              color: _stoolColor,
              consistency: _stoolConsistency,
              notes: notes,
            );
          }
        case EventKind.sleep:
          await vm.saveManualOrEditSleep(
            id: editId,
            startedAt: _primaryTime,
            endedAt: _endTime,
            notes: notes,
          );
        case EventKind.bottle:
          final ml = _parseVolumeMl(_bottleAmountController.text);
          if (editId == null) {
            await vm.logBottle(
              milkType: _milkType,
              amountMl: ml,
              loggedAt: _primaryTime,
              notes: notes,
            );
          } else {
            await vm.updateBottle(
              id: editId,
              loggedAt: _primaryTime,
              milkType: _milkType,
              amountMl: ml,
              notes: notes,
            );
          }
        case EventKind.pump:
          final ml = _parseVolumeMl(_pumpAmountController.text);
          final mins = int.tryParse(_pumpDurationController.text.trim()) ?? 0;
          if (editId == null) {
            await vm.logPump(
              side: _pumpSide,
              amountMl: ml,
              durationMinutes: mins,
              loggedAt: _primaryTime,
              notes: notes,
            );
          } else {
            await vm.updatePump(
              id: editId,
              loggedAt: _primaryTime,
              side: _pumpSide,
              amountMl: ml,
              durationMinutes: mins,
              notes: notes,
            );
          }
        case EventKind.solid:
          if (editId == null) {
            await vm.logSolid(
              food: _foodController.text,
              portion: _solidPortion,
              reaction: _solidReaction,
              loggedAt: _primaryTime,
              notes: notes,
            );
          } else {
            await vm.updateSolid(
              id: editId,
              loggedAt: _primaryTime,
              food: _foodController.text,
              portion: _solidPortion,
              reaction: _solidReaction,
              notes: notes,
            );
          }
        case EventKind.growth:
          final wRaw = double.tryParse(_weightController.text.trim()) ?? 0;
          final hRaw = double.tryParse(_heightController.text.trim()) ?? 0;
          final headRaw = double.tryParse(_headController.text.trim()) ?? 0;
          final weightG = _growthUnit == GrowthUnit.imperial
              ? (wRaw * TrackingFormatters.gramsPerLb).round()
              : (wRaw * 1000).round();
          final heightMm = _growthUnit == GrowthUnit.imperial
              ? (hRaw * TrackingFormatters.mmPerInch).round()
              : (hRaw * 10).round();
          final headMm = _growthUnit == GrowthUnit.imperial
              ? (headRaw * TrackingFormatters.mmPerInch).round()
              : (headRaw * 10).round();
          if (editId == null) {
            await vm.logGrowth(
              weightG: weightG,
              heightMm: heightMm,
              headMm: headMm,
              loggedAt: _primaryTime,
              notes: notes,
            );
          } else {
            await vm.updateGrowth(
              id: editId,
              loggedAt: _primaryTime,
              weightG: weightG,
              heightMm: heightMm,
              headMm: headMm,
              notes: notes,
            );
          }
      }
      if (mounted) Navigator.of(context).pop();
    } on TrackingValidationException catch (e) {
      setState(() => _errorText = e.message);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _delete() async {
    final edit = widget.editing;
    if (edit == null) return;
    final navigator = Navigator.of(context);
    final hostContext = navigator.context;
    await widget.trackingViewModel.softDelete(edit.kind, edit.id);
    navigator.pop();
    if (hostContext.mounted) {
      showUndoDeleteSnackBar(
        context: hostContext,
        trackingViewModel: widget.trackingViewModel,
        kind: edit.kind,
        id: edit.id,
        label: edit.kind.label,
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
                '${_isEditing ? 'Edit' : 'Log'} ${widget.kind.label}',
                style: textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              _DateTimeRow(
                label: (widget.kind == EventKind.feed ||
                        widget.kind == EventKind.sleep)
                    ? 'Started'
                    : 'Time',
                value: _primaryTime,
                onTap: () => _pickDateTime(isEnd: false),
              ),
              if (widget.kind == EventKind.feed ||
                  widget.kind == EventKind.sleep) ...[
                const SizedBox(height: 10),
                _DateTimeRow(
                  key: const Key('event_form_ended_row'),
                  label: 'Ended',
                  value: _endTime,
                  onTap: () => _pickDateTime(isEnd: true),
                ),
              ],
              const SizedBox(height: 14),
              ..._buildKindFields(textTheme),
              const SizedBox(height: 14),
              TextField(
                controller: _notesController,
                maxLength: 500,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  counterText: '',
                ),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorText!,
                  style: textTheme.bodySmall?.copyWith(color: colors.danger),
                ),
              ],
              const SizedBox(height: 18),
              Row(
                children: [
                  if (_isEditing) ...[
                    TextButton(
                      onPressed: _isSaving ? null : _delete,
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
                          _isSaving ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const Key('event_form_save_button'),
                      onPressed: _isSaving ? null : _save,
                      child: Text(_isSaving ? 'Saving...' : 'Save'),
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

  List<Widget> _buildKindFields(TextTheme textTheme) {
    switch (widget.kind) {
      case EventKind.feed:
        return [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('feed_left_minutes_field'),
                  controller: _leftMinController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Left (min)'),
                  onChanged: (_) => setState(() {
                    _syncFeedEndTimeWithMinutes();
                    _errorText = null;
                  }),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  key: const Key('feed_right_minutes_field'),
                  controller: _rightMinController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Right (min)'),
                  onChanged: (_) => setState(() {
                    _syncFeedEndTimeWithMinutes();
                    _errorText = null;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('Last side', style: textTheme.bodySmall),
          const SizedBox(height: 6),
          SegmentedButton<FeedSide>(
            segments: const [
              ButtonSegment(value: FeedSide.left, label: Text('Left')),
              ButtonSegment(value: FeedSide.right, label: Text('Right')),
            ],
            selected: {_lastSide},
            onSelectionChanged: (s) => setState(() => _lastSide = s.first),
          ),
        ];
      case EventKind.diaper:
        return [
          SegmentedButton<DiaperKind>(
            segments: const [
              ButtonSegment(value: DiaperKind.wet, label: Text('Wet')),
              ButtonSegment(value: DiaperKind.dirty, label: Text('Dirty')),
              ButtonSegment(value: DiaperKind.both, label: Text('Both')),
            ],
            selected: {_diaperKind},
            onSelectionChanged: (s) => setState(() => _diaperKind = s.first),
          ),
          if (_diaperKind.countsAsDirty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<StoolColor>(
              initialValue: _stoolColor,
              decoration: const InputDecoration(labelText: 'Stool color'),
              items: [
                for (final c in StoolColor.values)
                  DropdownMenuItem(value: c, child: Text(c.label)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _stoolColor = v);
              },
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<StoolConsistency>(
              initialValue: _stoolConsistency,
              decoration: const InputDecoration(labelText: 'Consistency'),
              items: [
                for (final c in StoolConsistency.values)
                  DropdownMenuItem(value: c, child: Text(c.label)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _stoolConsistency = v);
              },
            ),
          ],
        ];
      case EventKind.sleep:
        return const [];
      case EventKind.bottle:
        return [
          SegmentedButton<MilkType>(
            segments: const [
              ButtonSegment(
                value: MilkType.breastMilk,
                label: Text('Breast milk'),
              ),
              ButtonSegment(value: MilkType.formula, label: Text('Formula')),
            ],
            selected: {_milkType},
            onSelectionChanged: (s) => setState(() => _milkType = s.first),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _bottleAmountController,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount (${_volumeUnit.label})',
            ),
          ),
        ];
      case EventKind.pump:
        return [
          SegmentedButton<PumpSide>(
            segments: const [
              ButtonSegment(value: PumpSide.left, label: Text('Left')),
              ButtonSegment(value: PumpSide.right, label: Text('Right')),
              ButtonSegment(value: PumpSide.both, label: Text('Both')),
            ],
            selected: {_pumpSide},
            onSelectionChanged: (s) => setState(() => _pumpSide = s.first),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _pumpAmountController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Amount (${_volumeUnit.label})',
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _pumpDurationController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Minutes'),
                ),
              ),
            ],
          ),
        ];
      case EventKind.solid:
        return [
          TextField(
            controller: _foodController,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Food',
              hintText: 'e.g. Mashed avocado',
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<SolidPortion>(
                  initialValue: _solidPortion,
                  decoration: const InputDecoration(labelText: 'Portion'),
                  items: [
                    for (final p in SolidPortion.values)
                      DropdownMenuItem(value: p, child: Text(p.label)),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _solidPortion = v);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<SolidReaction>(
                  initialValue: _solidReaction,
                  decoration: const InputDecoration(labelText: 'Reaction'),
                  items: [
                    for (final r in SolidReaction.values)
                      DropdownMenuItem(value: r, child: Text(r.label)),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _solidReaction = v);
                  },
                ),
              ),
            ],
          ),
        ];
      case EventKind.growth:
        final wUnit = _growthUnit == GrowthUnit.imperial ? 'lb' : 'kg';
        final lUnit = _growthUnit == GrowthUnit.imperial ? 'in' : 'cm';
        return [
          TextField(
            controller: _weightController,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'Weight ($wUnit)'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _heightController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Height ($lUnit)'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _headController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'Head ($lUnit)'),
                ),
              ),
            ],
          ),
        ];
    }
  }
}

class _DateTimeRow extends StatelessWidget {
  const _DateTimeRow({
    required this.label,
    required this.value,
    required this.onTap,
    super.key,
  });

  final String label;
  final DateTime value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;
    final formatted =
        '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')} '
        '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: colors.surfaceSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: colors.line),
        ),
        child: Row(
          children: [
            Text(label, style: textTheme.bodySmall),
            const Spacer(),
            Text(
              formatted,
              style: textTheme.bodyLarge?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.schedule_rounded, size: 18, color: colors.inkSoft),
          ],
        ),
      ),
    );
  }
}
