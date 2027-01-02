import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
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
import 'package:flinkrechnung/data/repositories/settings_repository.dart';
import 'package:flinkrechnung/data/repositories/template_repository.dart';
import 'package:flinkrechnung/services/backup_crypto_service.dart';
import 'package:flinkrechnung/services/backup_service.dart';
import 'package:flinkrechnung/services/pdf_invoice_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  const backupService = BackupService();
  const pdfService = PdfInvoiceService();

  test('ZIP-Backup exportiert Daten, CSV & PDFs und stellt komplett wieder her',
      () async {
    final fontSet = await PdfFontSet.loadFromDirectory('assets/fonts');
    final tempRoot = await Directory.systemTemp.createTemp('backup_test_');
    final pdfDirA = Directory('${tempRoot.path}/pdfs_a');
    final pdfDirB = Directory('${tempRoot.path}/pdfs_b');
    final backupDir = Directory('${tempRoot.path}/backups');

    final dbA = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final dbB = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );

    try {
      await dbA.database;
      final companyA = CompanyRepository(dbA);
      final clientA = ClientRepository(dbA);
      final templateA = TemplateRepository(dbA);
      final invoiceA = InvoiceRepository(dbA);
      final settingsA = SettingsRepository(dbA);

      final profile = await companyA.saveProfile(
        const CompanyProfile(
          companyName: 'FlinkRechnung Musterstudio',
          ownerName: 'Max Mustermann',
          city: 'Musterstadt',
          iban: 'DE89370400440532013000',
          isSmallBusiness: true,
          nextInvoiceNumber: 1,
        ),
      );

      final now = DateTime(2026, 12, 19);
      final client = await clientA.insert(
        Client(
          name: 'Familie Weber',
          salutation: 'Sehr geehrte Frau Weber',
          street: 'Bahnhofstr. 14',
          postalCode: '86343',
          city: 'Musterstadt',
          createdAt: now,
          updatedAt: now,
        ),
      );

      await templateA.insert(
        const ServiceTemplate(
          title: 'Mathematik',
          unit: 'Stunden',
          unitPriceCents: 3500,
        ),
      );

      final draft = await invoiceA.createDraft(
        Invoice(
          clientId: client.id,
          clientNameSnapshot: client.name,
          clientSalutationSnapshot: client.salutation,
          clientAddressSnapshot: 'Bahnhofstr. 14\n12345 Musterstadt',
          issueDate: now,
          dueDate: now.add(const Duration(days: 14)),
          items: const [
            InvoiceItem(
              title: 'Unterricht im Fach Mathematik',
              quantity: 4,
              unit: 'Stunden',
              unitPriceCents: 3500,
              vatRatePercent: 0,
            ),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );

      final finalized = await invoiceA.finalizeInvoice(draft.id!);
      final pdfFile = await pdfService.saveInvoicePdf(
        invoice: finalized,
        profile: profile,
        targetDirectory: pdfDirA,
        fonts: fontSet,
      );
      await invoiceA.setPdfPath(finalized.id!, pdfFile.path);

      // Finalisierung hat den Erinnerungszähler erhöht.
      expect((await settingsA.getSettings()).finalizedSinceBackup, 1);

      final exportResult = await backupService.exportBackupToFile(
        companyRepository: companyA,
        clientRepository: clientA,
        templateRepository: templateA,
        invoiceRepository: invoiceA,
        settingsRepository: settingsA,
        targetDirectory: backupDir,
        createdAt: now,
      );

      expect(await exportResult.file.exists(), isTrue);
      expect(exportResult.preview.invoiceCount, 1);
      expect(exportResult.preview.pdfCount, 1);
      expect((await settingsA.getSettings()).finalizedSinceBackup, 0);
      expect((await settingsA.getSettings()).lastBackupAt, isNotNull);

      // Jetzt auf einer frischen DB (dbB) wiederherstellen.
      await dbB.database;
      final settingsB = SettingsRepository(dbB);
      final zipBytes = await exportResult.file.readAsBytes();

      final preview = backupService.inspectBackupZip(zipBytes);
      expect(preview.companyName, 'FlinkRechnung Musterstudio');
      expect(preview.clientCount, 1);
      expect(preview.templateCount, 1);
      expect(preview.invoiceCount, 1);
      expect(preview.pdfCount, 1);

      await backupService.restoreFromZipBytes(
        zipBytes: zipBytes,
        appDatabase: dbB,
        settingsRepository: settingsB,
        pdfTargetDirectory: pdfDirB,
        assetsTargetDirectory: Directory('${tempRoot.path}/assets_b'),
      );

      final restoredProfile = await CompanyRepository(dbB).getProfile();
      final restoredClients = await ClientRepository(dbB).listClients();
      final restoredTemplates = await TemplateRepository(dbB).listTemplates();
      final restoredInvoices = await InvoiceRepository(dbB).listInvoices();

      expect(restoredProfile.companyName, 'FlinkRechnung Musterstudio');
      expect(restoredProfile.nextInvoiceNumber, 2);
      expect(restoredClients.single.name, 'Familie Weber');
      expect(restoredTemplates.single.title, 'Mathematik');
      expect(restoredInvoices.single.invoiceNumber, 'RE-2026-0001');
      expect(restoredInvoices.single.totals.grossTotalCents, 14000);
      expect(restoredInvoices.single.pdfPath, startsWith(pdfDirB.path));
      expect(await File(restoredInvoices.single.pdfPath!).exists(), isTrue);
    } finally {
      await dbA.close();
      await dbB.close();
      await tempRoot.delete(recursive: true);
    }
  });

  test('Prüfsummenfehler bei manipuliertem ZIP-Backup wird sicher abgefangen',
      () async {
    final db = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    await db.database;

    try {
      final created = await backupService.createBackupZipBytes(
        companyRepository: CompanyRepository(db),
        clientRepository: ClientRepository(db),
        templateRepository: TemplateRepository(db),
        invoiceRepository: InvoiceRepository(db),
      );

      // JSON im Archiv manipulieren ohne SHA-256 im Manifest anzupassen.
      final archive = ZipDecoder().decodeBytes(created.bytes);
      final tampered = Archive();
      for (final file in archive) {
        if (file.name == 'flinkrechnung_data.json') {
          final bytes = utf8.encode('{"tampered": true}');
          tampered.addFile(ArchiveFile(file.name, bytes.length, bytes));
        } else {
          tampered.addFile(file);
        }
      }
      final tamperedBytes = Uint8List.fromList(ZipEncoder().encode(tampered));

      expect(
        () => backupService.inspectBackupZip(tamperedBytes),
        throwsA(isA<BackupValidationException>()),
      );
    } finally {
      await db.close();
    }
  });

  test('Backup-Erinnerung greift ab Schwellenwert nach Finalisierungen', () async {
    final db = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    await db.database;

    try {
      final invoiceRepo = InvoiceRepository(db);
      final settingsRepo = SettingsRepository(db);
      await settingsRepo.setBackupReminderThreshold(2);

      final now = DateTime(2026, 12, 19);
      for (var i = 0; i < 2; i++) {
        final d = await invoiceRepo.createDraft(
          Invoice(
            clientNameSnapshot: 'Kunde $i',
            issueDate: now,
            dueDate: now,
            items: const [
              InvoiceItem(title: 'Test', quantity: 1, unitPriceCents: 5000),
            ],
            createdAt: now,
            updatedAt: now,
          ),
        );
        await invoiceRepo.finalizeInvoice(d.id!);
      }

      final settings = await settingsRepo.getSettings();
      expect(settings.finalizedSinceBackup, 2);
      expect(settings.shouldRemindBackup, isTrue);

      await settingsRepo.recordBackupCompleted();
      final afterBackup = await settingsRepo.getSettings();
      expect(afterBackup.finalizedSinceBackup, 0);
      expect(afterBackup.shouldRemindBackup, isFalse);
    } finally {
      await db.close();
    }
  });

  test('Dateinamen-Helper und createAllPdfsZipBytes arbeiten korrekt', () async {
    final ts = DateTime(2026, 12, 5, 9, 7);
    expect(
      BackupService.buildBackupFileName(ts),
      'FlinkRechnung_Backup_2026-12-05_0907.zip',
    );
    expect(
      BackupService.buildBackupFileName(ts, encrypted: true),
      'FlinkRechnung_Backup_2026-12-05_0907_enc.zip',
    );
    expect(
      BackupService.buildPdfsZipFileName(ts),
      'Rechnungen_PDFs_2026-12-05.zip',
    );

    final emptyResult = await backupService.createAllPdfsZipBytes(invoices: []);
    expect(emptyResult, isNull);

    final tempDir = await Directory.systemTemp.createTemp('pdfs_zip_test_');
    try {
      final pdfFile = File('${tempDir.path}/RE-2026-0001.pdf');
      await pdfFile.writeAsBytes([0x25, 0x50, 0x44, 0x46]);

      final bytes = await backupService.createAllPdfsZipBytes(
        invoices: [
          Invoice(
            clientNameSnapshot: 'Testkunde',
            issueDate: ts,
            dueDate: ts,
            pdfPath: pdfFile.path,
            createdAt: ts,
            updatedAt: ts,
          ),
        ],
      );
      expect(bytes, isNotNull);
      final archive = ZipDecoder().decodeBytes(bytes!);
      expect(archive.findFile('RE-2026-0001.pdf'), isNotNull);
    } finally {
      await tempDir.delete(recursive: true);
    }
  });

  test('AES-256-GCM verschlüsseltes Backup schützt Klartext und erkennt falsches Passwort',
      () async {
    final tempRoot = await Directory.systemTemp.createTemp('enc_backup_test_');
    final dbA = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    final dbB = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );

    try {
      await dbA.database;
      await CompanyRepository(dbA).saveProfile(
        const CompanyProfile(
          companyName: 'FlinkRechnung Musterstudio',
          ownerName: 'Max Mustermann',
        ),
      );
      final now = DateTime(2026, 12, 27, 22, 30);
      await ClientRepository(dbA).insert(
        Client(
          name: 'Geheimkunde Müller',
          salutation: 'Sehr geehrter Herr Müller',
          createdAt: now,
          updatedAt: now,
        ),
      );

      final exported = await backupService.exportBackupToFile(
        companyRepository: CompanyRepository(dbA),
        clientRepository: ClientRepository(dbA),
        templateRepository: TemplateRepository(dbA),
        invoiceRepository: InvoiceRepository(dbA),
        settingsRepository: SettingsRepository(dbA),
        password: 'SuperSicher#2026',
        encryptionIterations: 10000,
        targetDirectory: tempRoot,
        createdAt: now,
      );

      expect(exported.file.path, endsWith('_enc.zip'));
      final encBytes = await exported.file.readAsBytes();
      expect(backupService.isEncryptedBackup(encBytes), isTrue);

      // Im äußeren Archiv dürfen weder Daten-JSON noch CSV oder Klartextnamen liegen.
      final outer = ZipDecoder().decodeBytes(encBytes);
      expect(outer.findFile('manifest.json'), isNotNull);
      expect(outer.findFile('payload.enc'), isNotNull);
      expect(outer.findFile('flinkrechnung_data.json'), isNull);
      expect(outer.findFile('rechnungen.csv'), isNull);
      final rawText = latin1.decode(encBytes);
      expect(rawText.contains('Geheimkunde'), isFalse);
      expect(rawText.contains('FlinkRechnung Musterstudio'), isFalse);

      // Falsches Passwort wird sauber abgewiesen.
      await expectLater(
        () => backupService.decryptBackupZip(
          zipBytes: encBytes,
          password: 'FalschesPasswort',
        ),
        throwsA(isA<BackupWrongPasswordException>()),
      );

      // Manipulierter Ciphertext wird durch GCM-Auth-Tag abgefangen.
      final tamperedOuter = Archive();
      for (final file in outer) {
        if (file.name == 'payload.enc') {
          final bytes = List<int>.from(file.content as List<int>);
          bytes[0] ^= 0xFF;
          tamperedOuter.addFile(ArchiveFile(file.name, bytes.length, bytes));
        } else {
          tamperedOuter.addFile(file);
        }
      }
      final tamperedBytes = Uint8List.fromList(ZipEncoder().encode(tamperedOuter));
      await expectLater(
        () => backupService.decryptBackupZip(
          zipBytes: tamperedBytes,
          password: 'SuperSicher#2026',
        ),
        throwsA(isA<BackupWrongPasswordException>()),
      );

      // Korrektes Passwort stellt komplett wieder her.
      final decrypted = await backupService.decryptBackupZip(
        zipBytes: encBytes,
        password: 'SuperSicher#2026',
      );
      expect(backupService.isEncryptedBackup(decrypted), isFalse);

      await dbB.database;
      await backupService.restoreFromZipBytes(
        zipBytes: decrypted,
        appDatabase: dbB,
        settingsRepository: SettingsRepository(dbB),
        pdfTargetDirectory: Directory('${tempRoot.path}/pdfs'),
        assetsTargetDirectory: Directory('${tempRoot.path}/assets'),
      );

      final restoredClients = await ClientRepository(dbB).listClients();
      expect(restoredClients.single.name, 'Geheimkunde Müller');
    } finally {
      await dbA.close();
      await dbB.close();
      await tempRoot.delete(recursive: true);
    }
  });

  test('CSV-Export schützt vor Formula Injection und erhält negative Gutschriften',
      () async {
    expect(BackupService.sanitizeCsvCell('=1+1'), "'=1+1");
    expect(BackupService.sanitizeCsvCell('+cmd'), "'+cmd");
    expect(BackupService.sanitizeCsvCell('-2+3'), "'-2+3");
    expect(BackupService.sanitizeCsvCell('@SUM(A1)'), "'@SUM(A1)");
    expect(BackupService.sanitizeCsvCell('  =cmd'), "'  =cmd");
    expect(BackupService.sanitizeCsvCell('\t=cmd'), "'\t=cmd");
    expect(BackupService.sanitizeCsvCell('Familie Weber'), 'Familie Weber');
    expect(BackupService.sanitizeCsvCell(''), '');

    final db = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    await db.database;

    try {
      final invoiceRepo = InvoiceRepository(db);
      final now = DateTime(2026, 12, 29);
      final normalDraft = await invoiceRepo.createDraft(
        Invoice(
          clientNameSnapshot: 'Familie Weber',
          issueDate: now,
          dueDate: now,
          items: const [
            InvoiceItem(title: 'Leistung', quantity: 1, unitPriceCents: 3500),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );
      final finalized = await invoiceRepo.finalizeInvoice(normalDraft.id!);
      await invoiceRepo.cancelInvoiceWithCreditNote(finalized.id!);

      final injectedDraft = await invoiceRepo.createDraft(
        Invoice(
          clientNameSnapshot: '=HYPERLINK("https://evil.example")',
          issueDate: now,
          dueDate: now,
          items: const [
            InvoiceItem(title: 'Test', quantity: 1, unitPriceCents: 1000),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );
      await invoiceRepo.finalizeInvoice(injectedDraft.id!);

      final created = await backupService.createBackupZipBytes(
        companyRepository: CompanyRepository(db),
        clientRepository: ClientRepository(db),
        templateRepository: TemplateRepository(db),
        invoiceRepository: invoiceRepo,
        createdAt: now,
      );

      final archive = ZipDecoder().decodeBytes(created.bytes);
      final csvFile = archive.findFile('rechnungen.csv')!;
      final csvText = utf8.decode(csvFile.content as List<int>);

      expect(csvText.contains("'=HYPERLINK"), isTrue);
      expect(csvText.contains('Familie Weber'), isTrue);
      expect(csvText.contains('-35,00 €'), isTrue);
    } finally {
      await db.close();
    }
  });

  test('ZIP-Größenlimits blockieren zu große oder übergroß entpackte Archive',
      () async {
    final db = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    await db.database;

    try {
      final created = await backupService.createBackupZipBytes(
        companyRepository: CompanyRepository(db),
        clientRepository: ClientRepository(db),
        templateRepository: TemplateRepository(db),
        invoiceRepository: InvoiceRepository(db),
      );

      const tinyCompressedLimit = BackupService(maxCompressedBytes: 10);
      expect(
        () => tinyCompressedLimit.inspectBackupZip(created.bytes),
        throwsA(isA<BackupValidationException>()),
      );

      const tinyUncompressedLimit = BackupService(maxUncompressedBytes: 10);
      expect(
        () => tinyUncompressedLimit.inspectBackupZip(created.bytes),
        throwsA(isA<BackupValidationException>()),
      );

      const tinyEntryLimit = BackupService(maxEntries: 1);
      expect(
        () => tinyEntryLimit.inspectBackupZip(created.bytes),
        throwsA(isA<BackupValidationException>()),
      );

      const tinyCryptoLimit = BackupCryptoService(maxCompressedBytes: 10);
      expect(tinyCryptoLimit.isEncryptedArchive(created.bytes), isFalse);
      await expectLater(
        () => tinyCryptoLimit.decryptZip(
          encryptedZipBytes: created.bytes,
          password: 'password123',
        ),
        throwsA(isA<BackupWrongPasswordException>()),
      );
    } finally {
      await db.close();
    }
  });

  test('PBKDF2 läuft im Isolate mit 210k Iterationen, ist abwärtskompatibel und blockiert zu niedrige Iterationen',
      () async {
    const crypto = BackupCryptoService();
    expect(BackupCryptoService.defaultIterations, 210000);

    final samplePlain = Uint8List.fromList(utf8.encode('hello-backup-payload'));

    // Standardwert (210.000 Iterationen)
    final encryptedDefault = await crypto.encryptZip(
      plainZipBytes: samplePlain,
      password: 'StrongPassword#2026',
    );
    final decryptedDefault = await crypto.decryptZip(
      encryptedZipBytes: encryptedDefault,
      password: 'StrongPassword#2026',
    );
    expect(decryptedDefault, samplePlain);

    // Älteres Archiv mit 100.000 Iterationen bleibt lesbar.
    final encryptedLegacy = await crypto.encryptZip(
      plainZipBytes: samplePlain,
      password: 'StrongPassword#2026',
      iterations: 100000,
    );
    final decryptedLegacy = await crypto.decryptZip(
      encryptedZipBytes: encryptedLegacy,
      password: 'StrongPassword#2026',
    );
    expect(decryptedLegacy, samplePlain);

    // Zu niedrige Iterationen (< 10.000) werden beim Entschlüsseln abgelehnt.
    final weakEncrypted = await crypto.encryptZip(
      plainZipBytes: samplePlain,
      password: 'StrongPassword#2026',
      iterations: 500,
    );
    await expectLater(
      () => crypto.decryptZip(
        encryptedZipBytes: weakEncrypted,
        password: 'StrongPassword#2026',
      ),
      throwsA(isA<BackupWrongPasswordException>()),
    );
  });

  test('cleanupLegacyBackupsDirectory entfernt alten backups-Ordner ohne Fehler',
      () async {
    final tempDocs = await Directory.systemTemp.createTemp('legacy_docs_');
    try {
      final legacyDir = Directory('${tempDocs.path}/backups');
      await legacyDir.create(recursive: true);
      final staleFile = File('${legacyDir.path}/old_backup.zip');
      await staleFile.writeAsBytes([1, 2, 3]);
      expect(await legacyDir.exists(), isTrue);

      await backupService.cleanupLegacyBackupsDirectory(
        documentsDirectory: tempDocs,
      );
      expect(await legacyDir.exists(), isFalse);

      // Zweiter Aufruf ohne vorhandenen Ordner darf keinen Fehler werfen.
      await backupService.cleanupLegacyBackupsDirectory(
        documentsDirectory: tempDocs,
      );
    } finally {
      await tempDocs.delete(recursive: true);
    }
  });

  test('data-URI-Logo funktioniert in PDF-Erzeugung und ZIP-Backup (Web-Pfad)',
      () async {
    final fonts = await PdfFontSet.loadFromDirectory('assets/fonts');
    // Minimal gültiges 1x1 PNG als data-URI.
    final pngBytes = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
    final logoDataUri = UriData.fromBytes(pngBytes, mimeType: 'image/png').toString();

    final db = AppDatabase(
      factory: databaseFactoryFfiNoIsolate,
      customPath: inMemoryDatabasePath,
    );
    try {
      await db.database;
      final companyRepo = CompanyRepository(db);
      final clientRepo = ClientRepository(db);
      final templateRepo = TemplateRepository(db);
      final invoiceRepo = InvoiceRepository(db);
      final profile = CompanyProfile(
        companyName: 'Web Musterstudio',
        ownerName: 'Alex Beispiel',
        iban: 'DE89370400440532013000',
        logoPath: logoDataUri,
      );
      await companyRepo.saveProfile(profile);

      final now = DateTime(2026, 12, 30, 10, 0);
      final draft = await invoiceRepo.createDraft(
        Invoice(
          clientNameSnapshot: 'Web Kunde GmbH',
          issueDate: now,
          dueDate: now.add(const Duration(days: 14)),
          items: const [
            InvoiceItem(title: 'Web-Leistung', quantity: 1, unitPriceCents: 10000),
          ],
          createdAt: now,
          updatedAt: now,
        ),
      );
      final finalized = await invoiceRepo.finalizeInvoice(draft.id!);

      // PDF mit data-URI-Logo erzeugen.
      final pdfBytes = await pdfService.generateInvoicePdf(
        invoice: finalized,
        profile: profile,
        fonts: fonts,
      );
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');

      // Backup enthält Logo unter assets/logo.png.
      final backup = await backupService.createBackupZipBytes(
        companyRepository: companyRepo,
        clientRepository: clientRepo,
        templateRepository: templateRepo,
        invoiceRepository: invoiceRepo,
        createdAt: now,
      );
      final archive = ZipDecoder().decodeBytes(backup.bytes);
      final logoEntry = archive.findFile('assets/logo.png');
      expect(logoEntry, isNotNull);
      expect(logoEntry!.content, pngBytes);

      // createAllPdfsZipBytes rendert finalisierte PDFs ohne lokale Datei on-the-fly.
      final pdfsZip = await backupService.createAllPdfsZipBytes(
        invoices: [finalized],
        pdfInvoiceService: pdfService,
        profile: profile,
      );
      expect(pdfsZip, isNotNull);
    } finally {
      await db.close();
    }
  });
}
