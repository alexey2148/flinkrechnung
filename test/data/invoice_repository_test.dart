import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flinkrechnung/data/database/app_database.dart';
import 'package:flinkrechnung/data/models/client.dart';
import 'package:flinkrechnung/data/models/company_profile.dart';
import 'package:flinkrechnung/data/models/invoice.dart';
import 'package:flinkrechnung/data/models/invoice_item.dart';
import 'package:flinkrechnung/data/models/service_template.dart';
import 'package:flinkrechnung/data/repositories/client_repository.dart';
import 'package:flinkrechnung/data/repositories/company_repository.dart';
import 'package:flinkrechnung/data/repositories/invoice_repository.dart';
import 'package:flinkrechnung/data/repositories/template_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late AppDatabase appDb;
  late CompanyRepository companyRepo;
  late ClientRepository clientRepo;
  late TemplateRepository templateRepo;
  late InvoiceRepository invoiceRepo;

  setUp(() async {
    appDb = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    await appDb.database;
    companyRepo = CompanyRepository(appDb);
    clientRepo = ClientRepository(appDb);
    templateRepo = TemplateRepository(appDb);
    invoiceRepo = InvoiceRepository(appDb);
  });

  tearDown(() async {
    await appDb.close();
  });

  test('CompanyRepository speichert und lädt Firmenprofil', () async {
    final saved = await companyRepo.saveProfile(
      const CompanyProfile(
        companyName: 'Muster Beratung',
        ownerName: 'Max Mustermann',
        website: 'www.muster.de',
        email: 'hi@muster.de',
        phone: '0123456',
        iban: 'DE89370400440532013000',
        isSmallBusiness: true,
        invoiceNumberPrefix: 'INV-',
        nextInvoiceNumber: 42,
        pdfDesignEnabled: false,
        pdfFontFamily: 'montserrat',
        pdfTextColorHex: '#1E3A5F',
        pdfFooterPrimaryColorHex: '#FF7814',
        pdfFooterSecondaryColorHex: '#5E60FF',
        showGiroCode: false,
      ),
    );

    final loaded = await companyRepo.getProfile();
    expect(loaded.companyName, saved.companyName);
    expect(loaded.website, 'www.muster.de');
    expect(loaded.pdfDesignEnabled, isFalse);
    expect(loaded.pdfFontFamily, 'montserrat');
    expect(loaded.pdfTextColorHex, '#1E3A5F');
    expect(loaded.showGiroCode, isFalse);
    expect(loaded.isSmallBusiness, isTrue);
    expect(loaded.formatInvoiceNumber(loaded.nextInvoiceNumber, date: DateTime(2026, 12)), 'INV-2026-0042');
  });

  test('ClientRepository und TemplateRepository unterstützen CRUD & Suche', () async {
    final now = DateTime(2026, 12, 19);
    final client = await clientRepo.insert(
      Client(
        name: 'Acme GmbH',
        contactPerson: 'Erika Muster',
        email: 'billing@acme.example',
        createdAt: now,
        updatedAt: now,
      ),
    );

    expect(client.id, isNotNull);
    expect(await clientRepo.listClients(query: 'Acme'), hasLength(1));
    expect(await clientRepo.listClients(query: 'Unbekannt'), isEmpty);

    final template = await templateRepo.insert(
      const ServiceTemplate(
        title: 'Workshop',
        unit: 'Tag',
        unitPriceCents: 120000,
      ),
    );
    expect(template.id, isNotNull);
    expect((await templateRepo.listTemplates()).first.title, 'Workshop');
  });

  test('Finalisierung vergibt fortlaufende Rechnungsnummern und sperrt Rechnung', () async {
    await companyRepo.saveProfile(
      const CompanyProfile(
        companyName: 'Freiberufler Studio',
        invoiceNumberPrefix: 'RE-',
        includeYearInNumber: true,
        nextInvoiceNumber: 1,
        isSmallBusiness: false,
      ),
    );

    final issueDate = DateTime(2026, 12, 19);
    final dueDate = DateTime(2027, 1, 2);

    final draft1 = await invoiceRepo.createDraft(
      Invoice(
        clientNameSnapshot: 'Kunde A GmbH',
        issueDate: issueDate,
        dueDate: dueDate,
        items: const [
          InvoiceItem(title: 'Design', quantity: 5, unitPriceCents: 10000),
        ],
        createdAt: issueDate,
        updatedAt: issueDate,
      ),
    );

    expect(draft1.invoiceNumber, isNull);
    expect(draft1.isLocked, isFalse);

    // Entwurf darf noch bearbeitet werden.
    final updatedDraft1 = await invoiceRepo.updateDraft(
      draft1.copyWith(
        items: const [
          InvoiceItem(title: 'Design', quantity: 6, unitPriceCents: 10000),
        ],
      ),
    );
    expect(updatedDraft1.items.single.quantity, 6);

    final finalized1 = await invoiceRepo.finalizeInvoice(draft1.id!);
    expect(finalized1.invoiceNumber, 'RE-2026-0001');
    expect(finalized1.status, InvoiceStatus.finalized);
    expect(finalized1.isLocked, isTrue);

    // Nachträgliche Änderung oder Löschung muss blockiert werden.
    await expectLater(
      invoiceRepo.updateDraft(finalized1),
      throwsA(isA<InvoiceLockedException>()),
    );
    await expectLater(
      invoiceRepo.deleteDraft(finalized1.id!),
      throwsA(isA<InvoiceLockedException>()),
    );
    await expectLater(
      invoiceRepo.updateStatus(finalized1.id!, InvoiceStatus.draft),
      throwsA(isA<InvoiceLockedException>()),
    );

    // Status-Übergang zu Versendet / Bezahlt + PDF-Pfad funktionieren weiterhin.
    final sent = await invoiceRepo.updateStatus(finalized1.id!, InvoiceStatus.sent);
    expect(sent.status, InvoiceStatus.sent);
    final paid = await invoiceRepo.updateStatus(finalized1.id!, InvoiceStatus.paid);
    expect(paid.status, InvoiceStatus.paid);
    await invoiceRepo.setPdfPath(finalized1.id!, '/tmp/RE-2026-0001.pdf');
    expect((await invoiceRepo.getById(finalized1.id!))?.pdfPath, '/tmp/RE-2026-0001.pdf');

    // Zweite Rechnung erhält automatisch RE-2026-0002.
    final draft2 = await invoiceRepo.createDraft(
      Invoice(
        clientNameSnapshot: 'Kunde B',
        issueDate: issueDate,
        dueDate: dueDate,
        items: const [
          InvoiceItem(title: 'Coaching', quantity: 2, unitPriceCents: 15000),
        ],
        createdAt: issueDate,
        updatedAt: issueDate,
      ),
    );
    final finalized2 = await invoiceRepo.finalizeInvoice(draft2.id!);
    expect(finalized2.invoiceNumber, 'RE-2026-0002');
    expect((await companyRepo.getProfile()).nextInvoiceNumber, 3);
  });

  test('Überspringt Kollisionen bei Rechnungsnummern und schützt Kleinunternehmer-Snapshot', () async {
    await companyRepo.saveProfile(
      const CompanyProfile(
        companyName: 'Test Firma',
        nextInvoiceNumber: 1,
        isSmallBusiness: true,
      ),
    );

    final issueDate = DateTime(2026, 12, 19);
    final d1 = await invoiceRepo.createDraft(
      Invoice(
        clientNameSnapshot: 'Kunde 1',
        issueDate: issueDate,
        dueDate: issueDate,
        items: const [
          InvoiceItem(title: 'Leistung', quantity: 1, unitPriceCents: 10000, vatRatePercent: 19),
        ],
        createdAt: issueDate,
        updatedAt: issueDate,
      ),
    );
    final f1 = await invoiceRepo.finalizeInvoice(d1.id!);
    expect(f1.invoiceNumber, 'RE-2026-0001');
    expect(f1.totals.vatTotalCents, 0);

    // Profil auf Zähler 1 zurücksetzen UND Kleinunternehmer ausschalten:
    // Die alte Rechnung bleibt bei 0 € MwSt., und die nächste Rechnung überspringt RE-2026-0001!
    await companyRepo.saveProfile(
      const CompanyProfile(
        companyName: 'Test Firma',
        nextInvoiceNumber: 1,
        isSmallBusiness: false,
        pricesIncludeVat: false,
      ),
    );

    final d2 = await invoiceRepo.createDraft(
      Invoice(
        clientNameSnapshot: 'Kunde 2',
        issueDate: issueDate,
        dueDate: issueDate,
        items: const [
          InvoiceItem(title: 'Leistung', quantity: 1, unitPriceCents: 10000, vatRatePercent: 19),
        ],
        createdAt: issueDate,
        updatedAt: issueDate,
      ),
    );
    final f2 = await invoiceRepo.finalizeInvoice(d2.id!);
    expect(f2.invoiceNumber, 'RE-2026-0002');
    expect(f2.totals.vatTotalCents, 1900);
    expect((await invoiceRepo.getById(f1.id!))!.totals.vatTotalCents, 0);
  });

  test('Entwurf ohne Positionen lässt sich nicht finalisieren', () async {
    final now = DateTime(2026, 12, 19);
    final emptyDraft = await invoiceRepo.createDraft(
      Invoice(
        clientNameSnapshot: 'Leer GmbH',
        issueDate: now,
        dueDate: now,
        items: const [],
        createdAt: now,
        updatedAt: now,
      ),
    );

    await expectLater(
      invoiceRepo.finalizeInvoice(emptyDraft.id!),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('Stornierung erstellt automatisch Gutschrift mit negierten Beträgen und eigener GS-Nummer',
      () async {
    await companyRepo.saveProfile(
      const CompanyProfile(
        companyName: 'Test Studio',
        invoiceNumberPrefix: 'RE-',
        includeYearInNumber: true,
        nextInvoiceNumber: 1,
        isSmallBusiness: false,
        pricesIncludeVat: true,
      ),
    );

    final issueDate = DateTime(2026, 12, 20);
    final cancelDate = DateTime(2026, 12, 28);
    final draft = await invoiceRepo.createDraft(
      Invoice(
        clientNameSnapshot: 'Familie Weber',
        clientSalutationSnapshot: 'Sehr geehrte Frau Weber',
        issueDate: issueDate,
        dueDate: issueDate.add(const Duration(days: 14)),
        items: const [
          InvoiceItem(
            title: 'Unterricht',
            quantity: 4,
            unit: 'Stunden',
            unitPriceCents: 2975, // 4 * 29,75 € = 119,00 € Brutto
            vatRatePercent: 19,
          ),
        ],
        createdAt: issueDate,
        updatedAt: issueDate,
      ),
    );
    final finalized = await invoiceRepo.finalizeInvoice(draft.id!);
    expect(finalized.invoiceNumber, 'RE-2026-0001');
    expect(finalized.pricesIncludeVatSnapshot, isTrue);
    expect(finalized.totals.grossTotalCents, 11900);
    expect(finalized.totals.netTotalCents, 10000);
    expect(finalized.totals.vatTotalCents, 1900);

    final result = await invoiceRepo.cancelInvoiceWithCreditNote(
      finalized.id!,
      cancelledAt: cancelDate,
    );

    expect(result.cancelledInvoice.status, InvoiceStatus.cancelled);
    expect(result.cancelledInvoice.invoiceNumber, 'RE-2026-0001');

    final credit = result.creditNote;
    expect(credit.isCreditNote, isTrue);
    expect(credit.invoiceNumber, 'GS-2026-0001');
    expect(credit.referenceInvoiceId, finalized.id);
    expect(credit.referenceInvoiceNumber, 'RE-2026-0001');
    expect(credit.status, InvoiceStatus.finalized);
    expect(credit.isLocked, isTrue);
    expect(credit.pricesIncludeVatSnapshot, isTrue);
    expect(credit.items.single.unitPriceCents, -2975);
    expect(credit.totals.grossTotalCents, -11900);
    expect(credit.totals.netTotalCents, -10000);
    expect(credit.totals.vatTotalCents, -1900);

    // Der reguläre Rechnungszähler (RE-) bleibt unberührt auf 2.
    expect((await companyRepo.getProfile()).nextInvoiceNumber, 2);

    // Verknüpfung ist abrufbar.
    final found = await invoiceRepo.findCreditNoteForInvoice(finalized.id!);
    expect(found?.id, credit.id);

    // Erneuter Aufruf erzeugt kein Duplikat.
    final second = await invoiceRepo.cancelInvoiceWithCreditNote(finalized.id!);
    expect(second.creditNote.id, credit.id);

    // Eine Gutschrift darf nicht erneut storniert werden.
    await expectLater(
      invoiceRepo.cancelInvoiceWithCreditNote(credit.id!),
      throwsA(isA<InvoiceLockedException>()),
    );
    await expectLater(
      invoiceRepo.updateStatus(credit.id!, InvoiceStatus.cancelled),
      throwsA(isA<InvoiceLockedException>()),
    );
  });

  test('deleteInvoice löscht Entwurf, finalisierte Rechnung & Gutschrift inkl. PDF und entkoppelt Referenz',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('delete_inv_test_');
    try {
      await companyRepo.saveProfile(
        const CompanyProfile(
          companyName: 'Test Studio',
          invoiceNumberPrefix: 'RE-',
          includeYearInNumber: true,
          nextInvoiceNumber: 1,
          isSmallBusiness: false,
        ),
      );

      final now = DateTime(2026, 12, 29);

      // 1. Entwurf löschen
      final draftOnly = await invoiceRepo.createDraft(
        Invoice(
          clientNameSnapshot: 'Muster Entwurf',
          issueDate: now,
          dueDate: now,
          items: const [
            InvoiceItem(title: 'Test', quantity: 1, unitPriceCents: 1000),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );
      await invoiceRepo.deleteInvoice(draftOnly.id!);
      expect(await invoiceRepo.getById(draftOnly.id!), isNull);

      // 2. Finalisierte Rechnung + verknüpfte Gutschrift anlegen
      final invDraft = await invoiceRepo.createDraft(
        Invoice(
          clientNameSnapshot: 'Musterkunde',
          issueDate: now,
          dueDate: now,
          items: const [
            InvoiceItem(title: 'Beratung', quantity: 1, unitPriceCents: 5000),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );
      final finalized = await invoiceRepo.finalizeInvoice(invDraft.id!);
      final invPdf = File('${tempDir.path}/inv.pdf');
      await invPdf.writeAsBytes([1, 2, 3]);
      await invoiceRepo.setPdfPath(finalized.id!, invPdf.path);

      final cancelled = await invoiceRepo.cancelInvoiceWithCreditNote(
        finalized.id!,
        cancelledAt: now,
      );
      final creditPdf = File('${tempDir.path}/credit.pdf');
      await creditPdf.writeAsBytes([4, 5, 6]);
      await invoiceRepo.setPdfPath(cancelled.creditNote.id!, creditPdf.path);

      // Finalisierte Rechnung löschen: PDF wird gelöscht, Gutschrift bleibt mit null-Referenz erhalten.
      await invoiceRepo.deleteInvoice(finalized.id!);
      expect(await invoiceRepo.getById(finalized.id!), isNull);
      expect(await invPdf.exists(), isFalse);

      final remainingCredit = await invoiceRepo.getById(cancelled.creditNote.id!);
      expect(remainingCredit, isNotNull);
      expect(remainingCredit!.referenceInvoiceId, isNull);
      expect(remainingCredit.referenceInvoiceNumber, finalized.invoiceNumber);

      // 3. Gutschrift inkl. PDF löschen
      await invoiceRepo.deleteInvoice(cancelled.creditNote.id!);
      expect(await invoiceRepo.getById(cancelled.creditNote.id!), isNull);
      expect(await creditPdf.exists(), isFalse);
    } finally {
      await tempDir.delete(recursive: true);
    }
  });

  test('DB-Migration von v8 auf v9 aktiviert showGiroCode automatisch',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('db_mig_v9_');
    final dbPath = '${tempDir.path}/legacy_v8.db';

    try {
      final legacyDb = await databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 8,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE company_profile (
                id INTEGER PRIMARY KEY CHECK (id = 1),
                company_name TEXT NOT NULL,
                owner_name TEXT NOT NULL DEFAULT '',
                street TEXT NOT NULL DEFAULT '',
                postal_code TEXT NOT NULL DEFAULT '',
                city TEXT NOT NULL DEFAULT '',
                country TEXT NOT NULL DEFAULT 'Deutschland',
                email TEXT NOT NULL DEFAULT '',
                phone TEXT NOT NULL DEFAULT '',
                website TEXT NOT NULL DEFAULT '',
                tax_number TEXT NOT NULL DEFAULT '',
                vat_id TEXT NOT NULL DEFAULT '',
                iban TEXT NOT NULL DEFAULT '',
                bic TEXT NOT NULL DEFAULT '',
                bank_name TEXT NOT NULL DEFAULT '',
                bank_account_holder TEXT NOT NULL DEFAULT '',
                logo_path TEXT,
                is_small_business INTEGER NOT NULL DEFAULT 0,
                small_business_notice TEXT NOT NULL DEFAULT '',
                default_vat_rate_percent INTEGER NOT NULL DEFAULT 19,
                prices_include_vat INTEGER NOT NULL DEFAULT 1,
                invoice_number_prefix TEXT NOT NULL DEFAULT 'RE-',
                include_year_in_number INTEGER NOT NULL DEFAULT 1,
                next_invoice_number INTEGER NOT NULL DEFAULT 1,
                invoice_number_padding INTEGER NOT NULL DEFAULT 4,
                default_payment_days INTEGER NOT NULL DEFAULT 14,
                default_intro_text TEXT NOT NULL DEFAULT '',
                footer_note TEXT NOT NULL DEFAULT '',
                closing_greeting TEXT NOT NULL DEFAULT '',
                signature_name TEXT NOT NULL DEFAULT '',
                machine_generated_notice TEXT NOT NULL DEFAULT '',
                pdf_design_enabled INTEGER NOT NULL DEFAULT 1,
                pdf_font_family TEXT NOT NULL DEFAULT 'rubik',
                pdf_text_color_hex TEXT NOT NULL DEFAULT '#646464',
                pdf_footer_primary_color_hex TEXT NOT NULL DEFAULT '#FF7814',
                pdf_footer_secondary_color_hex TEXT NOT NULL DEFAULT '#5E60FF'
              )
            ''');
            await db.insert('company_profile', {
              'id': 1,
              'company_name': 'Bestandsfirma GmbH',
              'iban': 'DE89370400440532013000',
            });
          },
        ),
      );
      await legacyDb.close();

      final migratedDb = AppDatabase(
        factory: databaseFactoryFfi,
        customPath: dbPath,
      );
      try {
        final profile = await CompanyRepository(migratedDb).getProfile();
        expect(profile.companyName, 'Bestandsfirma GmbH');
        expect(profile.iban, 'DE89370400440532013000');
        expect(profile.showGiroCode, isTrue);
        expect(profile.showCompanyNameInHeader, isFalse);
        expect(profile.pdfFooterPrimaryColorHex, '#646464');
        expect(profile.pdfFooterSecondaryColorHex, '#646464');
      } finally {
        await migratedDb.close();
      }
    } finally {
      await tempDir.delete(recursive: true);
    }
  });

  test('DB-Migration von v9 auf v10 setzt alte bunte Fußzeilen zurück und erhält individuelle Farben',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('flinkrechnung_v9_');
    final dbPath = '${tempDir.path}/legacy_v9.db';
    try {
      final legacyDb = await databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 9,
          onCreate: (db, _) async {
            await db.execute('''
              CREATE TABLE company_profile (
                id INTEGER PRIMARY KEY CHECK (id = 1),
                company_name TEXT NOT NULL,
                owner_name TEXT NOT NULL DEFAULT '',
                street TEXT NOT NULL DEFAULT '',
                postal_code TEXT NOT NULL DEFAULT '',
                city TEXT NOT NULL DEFAULT '',
                country TEXT NOT NULL DEFAULT 'Deutschland',
                email TEXT NOT NULL DEFAULT '',
                phone TEXT NOT NULL DEFAULT '',
                website TEXT NOT NULL DEFAULT '',
                tax_number TEXT NOT NULL DEFAULT '',
                vat_id TEXT NOT NULL DEFAULT '',
                iban TEXT NOT NULL DEFAULT '',
                bic TEXT NOT NULL DEFAULT '',
                bank_name TEXT NOT NULL DEFAULT '',
                bank_account_holder TEXT NOT NULL DEFAULT '',
                logo_path TEXT,
                is_small_business INTEGER NOT NULL DEFAULT 0,
                small_business_notice TEXT NOT NULL DEFAULT '',
                default_vat_rate_percent INTEGER NOT NULL DEFAULT 19,
                prices_include_vat INTEGER NOT NULL DEFAULT 1,
                invoice_number_prefix TEXT NOT NULL DEFAULT 'RE-',
                include_year_in_number INTEGER NOT NULL DEFAULT 1,
                next_invoice_number INTEGER NOT NULL DEFAULT 1,
                invoice_number_padding INTEGER NOT NULL DEFAULT 4,
                default_payment_days INTEGER NOT NULL DEFAULT 14,
                default_intro_text TEXT NOT NULL DEFAULT '',
                footer_note TEXT NOT NULL DEFAULT '',
                closing_greeting TEXT NOT NULL DEFAULT '',
                signature_name TEXT NOT NULL DEFAULT '',
                machine_generated_notice TEXT NOT NULL DEFAULT '',
                pdf_design_enabled INTEGER NOT NULL DEFAULT 1,
                pdf_font_family TEXT NOT NULL DEFAULT 'rubik',
                pdf_text_color_hex TEXT NOT NULL DEFAULT '#1E3A5F',
                pdf_footer_primary_color_hex TEXT NOT NULL DEFAULT '#FF7814',
                pdf_footer_secondary_color_hex TEXT NOT NULL DEFAULT '#5E60FF',
                show_giro_code INTEGER NOT NULL DEFAULT 1
              )
            ''');
            await db.insert('company_profile', {
              'id': 1,
              'company_name': 'Farbtest GmbH',
              'pdf_text_color_hex': '#1E3A5F',
              'pdf_footer_primary_color_hex': '#FF7814',
              'pdf_footer_secondary_color_hex': '#5E60FF',
            });
          },
        ),
      );
      await legacyDb.close();

      final migratedDb = AppDatabase(
        factory: databaseFactoryFfi,
        customPath: dbPath,
      );
      try {
        final repo = CompanyRepository(migratedDb);
        final profile = await repo.getProfile();
        expect(profile.pdfFooterPrimaryColorHex, '#1E3A5F');
        expect(profile.pdfFooterSecondaryColorHex, '#1E3A5F');
        expect(profile.showCompanyNameInHeader, isFalse);

        await repo.saveProfile(
          profile.copyWith(
            showCompanyNameInHeader: true,
            pdfFooterPrimaryColorHex: '#0F766E',
          ),
        );
        final updated = await repo.getProfile();
        expect(updated.showCompanyNameInHeader, isTrue);
        expect(updated.pdfFooterPrimaryColorHex, '#0F766E');
      } finally {
        await migratedDb.close();
      }
    } finally {
      await tempDir.delete(recursive: true);
    }
  });
}
