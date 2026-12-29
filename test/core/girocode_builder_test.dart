import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:flinkrechnung/core/app_strings.dart';
import 'package:flinkrechnung/core/girocode_builder.dart';
import 'package:flinkrechnung/data/models/company_profile.dart';
import 'package:flinkrechnung/data/models/invoice.dart';
import 'package:flinkrechnung/data/models/invoice_item.dart';

void main() {
  test('erzeugt gültigen EPC069-12 v002 GiroCode-Payload (DE & EN)', () {
    final payload = GiroCodeBuilder.buildEpcPayload(
      recipientName: 'Max\nMustermann',
      iban: 'de89 3704 0044 0532 0130 00',
      bic: 'cobadeffxxx',
      amountCents: 14050,
      remittanceText: 'Rechnung RE-2026-0001',
    );

    expect(payload, isNotNull);
    final lines = payload!.split('\n');
    expect(lines, [
      'BCD',
      '002',
      '1',
      'SCT',
      'COBADEFFXXX',
      'Max Mustermann',
      'DE89370400440532013000',
      'EUR140.50',
      '',
      '',
      'Rechnung RE-2026-0001',
    ]);
    expect(utf8.encode(payload).length, lessThanOrEqualTo(331));

    // Ungültiger BIC wird sauber weggelassen (optional im EPC-Standard).
    final noBicPayload = GiroCodeBuilder.buildEpcPayload(
      recipientName: 'Max Mustermann',
      iban: 'DE89370400440532013000',
      bic: 'UNGUELTIG',
      amountCents: 500,
      remittanceText: 'Invoice RE-2026-0002',
    );
    expect(noBicPayload!.split('\n')[4], isEmpty);
    expect(noBicPayload.split('\n')[7], 'EUR5.00');
  });

  test('kürzt lange Empfänger-/Verwendungszwecktexte und hält 331-Byte-Limit ein',
      () {
    final payload = GiroCodeBuilder.buildEpcPayload(
      recipientName: 'Ä' * 90,
      iban: 'DE89370400440532013000',
      amountCents: 10000,
      remittanceText: 'Ü' * 200,
    );

    expect(payload, isNotNull);
    final lines = payload!.split('\n');
    expect(lines[5].runes.length, lessThanOrEqualTo(70));
    expect(lines[10].runes.length, lessThanOrEqualTo(140));
    expect(
      utf8.encode(payload).length,
      lessThanOrEqualTo(GiroCodeBuilder.maxPayloadBytes),
    );
  });

  test('buildForInvoice berücksichtigt Schalter, Gutschriften, IBAN und Betrag',
      () {
    final now = DateTime(2026, 12, 29);
    const profile = CompanyProfile(
      companyName: 'FlinkRechnung Musterstudio',
      ownerName: 'Max Mustermann',
      iban: 'DE89 3704 0044 0532 0130 00',
      bic: 'COBADEFFXXX',
      showGiroCode: true,
    );

    final invoice = Invoice(
      invoiceNumber: 'RE-2026-0007',
      clientNameSnapshot: 'Kunde GmbH',
      issueDate: now,
      dueDate: now.add(const Duration(days: 14)),
      language: AppLanguage.de,
      items: const [
        InvoiceItem(title: 'Leistung', quantity: 1, unitPriceCents: 14000),
      ],
      createdAt: now,
      updatedAt: now,
    );

    final dePayload = GiroCodeBuilder.buildForInvoice(
      invoice: invoice,
      profile: profile,
    );
    expect(dePayload, contains('Rechnung RE-2026-0007'));
    expect(dePayload, contains('EUR140.00'));

    final enPayload = GiroCodeBuilder.buildForInvoice(
      invoice: invoice.copyWith(language: AppLanguage.en),
      profile: profile,
    );
    expect(enPayload, contains('Invoice RE-2026-0007'));

    // Ausgeschaltet im Profil -> null.
    expect(
      GiroCodeBuilder.buildForInvoice(
        invoice: invoice,
        profile: profile.copyWith(showGiroCode: false),
      ),
      isNull,
    );

    // Gutschrift -> null.
    expect(
      GiroCodeBuilder.buildForInvoice(
        invoice: invoice.copyWith(documentType: InvoiceDocumentType.creditNote),
        profile: profile,
      ),
      isNull,
    );

    // Fehlende / ungültige IBAN -> null.
    expect(
      GiroCodeBuilder.buildForInvoice(
        invoice: invoice,
        profile: profile.copyWith(iban: '1234'),
      ),
      isNull,
    );

    // Betrag <= 0 -> null.
    expect(
      GiroCodeBuilder.buildForInvoice(
        invoice: invoice.copyWith(items: const []),
        profile: profile,
      ),
      isNull,
    );

    // Fehlender Kontoinhaber / Firmenname -> null.
    expect(
      GiroCodeBuilder.buildForInvoice(
        invoice: invoice,
        profile: const CompanyProfile(
          companyName: '',
          ownerName: '',
          iban: 'DE89370400440532013000',
        ),
      ),
      isNull,
    );

    // Bindestriche und geschützte Leerzeichen in IBAN werden bereinigt.
    expect(
      GiroCodeBuilder.normalizeIban('de89-3704\u00A00044-0532-0130-00'),
      'DE89370400440532013000',
    );
    expect(
      GiroCodeBuilder.checkReadiness(
        enabled: true,
        recipientName: 'Max Mustermann',
        iban: 'DE89-3704-0044-0532-0130-00',
      ),
      GiroCodeReadiness.ready,
    );
    expect(
      GiroCodeBuilder.checkReadiness(
        enabled: true,
        recipientName: 'Max Mustermann',
        iban: '1234',
      ),
      GiroCodeReadiness.invalidIban,
    );
    expect(
      GiroCodeBuilder.checkReadiness(
        enabled: true,
        recipientName: '   ',
        iban: 'DE89370400440532013000',
      ),
      GiroCodeReadiness.missingRecipient,
    );
    expect(
      GiroCodeBuilder.checkReadiness(
        enabled: false,
        recipientName: '',
        iban: '',
      ),
      GiroCodeReadiness.disabled,
    );
  });
}
