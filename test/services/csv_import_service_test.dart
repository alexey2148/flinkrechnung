import 'package:flutter_test/flutter_test.dart';
import 'package:flinkrechnung/data/database/app_database.dart';
import 'package:flinkrechnung/data/models/company_profile.dart';
import 'package:flinkrechnung/data/models/invoice.dart';
import 'package:flinkrechnung/data/repositories/client_repository.dart';
import 'package:flinkrechnung/data/repositories/company_repository.dart';
import 'package:flinkrechnung/data/repositories/invoice_repository.dart';
import 'package:flinkrechnung/services/csv_import_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  const csvService = CsvImportService();

  test('parst deutsche Semikolon-CSV mit Serienbrief-Platzhaltern korrekt', () {
    const profile = CompanyProfile(
      companyName: 'FlinkRechnung Musterstudio',
      isSmallBusiness: true,
    );

    const rawCsv = '''
%kd_name%;%kd_street%;%kd_plz_city%;%first_line%;%hours%;%invoice_amount%;%date_line_1%;%date_line_2%;%date%;%payment_date%
Familie Weber;Bahnhofstraße 14;12345 Musterstadt;Sehr geehrte Frau Weber;6;210,00 €;03.12., 10.12.;17.12.2026;19.12.2026;02.01.2027
Familie Becker;Rosenweg 8;86150 Augsburg;Sehr geehrter Herr Becker;3;100,00;05.12.;;19.12.2026;02.01.2027
;Ohne Name;86150 Augsburg;Hallo;2;70,00;;;;
''';

    final result = csvService.parseCsv(rawCsv, profile: profile);

    expect(result.rows, hasLength(2));
    expect(result.warnings, hasLength(1));

    final row1 = result.rows[0];
    expect(row1.clientName, 'Familie Weber');
    expect(row1.salutation, 'Sehr geehrte Frau Weber');
    expect(row1.quantity, 6.0);
    expect(row1.unitPriceCents, 3500);
    expect(row1.netCents, 21000);
    expect(row1.itemDescription, '03.12., 10.12.\n17.12.2026');
    expect(row1.issueDate, DateTime(2026, 12, 19));
    expect(row1.dueDate, DateTime(2027, 1, 2));

    // Nicht glatt durch 3 teilbarer Gesamtbetrag (100,00 €) bleibt exakt bei 10000 Cent.
    final row2 = result.rows[1];
    expect(row2.netCents, 10000);
  });

  test('importRows legt Kunden ohne Duplikate an und finalisiert Rechnungen', () async {
    final db = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    await db.database;

    try {
      final companyRepo = CompanyRepository(db);
      final clientRepo = ClientRepository(db);
      final invoiceRepo = InvoiceRepository(db);

      final profile = await companyRepo.saveProfile(
        const CompanyProfile(
          companyName: 'FlinkRechnung Musterstudio',
          isSmallBusiness: true,
          nextInvoiceNumber: 10,
        ),
      );

      const rawCsv = '''
kd_name;kd_street;kd_plz_city;first_line;hours;invoice_amount;date_line_1
Familie Weber;Bahnhofstr. 1;12345 Musterstadt;Sehr geehrte Frau Weber;2;70,00;01.12.
Familie Weber;Bahnhofstr. 1;12345 Musterstadt;Sehr geehrte Frau Weber;4;140,00;08.12.
''';

      final parsed = csvService.parseCsv(rawCsv, profile: profile);
      final created = await csvService.importRows(
        rows: parsed.rows,
        profile: profile,
        clientRepository: clientRepo,
        invoiceRepository: invoiceRepo,
        finalizeImmediately: true,
      );

      final year = DateTime.now().year;
      expect(created, hasLength(2));
      expect(created[0].invoiceNumber, 'RE-$year-0010');
      expect(created[1].invoiceNumber, 'RE-$year-0011');
      expect(created[0].status, InvoiceStatus.finalized);

      final clients = await clientRepo.listClients();
      expect(clients, hasLength(1));
      expect(clients.single.postalCode, '12345');
      expect(clients.single.city, 'Musterstadt');
    } finally {
      await db.close();
    }
  });
}
