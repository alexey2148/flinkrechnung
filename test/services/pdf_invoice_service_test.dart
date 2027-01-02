import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flinkrechnung/core/app_strings.dart';
import 'package:flinkrechnung/core/pdf_style.dart';
import 'package:flinkrechnung/data/models/company_profile.dart';
import 'package:flinkrechnung/data/models/invoice.dart';
import 'package:flinkrechnung/data/models/invoice_item.dart';
import 'package:flinkrechnung/services/pdf_invoice_service.dart';

void main() {
  late PdfInvoiceService pdfService;
  late PdfFontSet fontSet;

  setUpAll(() async {
    pdfService = const PdfInvoiceService();
    fontSet = await PdfFontSet.loadFromDirectory('assets/fonts');
  });

  test('erzeugt gültiges A4-Rechnungs-PDF im Geschäftsbrief-Layout', () async {
    const profile = CompanyProfile(
      companyName: 'FlinkRechnung Musterstudio',
      ownerName: 'Max Mustermann',
      street: 'Musterstraße 12',
      postalCode: '86343',
      city: 'Musterstadt',
      bankAccountHolder: 'Max Mustermann',
      iban: 'DE89 3704 0044 0532 0130 00',
      bic: 'DEFFDEFFXXX',
      isSmallBusiness: true,
      signatureName: 'Ihr FlinkRechnung Musterstudio',
    );

    final invoice = Invoice(
      id: 1,
      invoiceNumber: 'RE-2026-0001',
      clientNameSnapshot: 'Familie Weber',
      clientSalutationSnapshot: 'Sehr geehrte Frau Weber',
      clientAddressSnapshot: 'Bahnhofstraße 14\n12345 Musterstadt',
      isSmallBusinessSnapshot: true,
      smallBusinessNoticeSnapshot:
          'Gemäß § 19 UStG wird keine Umsatzsteuer berechnet.',
      issueDate: DateTime(2026, 12, 19),
      dueDate: DateTime(2027, 1, 2),
      status: InvoiceStatus.finalized,
      introText:
          'für unsere Leistungen in vergangenen Monaten erlauben wir uns folgende Leistungen in Rechnung zu stellen:',
      items: const [
        InvoiceItem(
          position: 1,
          title: 'Unterricht im Fach Mathematik',
          description: 'Termine: 03.12., 10.12., 17.12.\nEinzelunterricht',
          quantity: 6,
          unit: 'Stunden',
          unitPriceCents: 3500,
          vatRatePercent: 0,
        ),
      ],
      createdAt: DateTime(2026, 12, 19),
      updatedAt: DateTime(2026, 12, 19),
    );

    final bytes = await pdfService.generateInvoicePdf(
      invoice: invoice,
      profile: profile,
      fonts: fontSet,
    );

    expect(bytes.length, greaterThan(5000));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');

    final tempDir = await Directory.systemTemp.createTemp('pdf_test_');
    try {
      final saved = await pdfService.saveInvoicePdf(
        invoice: invoice,
        profile: profile,
        targetDirectory: tempDir,
        fonts: fontSet,
      );
      expect(await saved.exists(), isTrue);
      expect(
        saved.path.endsWith('2026-12_RE-2026-0001_Familie_Weber.pdf'),
        isTrue,
      );
    } finally {
      await tempDir.delete(recursive: true);
    }
  });

  test('erzeugt gültiges PDF mit zentriertem Logo oben in der Mitte', () async {
    // Minimales gültiges 1x1-PNG als Test-Logo.
    const pngBase64 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
    final tempDir = await Directory.systemTemp.createTemp('pdf_logo_test_');
    try {
      final logoFile = File('${tempDir.path}/logo.png');
      await logoFile.writeAsBytes(base64Decode(pngBase64));

      final profile = CompanyProfile(
        companyName: 'FlinkRechnung Musterstudio',
        ownerName: 'Max Mustermann',
        city: 'Musterstadt',
        logoPath: logoFile.path,
        isSmallBusiness: true,
      );

      final invoice = Invoice(
        id: 2,
        invoiceNumber: 'RE-2026-0002',
        clientNameSnapshot: 'Familie Becker',
        issueDate: DateTime(2026, 12, 19),
        dueDate: DateTime(2027, 1, 2),
        status: InvoiceStatus.finalized,
        items: const [
          InvoiceItem(
            position: 1,
            title: 'Nachhilfe',
            quantity: 2,
            unit: 'Stunden',
            unitPriceCents: 3500,
            vatRatePercent: 0,
          ),
        ],
        createdAt: DateTime(2026, 12, 19),
        updatedAt: DateTime(2026, 12, 19),
      );

      final bytes = await pdfService.generateInvoicePdf(
        invoice: invoice,
        profile: profile,
        fonts: fontSet,
      );

      expect(bytes.length, greaterThan(5000));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    } finally {
      await tempDir.delete(recursive: true);
    }
  });

  test('unterstützt alle Schriftarten, Textfarben und Firmen-Fußzeile', () async {
    final invoice = Invoice(
      id: 3,
      invoiceNumber: 'RE-2026-0003',
      clientNameSnapshot: 'Familie Müller',
      clientSalutationSnapshot: 'Sehr geehrte Frau Müller',
      issueDate: DateTime(2026, 12, 19),
      dueDate: DateTime(2027, 1, 2),
      status: InvoiceStatus.finalized,
      items: const [
        InvoiceItem(
          position: 1,
          title: 'Unterricht im Fach Mathematik',
          quantity: 5,
          unit: 'Stunden',
          unitPriceCents: 3500,
          vatRatePercent: 0,
        ),
      ],
      createdAt: DateTime(2026, 12, 19),
      updatedAt: DateTime(2026, 12, 19),
    );

    for (final fontChoice in PdfFontChoice.values) {
      final loadedFonts = await PdfFontSet.loadFromDirectory(
        'assets/fonts',
        family: fontChoice,
      );
      final profile = CompanyProfile(
        companyName: 'FlinkRechnung Musterstudio',
        ownerName: 'Max Mustermann',
        website: 'www.flinkrechnung.de',
        email: 'info@flinkrechnung.de',
        phone: '01234567890',
        isSmallBusiness: true,
        pdfFontFamily: fontChoice.id,
        pdfTextColorHex: '#1E3A5F',
        pdfFooterPrimaryColorHex: '#FF7814',
        pdfFooterSecondaryColorHex: '#5E60FF',
      );

      expect(profile.footerCompanyLine, 'FlinkRechnung Musterstudio Inh. Max Mustermann');
      expect(
        profile.footerContactLine,
        'www.flinkrechnung.de - info@flinkrechnung.de - 01234567890',
      );

      final bytes = await pdfService.generateInvoicePdf(
        invoice: invoice,
        profile: profile,
        fonts: loadedFonts,
      );
      expect(bytes.length, greaterThan(5000));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    }
  });

  test('erzeugt englische Rechnung (Invoice No.) inklusive Dateiname', () async {
    final fontSet = await PdfFontSet.loadFromDirectory('assets/fonts');
    const profile = CompanyProfile(
      companyName: 'FlinkRechnung Musterstudio',
      ownerName: 'Max Mustermann',
      city: 'Musterstadt',
      website: 'www.flinkrechnung.de',
      email: 'info@flinkrechnung.de',
      phone: '01234567890',
      iban: 'DE89370400440532013000',
      isSmallBusiness: true,
    );

    final invoiceEn = Invoice(
      id: 4,
      invoiceNumber: 'RE-2026-0004',
      clientNameSnapshot: 'Acme Corp',
      clientSalutationSnapshot: 'Dear Ms. Smith',
      clientAddressSnapshot: '10 Downing Street\nLondon',
      isSmallBusinessSnapshot: true,
      issueDate: DateTime(2026, 12, 27),
      dueDate: DateTime(2027, 1, 10),
      status: InvoiceStatus.finalized,
      language: AppLanguage.en,
      items: const [
        InvoiceItem(
          position: 1,
          title: 'Mathematics Coaching',
          quantity: 3,
          unit: 'Hours',
          unitPriceCents: 4000,
          vatRatePercent: 0,
        ),
      ],
      createdAt: DateTime(2026, 12, 27),
      updatedAt: DateTime(2026, 12, 27),
    );

    final bytes = await pdfService.generateInvoicePdf(
      invoice: invoiceEn,
      profile: profile,
      fonts: fontSet,
    );
    expect(bytes.length, greaterThan(5000));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');

    final draftEn = invoiceEn.copyWith(clearInvoiceNumber: true);
    expect(
      pdfService.buildPdfFileName(draftEn),
      '2026-12_DRAFT-4_Acme_Corp.pdf',
    );
  });

  test('DIN 5008 Form B Maße sind konsistent', () {
    expect(
      Din5008FormBLayout.pageMarginTopMm + Din5008FormBLayout.headerZoneHeightMm,
      closeTo(45.0, 0.001),
    );
    expect(Din5008FormBLayout.addressFieldTopMm, closeTo(45.0, 0.001));
    expect(
      Din5008FormBLayout.addressFieldTopMm +
          Din5008FormBLayout.returnZoneHeightMm,
      closeTo(62.7, 0.001),
    );
    expect(Din5008FormBLayout.recipientZoneTopMm, closeTo(62.7, 0.001));
    expect(
      Din5008FormBLayout.recipientZoneTopMm +
          Din5008FormBLayout.recipientZoneHeightMm,
      closeTo(90.0, 0.001),
    );
    expect(Din5008FormBLayout.pageMarginLeftMm, closeTo(25.0, 0.001));
    expect(
      Din5008FormBLayout.pageMarginLeftMm +
          Din5008FormBLayout.addressFieldWidthMm,
      closeTo(105.0, 0.001),
    );
    expect(Din5008FormBLayout.foldMark1TopMm, closeTo(105.0, 0.001));
    expect(Din5008FormBLayout.punchMarkTopMm, closeTo(148.5, 0.001));
    expect(Din5008FormBLayout.foldMark2TopMm, closeTo(210.0, 0.001));
  });

  test('erzeugt mehrseitige Rechnung im DIN-5008-Form-B-Layout ohne Fehler',
      () async {
    const pngBase64 =
        'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
    final tempDir = await Directory.systemTemp.createTemp('pdf_multipage_');
    try {
      final logoFile = File('${tempDir.path}/logo.png');
      await logoFile.writeAsBytes(base64Decode(pngBase64));

      final items = List<InvoiceItem>.generate(
        25,
        (index) => InvoiceItem(
          position: index + 1,
          title: 'Unterrichtseinheit ${index + 1}',
          description: 'Einzelunterricht Mathematik inklusive Vorbereitung',
          quantity: 1.5,
          unit: 'Stunden',
          unitPriceCents: 3500,
          vatRatePercent: 0,
        ),
      );

      final invoice = Invoice(
        id: 5,
        invoiceNumber: 'RE-2026-0005',
        clientNameSnapshot: 'Familie Weber',
        clientSalutationSnapshot: 'Sehr geehrte Frau Weber',
        clientAddressSnapshot: 'Bahnhofstraße 14\n12345 Musterstadt',
        isSmallBusinessSnapshot: true,
        issueDate: DateTime(2026, 12, 27),
        dueDate: DateTime(2027, 1, 10),
        status: InvoiceStatus.finalized,
        items: items,
        createdAt: DateTime(2026, 12, 27),
        updatedAt: DateTime(2026, 12, 27),
      );

      for (final logoPath in <String?>[null, logoFile.path]) {
        final profile = CompanyProfile(
          companyName: 'FlinkRechnung Musterstudio',
          ownerName: 'Max Mustermann',
          street: 'Musterstraße 12',
          postalCode: '86343',
          city: 'Musterstadt',
          logoPath: logoPath,
          isSmallBusiness: true,
        );
        final bytes = await pdfService.generateInvoicePdf(
          invoice: invoice,
          profile: profile,
          fonts: fontSet,
        );
        expect(bytes.length, greaterThan(5000));
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      }
    } finally {
      await tempDir.delete(recursive: true);
    }
  });

  test('erzeugt gültige Gutschrift/Stornorechnung als PDF (DE & EN)', () async {
    const profile = CompanyProfile(
      companyName: 'FlinkRechnung Musterstudio',
      ownerName: 'Max Mustermann',
      city: 'Musterstadt',
      iban: 'DE89370400440532013000',
      isSmallBusiness: true,
    );

    for (final lang in AppLanguage.values) {
      final creditNote = Invoice(
        id: 6,
        invoiceNumber: 'GS-2026-0001',
        documentType: InvoiceDocumentType.creditNote,
        referenceInvoiceId: 1,
        referenceInvoiceNumber: 'RE-2026-0001',
        clientNameSnapshot: 'Familie Weber',
        clientSalutationSnapshot: lang == AppLanguage.en
            ? 'Dear Ms. Weber'
            : 'Sehr geehrte Frau Weber',
        clientAddressSnapshot: 'Bahnhofstraße 14\n12345 Musterstadt',
        isSmallBusinessSnapshot: true,
        issueDate: DateTime(2026, 12, 28),
        dueDate: DateTime(2026, 12, 28),
        status: InvoiceStatus.finalized,
        language: lang,
        items: const [
          InvoiceItem(
            position: 1,
            title: 'Unterricht im Fach Mathematik',
            quantity: 4,
            unit: 'Stunden',
            unitPriceCents: -3500,
            vatRatePercent: 0,
          ),
        ],
        createdAt: DateTime(2026, 12, 28),
        updatedAt: DateTime(2026, 12, 28),
      );

      final bytes = await pdfService.generateInvoicePdf(
        invoice: creditNote,
        profile: profile,
        fonts: fontSet,
      );
      expect(bytes.length, greaterThan(5000));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(
        pdfService.buildPdfFileName(creditNote),
        '2026-12_GS-2026-0001_Familie_Weber.pdf',
      );
    }
  });

  test('erzeugt Rechnung mit enthaltener MwSt. aus Bruttopreisen (DE & EN)',
      () async {
    const profile = CompanyProfile(
      companyName: 'Muster Studio',
      ownerName: 'Max Muster',
      city: 'München',
      iban: 'DE89370400440532013000',
      isSmallBusiness: false,
      pricesIncludeVat: true,
    );

    for (final lang in AppLanguage.values) {
      final grossInvoice = Invoice(
        id: 7,
        invoiceNumber: 'RE-2026-0007',
        clientNameSnapshot: 'Acme GmbH',
        isSmallBusinessSnapshot: false,
        pricesIncludeVatSnapshot: true,
        issueDate: DateTime(2026, 12, 28),
        dueDate: DateTime(2027, 1, 11),
        status: InvoiceStatus.finalized,
        language: lang,
        items: const [
          InvoiceItem(
            position: 1,
            title: 'Beratung (inkl. MwSt.)',
            quantity: 1,
            unit: 'Stunde',
            unitPriceCents: 11900,
            vatRatePercent: 19,
          ),
        ],
        createdAt: DateTime(2026, 12, 28),
        updatedAt: DateTime(2026, 12, 28),
      );

      expect(grossInvoice.totals.grossTotalCents, 11900);
      expect(grossInvoice.totals.netTotalCents, 10000);
      expect(grossInvoice.totals.vatTotalCents, 1900);

      final bytes = await pdfService.generateInvoicePdf(
        invoice: grossInvoice,
        profile: profile,
        fonts: fontSet,
      );
      expect(bytes.length, greaterThan(5000));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    }
  });

  test('rendert PDF mit aktiviertem GiroCode größer als ohne GiroCode',
      () async {
    const baseProfile = CompanyProfile(
      companyName: 'FlinkRechnung Musterstudio',
      ownerName: 'Max Mustermann',
      city: 'Musterstadt',
      iban: 'DE89370400440532013000',
      bic: 'COBADEFFXXX',
      isSmallBusiness: true,
    );

    final invoice = Invoice(
      id: 8,
      invoiceNumber: 'RE-2026-0008',
      clientNameSnapshot: 'Musterkunde GmbH',
      isSmallBusinessSnapshot: true,
      issueDate: DateTime(2026, 12, 29),
      dueDate: DateTime(2027, 1, 12),
      status: InvoiceStatus.finalized,
      items: const [
        InvoiceItem(
          position: 1,
          title: 'Beratung',
          quantity: 2,
          unit: 'Stunden',
          unitPriceCents: 7500,
          vatRatePercent: 0,
        ),
      ],
      createdAt: DateTime(2026, 12, 29),
      updatedAt: DateTime(2026, 12, 29),
    );

    final withQr = await pdfService.generateInvoicePdf(
      invoice: invoice,
      profile: baseProfile.copyWith(showGiroCode: true),
      fonts: fontSet,
    );
    final withoutQr = await pdfService.generateInvoicePdf(
      invoice: invoice,
      profile: baseProfile.copyWith(showGiroCode: false),
      fonts: fontSet,
    );

    expect(String.fromCharCodes(withQr.take(5)), '%PDF-');
    expect(String.fromCharCodes(withoutQr.take(5)), '%PDF-');
    expect(withQr.length, greaterThan(withoutQr.length));
  });

  test('GiroCode-QR-Vektoren werden im PDF-Stream tatsächlich gezeichnet (Umlaute, Bindestrich-IBAN & Mehrseiter)',
      () async {
    int countPdfRectangles(List<int> pdfBytes) {
      var rectCount = 0;
      final streamMarker = ascii.encode('stream');
      final endStreamMarker = ascii.encode('endstream');
      var offset = 0;

      while (offset < pdfBytes.length) {
        final start = _findBytes(pdfBytes, streamMarker, offset);
        if (start == -1) break;
        var dataStart = start + streamMarker.length;
        if (dataStart < pdfBytes.length && pdfBytes[dataStart] == 0x0D) {
          dataStart++;
        }
        if (dataStart < pdfBytes.length && pdfBytes[dataStart] == 0x0A) {
          dataStart++;
        }
        final end = _findBytes(pdfBytes, endStreamMarker, dataStart);
        if (end == -1) break;
        var dataEnd = end;
        while (dataEnd > dataStart &&
            (pdfBytes[dataEnd - 1] == 0x0A || pdfBytes[dataEnd - 1] == 0x0D)) {
          dataEnd--;
        }
        try {
          final decoded = zlib.decode(pdfBytes.sublist(dataStart, dataEnd));
          final text = latin1.decode(decoded);
          rectCount += RegExp(r'\bre\b').allMatches(text).length;
        } on FormatException {
          // Non-FlateDecode stream (e.g. font/binary), skip.
        }
        offset = end + endStreamMarker.length;
      }
      return rectCount;
    }

    const baseProfile = CompanyProfile(
      companyName: 'Büro Müller & Söhne',
      ownerName: 'Jürgen Müller',
      city: 'München',
      iban: 'DE89-3704-0044-0532-0130-00',
      bic: 'COBADEFFXXX',
      isSmallBusiness: true,
    );

    final invoice = Invoice(
      id: 9,
      invoiceNumber: 'RE-2026-0009',
      clientNameSnapshot: 'Schäfer GmbH',
      isSmallBusinessSnapshot: true,
      issueDate: DateTime(2026, 12, 29),
      dueDate: DateTime(2027, 1, 12),
      status: InvoiceStatus.finalized,
      items: const [
        InvoiceItem(
          position: 1,
          title: 'Prüfung & Beratung',
          quantity: 3,
          unit: 'Stunden',
          unitPriceCents: 6500,
          vatRatePercent: 0,
        ),
      ],
      createdAt: DateTime(2026, 12, 29),
      updatedAt: DateTime(2026, 12, 29),
    );

    final withQr = await pdfService.generateInvoicePdf(
      invoice: invoice,
      profile: baseProfile.copyWith(showGiroCode: true),
      fonts: fontSet,
    );
    final withoutQr = await pdfService.generateInvoicePdf(
      invoice: invoice,
      profile: baseProfile.copyWith(showGiroCode: false),
      fonts: fontSet,
    );

    final rectsWithQr = countPdfRectangles(withQr);
    final rectsWithoutQr = countPdfRectangles(withoutQr);
    expect(rectsWithQr - rectsWithoutQr, greaterThan(250));

    // Auch auf mehrseitigen Rechnungen (>15 Positionen) müssen die QR-Module gezeichnet werden.
    final multiPageInvoice = invoice.copyWith(
      items: List<InvoiceItem>.generate(
        18,
        (i) => InvoiceItem(
          position: i + 1,
          title: 'Position ${i + 1}: Ausführliche Leistungsbeschreibung',
          quantity: 1,
          unit: 'Std.',
          unitPriceCents: 5000,
          vatRatePercent: 0,
        ),
      ),
    );
    final multiWithQr = await pdfService.generateInvoicePdf(
      invoice: multiPageInvoice,
      profile: baseProfile.copyWith(showGiroCode: true),
      fonts: fontSet,
    );
    final multiWithoutQr = await pdfService.generateInvoicePdf(
      invoice: multiPageInvoice,
      profile: baseProfile.copyWith(showGiroCode: false),
      fonts: fontSet,
    );
    expect(
      countPdfRectangles(multiWithQr) - countPdfRectangles(multiWithoutQr),
      greaterThan(250),
    );
  });

  test('Standard-Fußzeile ist neutral in Rechnungstextfarbe und Firmenname ersetzt Logo im Briefkopf',
      () async {
    const defaultProfile = CompanyProfile(companyName: 'FlinkRechnung Studio');
    expect(
      defaultProfile.pdfFooterPrimaryColorHex,
      PdfStyleOptions.defaultTextColorHex,
    );
    expect(
      defaultProfile.pdfFooterSecondaryColorHex,
      PdfStyleOptions.defaultTextColorHex,
    );
    expect(defaultProfile.showCompanyNameInHeader, isFalse);

    final fontSet = await PdfFontSet.loadFromDirectory(
      'assets/fonts',
      family: PdfFontChoice.montserrat,
    );
    // Minimal 1x1 PNG als data-URI: darf bei showCompanyNameInHeader=true nicht das Text-Header-Layout blockieren.
    final logoUri =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=';
    final profile = CompanyProfile(
      companyName: 'FlinkRechnung Musterstudio',
      ownerName: 'Max Mustermann',
      city: 'Berlin',
      logoPath: logoUri,
      showCompanyNameInHeader: true,
      pdfFontFamily: PdfFontChoice.montserrat.id,
      pdfTextColorHex: '#1E3A5F',
      isSmallBusiness: true,
    );
    final invoice = Invoice(
      id: 9,
      invoiceNumber: 'RE-2027-0001',
      clientNameSnapshot: 'Test GmbH',
      issueDate: DateTime(2027, 1, 2),
      dueDate: DateTime(2027, 1, 16),
      status: InvoiceStatus.finalized,
      items: const [
        InvoiceItem(title: 'Leistung', quantity: 1, unitPriceCents: 10000),
      ],
      createdAt: DateTime(2027, 1, 2),
      updatedAt: DateTime(2027, 1, 2),
    );

    final bytesWithName = await pdfService.generateInvoicePdf(
      invoice: invoice,
      profile: profile,
      fonts: fontSet,
    );
    final bytesWithLogo = await pdfService.generateInvoicePdf(
      invoice: invoice,
      profile: profile.copyWith(showCompanyNameInHeader: false),
      fonts: fontSet,
    );

    expect(String.fromCharCodes(bytesWithName.take(5)), '%PDF-');
    expect(bytesWithName, isNot(equals(bytesWithLogo)));
  });
}

int _findBytes(List<int> haystack, List<int> needle, int start) {
  final limit = haystack.length - needle.length;
  for (var i = start; i <= limit; i++) {
    var matched = true;
    for (var j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        matched = false;
        break;
      }
    }
    if (matched) return i;
  }
  return -1;
}
