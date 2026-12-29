import '../core/app_strings.dart';
import '../core/money.dart';
import '../core/salutation_helper.dart';
import '../data/models/company_profile.dart';
import '../data/models/invoice.dart';

/// Prefilled email data (recipients, subject, body) for an invoice or credit note.
class InvoiceEmailDraft {
  const InvoiceEmailDraft({
    required this.recipients,
    required this.subject,
    required this.body,
  });

  final List<String> recipients;
  final String subject;
  final String body;
}

/// Builds localized (DE/EN) email drafts for invoices and credit notes.
class EmailComposerService {
  const EmailComposerService();

  InvoiceEmailDraft buildEmailDraft({
    required Invoice invoice,
    required CompanyProfile profile,
  }) {
    final lang = invoice.language;
    final isEn = lang == AppLanguage.en;
    final invStrings = AppStrings(lang);
    final docNr = invoice.invoiceNumber ?? invStrings.draftLabel;
    final amount = MoneyFormatter.formatEuroCents(
      invoice.totals.grossTotalCents,
      language: lang,
    );
    final dueDate = MoneyFormatter.formatDate(invoice.dueDate, language: lang);
    final email = invoice.clientEmailSnapshot.trim();
    final recipients = email.isNotEmpty ? <String>[email] : const <String>[];

    final rawSalutation = invoice.clientSalutationSnapshot.trim();
    final salutation = rawSalutation.isNotEmpty
        ? SalutationHelper.formatForPdf(rawSalutation)
        : (isEn ? 'Dear Sir or Madam,' : 'Sehr geehrte Damen und Herren,');

    final signature = profile.effectiveSignatureName;

    if (invoice.isCreditNote) {
      final refNr = (invoice.referenceInvoiceNumber ?? '').trim();
      final subject = invStrings.shareCreditNoteSubject(docNr);
      final body = isEn
          ? [
              salutation,
              '',
              if (refNr.isNotEmpty)
                'Please find attached credit note $docNr cancelling invoice $refNr for $amount.'
              else
                'Please find attached credit note $docNr for $amount.',
              '',
              'Should you have any questions, please feel free to reply to this email.',
              '',
              'Kind regards,',
              if (signature.isNotEmpty) signature,
            ].join('\n')
          : [
              salutation,
              '',
              if (refNr.isNotEmpty)
                'anbei erhalten Sie die Gutschrift / Stornorechnung $docNr zur Rechnung $refNr über $amount.'
              else
                'anbei erhalten Sie die Gutschrift / Stornorechnung $docNr über $amount.',
              '',
              'Bei Rückfragen stehen wir Ihnen gerne zur Verfügung.',
              '',
              'Mit freundlichen Grüßen',
              if (signature.isNotEmpty) signature,
            ].join('\n');

      return InvoiceEmailDraft(
        recipients: recipients,
        subject: subject,
        body: body,
      );
    }

    final subject = invStrings.shareSubject(docNr);
    final body = isEn
        ? [
            salutation,
            '',
            'Please find attached invoice $docNr for $amount, due on $dueDate.',
            '',
            'Should you have any questions, please feel free to reply to this email.',
            '',
            'Kind regards,',
            if (signature.isNotEmpty) signature,
          ].join('\n')
        : [
            salutation,
            '',
            'anbei erhalten Sie Ihre Rechnung $docNr über $amount (Zahlungsziel: $dueDate).',
            '',
            'Bei Rückfragen stehen wir Ihnen gerne zur Verfügung.',
            '',
            'Mit freundlichen Grüßen',
            if (signature.isNotEmpty) signature,
          ].join('\n');

    return InvoiceEmailDraft(
      recipients: recipients,
      subject: subject,
      body: body,
    );
  }
}
