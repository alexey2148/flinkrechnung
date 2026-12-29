import 'package:flutter_test/flutter_test.dart';
import 'package:flinkrechnung/core/app_strings.dart';
import 'package:flinkrechnung/data/models/company_profile.dart';
import 'package:flinkrechnung/data/models/invoice.dart';
import 'package:flinkrechnung/data/models/invoice_item.dart';
import 'package:flinkrechnung/services/email_composer_service.dart';

void main() {
  const composer = EmailComposerService();
  const profile = CompanyProfile(
    companyName: 'FlinkRechnung Musterstudio',
    ownerName: 'Max Mustermann',
    signatureName: 'Ihr FlinkRechnung Musterstudio',
  );

  test('erstellt deutschen E-Mail-Entwurf für Rechnung mit Empfänger und Zahlungsziel', () {
    final invoice = Invoice(
      id: 1,
      invoiceNumber: 'RE-2026-0001',
      clientNameSnapshot: 'Familie Weber',
      clientSalutationSnapshot: 'Sehr geehrte Frau Weber',
      clientEmailSnapshot: ' weber@example.de ',
      isSmallBusinessSnapshot: true,
      issueDate: DateTime(2026, 12, 20),
      dueDate: DateTime(2027, 1, 3),
      status: InvoiceStatus.finalized,
      items: const [
        InvoiceItem(
          title: 'Mathematik',
          quantity: 2,
          unitPriceCents: 3500,
          vatRatePercent: 0,
        ),
      ],
      createdAt: DateTime(2026, 12, 20),
      updatedAt: DateTime(2026, 12, 20),
    );

    final draft = composer.buildEmailDraft(invoice: invoice, profile: profile);
    expect(draft.recipients, ['weber@example.de']);
    expect(draft.subject, 'Rechnung RE-2026-0001');
    expect(draft.body, contains('Sehr geehrte Frau Weber,'));
    expect(draft.body, contains('70,00 €'));
    expect(draft.body, contains('03.01.2027'));
    expect(draft.body, contains('Ihr FlinkRechnung Musterstudio'));
  });

  test('erstellt englischen E-Mail-Entwurf für Gutschrift ohne Zahlungsziel', () {
    final creditNote = Invoice(
      id: 2,
      invoiceNumber: 'GS-2026-0001',
      documentType: InvoiceDocumentType.creditNote,
      referenceInvoiceNumber: 'RE-2026-0001',
      clientNameSnapshot: 'Acme Corp',
      clientSalutationSnapshot: 'Dear Ms. Smith',
      clientEmailSnapshot: '',
      language: AppLanguage.en,
      isSmallBusinessSnapshot: false,
      pricesIncludeVatSnapshot: true,
      issueDate: DateTime(2026, 12, 28),
      dueDate: DateTime(2026, 12, 28),
      status: InvoiceStatus.finalized,
      items: const [
        InvoiceItem(
          title: 'Consulting',
          quantity: 1,
          unitPriceCents: -11900,
          vatRatePercent: 19,
        ),
      ],
      createdAt: DateTime(2026, 12, 28),
      updatedAt: DateTime(2026, 12, 28),
    );

    final draft = composer.buildEmailDraft(
      invoice: creditNote,
      profile: profile,
    );
    expect(draft.recipients, isEmpty);
    expect(draft.subject, 'Credit Note GS-2026-0001');
    expect(draft.body, contains('Dear Ms. Smith,'));
    expect(draft.body, contains('cancelling invoice RE-2026-0001'));
    expect(draft.body, contains('-119.00 €'));
  });
}
