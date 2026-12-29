import 'package:material_ui/material_ui.dart';

import '../../core/app_strings.dart';
import '../../data/models/invoice.dart';

/// Shows a confirmation dialog before deleting a draft, invoice, or credit note.
/// Displays an explicit compliance/sample-data warning for finalized documents.
Future<bool> confirmDeleteInvoiceDialog(
  BuildContext context, {
  required Invoice invoice,
  required AppStrings strings,
}) async {
  final isLocked = invoice.isLocked;
  final title = isLocked
      ? strings.deleteFinalizedDialogTitle(invoice.isCreditNote)
      : strings.deleteDraftDialogTitle;
  final body = isLocked
      ? strings.deleteFinalizedDialogBody(
          isCreditNote: invoice.isCreditNote,
          number: invoice.invoiceNumber ?? '',
          clientName: invoice.clientNameSnapshot,
        )
      : strings.deleteDraftDialogBody(invoice.clientNameSnapshot);

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      final scheme = Theme.of(dialogContext).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.deleteConfirmButton),
          ),
        ],
      );
    },
  );
  return confirmed == true;
}
