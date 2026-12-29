import 'package:material_ui/material_ui.dart';

import '../app_strings.dart';
import '../salutation_helper.dart';

/// Input field for the letter salutation with auto-generation from the client name.
class SalutationField extends StatefulWidget {
  const SalutationField({
    super.key,
    required this.nameController,
    required this.salutationController,
    this.language = AppLanguage.de,
    this.uiLanguage,
    this.useOutlineBorder = true,
  });

  final TextEditingController nameController;
  final TextEditingController salutationController;
  final AppLanguage language;
  final AppLanguage? uiLanguage;
  final bool useOutlineBorder;

  @override
  State<SalutationField> createState() => _SalutationFieldState();
}

class _SalutationFieldState extends State<SalutationField> {
  late SalutationPreset _preset;
  bool _updatingProgrammatically = false;

  @override
  void initState() {
    super.initState();
    _preset = SalutationHelper.detectPreset(widget.salutationController.text);
    widget.nameController.addListener(_onNameChanged);
    widget.salutationController.addListener(_onExternalSalutationChanged);
  }

  @override
  void didUpdateWidget(covariant SalutationField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.language != widget.language &&
        _preset != SalutationPreset.custom) {
      _applyAutoSalutation();
    }
  }

  @override
  void dispose() {
    widget.nameController.removeListener(_onNameChanged);
    widget.salutationController.removeListener(_onExternalSalutationChanged);
    super.dispose();
  }

  void _onNameChanged() {
    if (_preset == SalutationPreset.custom ||
        _preset == SalutationPreset.neutral) {
      return;
    }
    _applyAutoSalutation();
  }

  void _onExternalSalutationChanged() {
    if (_updatingProgrammatically) return;
    final detected =
        SalutationHelper.detectPreset(widget.salutationController.text);
    if (detected != _preset && mounted) {
      setState(() => _preset = detected);
    }
  }

  void _applyAutoSalutation() {
    final generated = SalutationHelper.buildAutomaticSalutation(
      preset: _preset,
      clientName: widget.nameController.text,
      language: widget.language,
    );
    _updatingProgrammatically = true;
    widget.salutationController.text = generated;
    _updatingProgrammatically = false;
  }

  void _selectPreset(SalutationPreset preset) {
    setState(() => _preset = preset);
    if (preset != SalutationPreset.custom) {
      _applyAutoSalutation();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings(widget.uiLanguage ?? widget.language);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          s.salutationTitle,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final preset in SalutationPreset.values)
              ChoiceChip(
                label: Text(preset.displayLabel(widget.language)),
                selected: _preset == preset,
                onSelected: (_) => _selectPreset(preset),
              ),
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: widget.salutationController,
          onChanged: (_) {
            if (_preset != SalutationPreset.custom) {
              setState(() => _preset = SalutationPreset.custom);
            }
          },
          decoration: InputDecoration(
            labelText: s.salutationField,
            hintText: s.salutationHint,
            border: widget.useOutlineBorder ? const OutlineInputBorder() : null,
          ),
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? s.salutationRequired : null,
        ),
      ],
    );
  }
}
