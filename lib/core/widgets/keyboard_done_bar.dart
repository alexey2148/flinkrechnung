import 'package:material_ui/material_ui.dart';

/// Compact keyboard accessory bar (primarily for iOS numeric keypads that lack
/// a built-in Return/Done key).
class KeyboardDoneBar extends StatelessWidget {
  const KeyboardDoneBar({
    super.key,
    required this.doneLabel,
    this.onDone,
  });

  final String doneLabel;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: 44,
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        border: Border(
          top: BorderSide(color: theme.dividerColor, width: 0.6),
        ),
      ),
      alignment: Alignment.centerRight,
      child: TextButton(
        onPressed: onDone ?? () => FocusManager.instance.primaryFocus?.unfocus(),
        child: Text(
          doneLabel,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
