import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/baby_profile.dart';
import '../../../core/theme/nurtur_colors.dart';
import '../../../core/widgets/dot_pattern_background.dart';
import '../../../core/widgets/mascot_avatar.dart';
import '../../app_state/app_view_model.dart';

/// Mandatory one-time local-first Baby Profile setup (`/welcome`).
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({required this.appViewModel, super.key});

  final AppViewModel appViewModel;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();

  DateTime? _birthDate;
  BabyGender _gender = BabyGender.girl;
  MascotKind _mascot = MascotKind.pip;
  String? _birthDateError;
  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final earliest = DateTime(today.year - 5, today.month, today.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _birthDate ?? today,
      firstDate: earliest,
      lastDate: today,
    );
    if (picked != null) {
      setState(() {
        _birthDate = picked;
        _birthDateError = null;
      });
    }
  }

  String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<void> _submit() async {
    final validForm = _formKey.currentState?.validate() ?? false;
    if (_birthDate == null) {
      setState(() => _birthDateError = 'Please select your baby\'s birth date.');
      return;
    }
    if (!validForm) return;

    setState(() => _isSaving = true);
    try {
      await widget.appViewModel.completeOnboarding(
        BabyProfile(
          name: _nameController.text.trim(),
          birthDate: _formatDate(_birthDate!),
          gender: _gender,
          mascot: _mascot,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: DotPatternBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: MascotAvatar(
                          mascot: _mascot,
                          size: 92,
                          borderRadius: 28,
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Welcome to Nurtur',
                        textAlign: TextAlign.center,
                        style: textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Everything stays local on your phone in SQLite. No account required.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 28),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text('Baby name', style: textTheme.bodySmall),
                              const SizedBox(height: 8),
                              TextFormField(
                                key: const Key('onboarding_name_field'),
                                controller: _nameController,
                                maxLength: 40,
                                textCapitalization: TextCapitalization.words,
                                decoration: const InputDecoration(
                                  hintText: 'e.g. Milo',
                                  counterText: '',
                                ),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Please enter your baby\'s name.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 18),
                              Text('Birth date', style: textTheme.bodySmall),
                              const SizedBox(height: 8),
                              InkWell(
                                key: const Key('onboarding_birth_date_button'),
                                onTap: _pickBirthDate,
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: colors.surfaceSoft,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: _birthDateError != null
                                          ? colors.danger
                                          : colors.line,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _birthDate == null
                                              ? 'Select birth date'
                                              : _formatDate(_birthDate!),
                                          style: textTheme.bodyLarge?.copyWith(
                                            color: _birthDate == null
                                                ? colors.inkSoft
                                                : colors.ink,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.calendar_today_rounded,
                                        size: 18,
                                        color: colors.inkSoft,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (_birthDateError != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  _birthDateError!,
                                  style: textTheme.bodySmall
                                      ?.copyWith(color: colors.danger),
                                ),
                              ],
                              const SizedBox(height: 18),
                              Text(
                                'Gender (for WHO growth curves)',
                                style: textTheme.bodySmall,
                              ),
                              const SizedBox(height: 8),
                              SegmentedButton<BabyGender>(
                                segments: const [
                                  ButtonSegment(
                                    value: BabyGender.girl,
                                    label: Text('Girl'),
                                  ),
                                  ButtonSegment(
                                    value: BabyGender.boy,
                                    label: Text('Boy'),
                                  ),
                                ],
                                selected: {_gender},
                                onSelectionChanged: (selection) {
                                  setState(() => _gender = selection.first);
                                },
                              ),
                              const SizedBox(height: 18),
                              Text(
                                'Choose companion',
                                style: textTheme.bodySmall,
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  for (final kind in MascotKind.values) ...[
                                    Expanded(
                                      child: _MascotChoiceCard(
                                        mascot: kind,
                                        selected: _mascot == kind,
                                        onTap: () =>
                                            setState(() => _mascot = kind),
                                      ),
                                    ),
                                    if (kind == MascotKind.pip)
                                      const SizedBox(width: 12),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      FilledButton(
                        key: const Key('onboarding_submit_button'),
                        onPressed: _isSaving ? null : _submit,
                        child: Text(_isSaving ? 'Saving...' : 'Start tracking'),
                      ),
                      const SizedBox(height: 10),
                      TextButton(
                        key: const Key('onboarding_demo_button'),
                        onPressed: _isSaving
                            ? null
                            : widget.appViewModel.startDemoMode,
                        child: Text(
                          'Explore Demo Mode',
                          style: TextStyle(
                            color: colors.inkSoftStrong,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MascotChoiceCard extends StatelessWidget {
  const _MascotChoiceCard({
    required this.mascot,
    required this.selected,
    required this.onTap,
  });

  final MascotKind mascot;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.nurturColors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? colors.peach : colors.surfaceSoft,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? colors.coral : colors.line,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: [
            MascotAvatar(mascot: mascot, size: 54, borderRadius: 16),
            const SizedBox(height: 8),
            Text(
              mascot.label,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }
}
