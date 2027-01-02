import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:csv/csv.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../core/money.dart';
import '../data/database/app_database.dart';
import '../data/models/client.dart';
import '../data/models/company_profile.dart';
import '../data/models/invoice.dart';
import '../data/models/invoice_item.dart';
import '../data/models/service_template.dart';
import '../data/repositories/client_repository.dart';
import '../data/repositories/company_repository.dart';
import '../data/repositories/invoice_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/repositories/template_repository.dart';
import 'backup_crypto_service.dart';
import 'pdf_invoice_service.dart';

/// Thrown for invalid, corrupted, or tampered backup archives.
class BackupValidationException implements Exception {
  BackupValidationException(this.message);

  final String message;

  @override
  String toString() => 'BackupValidationException: $message';
}

/// Preview metadata extracted from a ZIP backup before restoring.
class BackupPreview {
  const BackupPreview({
    required this.createdAt,
    required this.companyName,
    required this.clientCount,
    required this.templateCount,
    required this.invoiceCount,
    required this.pdfCount,
  });

  final DateTime createdAt;
  final String companyName;
  final int clientCount;
  final int templateCount;
  final int invoiceCount;
  final int pdfCount;
}

/// Result of a completed backup export.
class BackupExportResult {
  const BackupExportResult({
    required this.file,
    required this.preview,
  });

  final File file;
  final BackupPreview preview;
}

/// Creates, verifies, and restores cross-platform 1-click ZIP backups (JSON + CSV + PDFs).
class BackupService {
  const BackupService({
    this.cryptoService = const BackupCryptoService(),
    this.maxCompressedBytes = maxCompressedZipBytes,
    this.maxUncompressedBytes = maxUncompressedTotalBytes,
    this.maxEntries = maxArchiveEntries,
  });

  final BackupCryptoService cryptoService;
  final int maxCompressedBytes;
  final int maxUncompressedBytes;
  final int maxEntries;

  static const int backupFormatVersion = 1;
  static const int maxCompressedZipBytes = 100 * 1024 * 1024;
  static const int maxUncompressedTotalBytes = 250 * 1024 * 1024;
  static const int maxArchiveEntries = 5000;
  static const String _appId = 'flinkrechnung';
  static const Set<String> _acceptedAppIds = {'flinkrechnung', 'rechnung_leicht'};
  static const String _manifestEntryName = 'manifest.json';
  static const String _dataEntryName = 'flinkrechnung_data.json';
  static const String _legacyDataEntryName = 'rechnung_leicht_data.json';
  static const String _csvEntryName = 'rechnungen.csv';

  /// Builds a complete ZIP backup archive in memory.
  Future<({Uint8List bytes, BackupPreview preview})> createBackupZipBytes({
    required CompanyRepository companyRepository,
    required ClientRepository clientRepository,
    required TemplateRepository templateRepository,
    required InvoiceRepository invoiceRepository,
    DateTime? createdAt,
  }) async {
    final now = createdAt ?? DateTime.now();
    final profile = await companyRepository.getProfile();
    final clients = await clientRepository.listClients();
    final templates = await templateRepository.listTemplates();
    final invoices = await invoiceRepository.listInvoices();

    final archive = Archive();
    var pdfCount = 0;

    // Include PDF files and assign unique archive entry names.
    final invoiceRecords = <Map<String, Object?>>[];
    final addedPdfNames = <String>{};
    for (final inv in invoices) {
      String? archivedPdfName;
      final pdfPath = inv.pdfPath;
      if (!kIsWeb && pdfPath != null && pdfPath.trim().isNotEmpty) {
        final pdfFile = File(pdfPath);
        if (await pdfFile.exists()) {
          final rawName = p.basename(pdfFile.path);
          final uniqueName = _deduplicateName(rawName, addedPdfNames);
          addedPdfNames.add(uniqueName);
          final bytes = await pdfFile.readAsBytes();
          archive.addFile(ArchiveFile('pdfs/$uniqueName', bytes.length, bytes));
          archivedPdfName = uniqueName;
          pdfCount++;
        }
      }

      invoiceRecords.add({
        'invoice': inv.toMap(),
        'archived_pdf_name': archivedPdfName,
        'items': inv.items.map((item) => item.toMap()).toList(),
      });
    }

    // Back up the optional company logo (file path on native, data URI on web).
    String? archivedLogoName;
    final logoPath = profile.logoPath;
    if (logoPath != null && logoPath.trim().isNotEmpty) {
      if (logoPath.startsWith('data:')) {
        try {
          final uriData = UriData.parse(logoPath);
          final mime = uriData.mimeType.toLowerCase();
          final ext = mime == 'image/jpeg'
              ? '.jpg'
              : (mime == 'image/webp' ? '.webp' : '.png');
          archivedLogoName = 'logo$ext';
          final logoBytes = uriData.contentAsBytes();
          archive.addFile(
            ArchiveFile('assets/$archivedLogoName', logoBytes.length, logoBytes),
          );
        } catch (_) {
          // Ignore malformed data URI so backup export still completes.
        }
      } else if (!kIsWeb) {
        final logoFile = File(logoPath);
        if (await logoFile.exists()) {
          final ext = p.extension(logoFile.path);
          archivedLogoName = 'logo${ext.isEmpty ? '.png' : ext}';
          final logoBytes = await logoFile.readAsBytes();
          archive.addFile(
            ArchiveFile('assets/$archivedLogoName', logoBytes.length, logoBytes),
          );
        }
      }
    }

    final payload = <String, Object?>{
      'format_version': backupFormatVersion,
      'exported_at': now.toIso8601String(),
      'company_profile': profile.toMap(),
      'archived_logo_name': archivedLogoName,
      'clients': clients.map((c) => c.toMap()).toList(),
      'service_templates': templates.map((t) => t.toMap()).toList(),
      'invoices': invoiceRecords,
    };

    final dataJson = const JsonEncoder.withIndent('  ').convert(payload);
    final dataBytes = utf8.encode(dataJson);
    final dataSha256 = sha256.convert(dataBytes).toString();
    archive.addFile(
      ArchiveFile(_dataEntryName, dataBytes.length, dataBytes),
    );

    // Attach a spreadsheet-friendly CSV summary for Excel / accountants.
    final csvBytes = _buildInvoicesCsvBytes(invoices);
    archive.addFile(ArchiveFile(_csvEntryName, csvBytes.length, csvBytes));

    final manifest = <String, Object?>{
      'app': _appId,
      'format_version': backupFormatVersion,
      'created_at': now.toIso8601String(),
      'data_sha256': dataSha256,
      'counts': {
        'clients': clients.length,
        'service_templates': templates.length,
        'invoices': invoices.length,
        'pdfs': pdfCount,
      },
    };
    final manifestBytes =
        utf8.encode(const JsonEncoder.withIndent('  ').convert(manifest));
    archive.addFile(
      ArchiveFile(_manifestEntryName, manifestBytes.length, manifestBytes),
    );

    final encoded = ZipEncoder().encode(archive);
    final preview = BackupPreview(
      createdAt: now,
      companyName: profile.companyName,
      clientCount: clients.length,
      templateCount: templates.length,
      invoiceCount: invoices.length,
      pdfCount: pdfCount,
    );
    return (bytes: Uint8List.fromList(encoded), preview: preview);
  }

  /// Returns true if a backup archive is encrypted with AES-256-GCM.
  bool isEncryptedBackup(Uint8List zipBytes) =>
      cryptoService.isEncryptedArchive(zipBytes);

  /// Decrypts an encrypted backup archive using the provided password.
  Future<Uint8List> decryptBackupZip({
    required Uint8List zipBytes,
    required String password,
  }) {
    return cryptoService.decryptZip(
      encryptedZipBytes: zipBytes,
      password: password,
    );
  }

  static String buildBackupFileName(DateTime at, {bool encrypted = false}) {
    final stamp =
        '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}_'
        '${at.hour.toString().padLeft(2, '0')}${at.minute.toString().padLeft(2, '0')}';
    final suffix = encrypted ? '_enc' : '';
    return 'FlinkRechnung_Backup_$stamp$suffix.zip';
  }

  static String buildPdfsZipFileName(DateTime at) {
    final stamp =
        '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}';
    return 'Rechnungen_PDFs_$stamp.zip';
  }

  /// Exports the ZIP backup to a local file (optionally AES-256 encrypted)
  /// and resets the backup reminder counter.
  Future<BackupExportResult> exportBackupToFile({
    required CompanyRepository companyRepository,
    required ClientRepository clientRepository,
    required TemplateRepository templateRepository,
    required InvoiceRepository invoiceRepository,
    required SettingsRepository settingsRepository,
    String? password,
    int encryptionIterations = BackupCryptoService.defaultIterations,
    Directory? targetDirectory,
    DateTime? createdAt,
  }) async {
    final now = createdAt ?? DateTime.now();
    final created = await createBackupZipBytes(
      companyRepository: companyRepository,
      clientRepository: clientRepository,
      templateRepository: templateRepository,
      invoiceRepository: invoiceRepository,
      createdAt: now,
    );

    final encrypted = password != null && password.isNotEmpty;
    final outBytes = encrypted
        ? await cryptoService.encryptZip(
            plainZipBytes: created.bytes,
            password: password,
            createdAt: now,
            iterations: encryptionIterations,
          )
        : created.bytes;

    final dir = targetDirectory ?? await _defaultBackupsDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    } else if (targetDirectory == null) {
      await _cleanupStaleExportsInDirectory(dir);
    }

    final file = File(
      p.join(dir.path, buildBackupFileName(now, encrypted: encrypted)),
    );
    await file.writeAsBytes(outBytes, flush: true);

    await settingsRepository.recordBackupCompleted(at: now);
    return BackupExportResult(file: file, preview: created.preview);
  }

  /// Verifies a ZIP backup including SHA-256 integrity before overwriting local data.
  BackupPreview inspectBackupZip(Uint8List zipBytes) {
    final parsed = _decodeAndVerifyArchive(zipBytes);
    return parsed.preview;
  }

  /// Atomically restores all data and PDFs from a verified ZIP backup.
  Future<BackupPreview> restoreFromZipBytes({
    required Uint8List zipBytes,
    required AppDatabase appDatabase,
    required SettingsRepository settingsRepository,
    Directory? pdfTargetDirectory,
    Directory? assetsTargetDirectory,
  }) async {
    final verified = _decodeAndVerifyArchive(zipBytes);
    final payload = verified.payload;

    Directory? pdfDir;
    if (!kIsWeb) {
      pdfDir = pdfTargetDirectory ?? await _defaultInvoicesDirectory();
      if (!await pdfDir.exists()) {
        await pdfDir.create(recursive: true);
      }
    }

    // Restore the company logo if present.
    String? restoredLogoPath;
    final archivedLogoName = payload['archived_logo_name'] as String?;
    if (archivedLogoName != null && archivedLogoName.isNotEmpty) {
      final logoEntry = verified.archive.findFile('assets/$archivedLogoName');
      if (logoEntry != null) {
        final logoBytes = logoEntry.content as List<int>;
        if (kIsWeb) {
          final ext = p.extension(archivedLogoName).toLowerCase();
          final mime = ext == '.jpg' || ext == '.jpeg'
              ? 'image/jpeg'
              : (ext == '.webp' ? 'image/webp' : 'image/png');
          restoredLogoPath =
              UriData.fromBytes(logoBytes, mimeType: mime).toString();
        } else {
          final assetsDir =
              assetsTargetDirectory ?? await _defaultAssetsDirectory();
          if (!await assetsDir.exists()) {
            await assetsDir.create(recursive: true);
          }
          final safeLogoName = p.basename(archivedLogoName);
          final outLogo = File(p.join(assetsDir.path, safeLogoName));
          await outLogo.writeAsBytes(logoBytes, flush: true);
          restoredLogoPath = outLogo.path;
        }
      }
    }

    final rawProfile =
        Map<String, Object?>.from(payload['company_profile']! as Map);
    final profile = CompanyProfile.fromMap(rawProfile).copyWith(
      id: 1,
      logoPath: restoredLogoPath,
      clearLogoPath: restoredLogoPath == null,
    );

    final rawClients = (payload['clients'] as List<dynamic>? ?? [])
        .map((e) => Client.fromMap(Map<String, Object?>.from(e as Map)))
        .toList();

    final rawTemplates = (payload['service_templates'] as List<dynamic>? ?? [])
        .map((e) => ServiceTemplate.fromMap(Map<String, Object?>.from(e as Map)))
        .toList();

    final rawInvoiceRecords = payload['invoices'] as List<dynamic>? ?? [];
    final restoredInvoices = <({Invoice invoice, List<InvoiceItem> items})>[];

    for (final rawRec in rawInvoiceRecords) {
      final rec = Map<String, Object?>.from(rawRec as Map);
      final invMap = Map<String, Object?>.from(rec['invoice']! as Map);
      final itemMaps = (rec['items'] as List<dynamic>? ?? [])
          .map((e) => InvoiceItem.fromMap(Map<String, Object?>.from(e as Map)))
          .toList();

      String? restoredPdfPath;
      final archivedPdfName = rec['archived_pdf_name'] as String?;
      if (pdfDir != null &&
          archivedPdfName != null &&
          archivedPdfName.isNotEmpty) {
        final pdfEntry = verified.archive.findFile('pdfs/$archivedPdfName');
        if (pdfEntry != null) {
          final safeName = p.basename(archivedPdfName);
          final outPdf = File(p.join(pdfDir.path, safeName));
          await outPdf.writeAsBytes(pdfEntry.content as List<int>, flush: true);
          restoredPdfPath = outPdf.path;
        }
      }

      var invoice = Invoice.fromMap(invMap, items: itemMaps);
      if (restoredPdfPath != null) {
        invoice = invoice.copyWith(pdfPath: restoredPdfPath);
      } else {
        // Clear stale device-specific paths from another device.
        invoice = Invoice.fromMap({...invMap, 'pdf_path': null}, items: itemMaps);
      }
      restoredInvoices.add((invoice: invoice, items: itemMaps));
    }

    final db = await appDatabase.database;
    await db.transaction((txn) async {
      await txn.delete('invoice_items');
      await txn.delete('invoices');
      await txn.delete('service_templates');
      await txn.delete('clients');
      await txn.delete('company_profile');

      await txn.insert(
        'company_profile',
        profile.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );

      for (final client in rawClients) {
        await txn.insert('clients', client.toMap());
      }
      for (final template in rawTemplates) {
        await txn.insert('service_templates', template.toMap());
      }
      for (final record in restoredInvoices) {
        await txn.insert('invoices', record.invoice.toMap());
        for (final item in record.items) {
          await txn.insert('invoice_items', item.toMap());
        }
      }
    });

    await settingsRepository.recordBackupCompleted(at: verified.preview.createdAt);
    return verified.preview;
  }

  /// Generates in-memory bytes for a bundle ZIP containing invoice PDFs.
  /// On web (or when no PDF file exists on disk), finalized invoices can be
  /// rendered on-the-fly when [pdfInvoiceService] and [profile] are provided.
  Future<Uint8List?> createAllPdfsZipBytes({
    required List<Invoice> invoices,
    PdfInvoiceService? pdfInvoiceService,
    CompanyProfile? profile,
  }) async {
    final archive = Archive();
    final addedNames = <String>{};
    var count = 0;

    for (final inv in invoices) {
      Uint8List? bytes;
      String? rawName;

      if (!kIsWeb) {
        final path = inv.pdfPath;
        if (path != null && path.trim().isNotEmpty) {
          final file = File(path);
          if (await file.exists()) {
            rawName = p.basename(file.path);
            bytes = await file.readAsBytes();
          }
        }
      }

      if (bytes == null &&
          pdfInvoiceService != null &&
          profile != null &&
          inv.isLocked) {
        rawName = pdfInvoiceService.buildPdfFileName(inv);
        bytes = await pdfInvoiceService.generateInvoicePdf(
          invoice: inv,
          profile: profile,
        );
      }

      if (bytes == null || rawName == null) continue;
      final unique = _deduplicateName(rawName, addedNames);
      addedNames.add(unique);
      archive.addFile(ArchiveFile(unique, bytes.length, bytes));
      count++;
    }

    if (count == 0) return null;
    return Uint8List.fromList(ZipEncoder().encode(archive));
  }

  /// Writes a bundle ZIP containing only existing invoice PDFs (e.g. for an accountant).
  Future<File?> exportAllPdfsZip({
    required List<Invoice> invoices,
    Directory? targetDirectory,
    DateTime? createdAt,
  }) async {
    final bytes = await createAllPdfsZipBytes(invoices: invoices);
    if (bytes == null) return null;

    final dir = targetDirectory ?? await _defaultBackupsDirectory();
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    } else if (targetDirectory == null) {
      await _cleanupStaleExportsInDirectory(dir);
    }
    final now = createdAt ?? DateTime.now();
    final outFile = File(p.join(dir.path, buildPdfsZipFileName(now)));
    await outFile.writeAsBytes(bytes, flush: true);
    return outFile;
  }

  /// Removes legacy backups left in `<ApplicationDocuments>/backups` by older versions.
  Future<void> cleanupLegacyBackupsDirectory({
    Directory? documentsDirectory,
  }) async {
    if (kIsWeb) return;
    try {
      final docs = documentsDirectory ?? await getApplicationDocumentsDirectory();
      final legacyDir = Directory(p.join(docs.path, 'backups'));
      if (await legacyDir.exists()) {
        await legacyDir.delete(recursive: true);
      }
    } catch (_) {
      // Ignore cleanup errors so backup UI/startup is never interrupted.
    }
  }

  /// Mitigates spreadsheet formula injection in exported CSV text cells.
  static String sanitizeCsvCell(String value) {
    if (value.isEmpty) return value;
    final first = value[0];
    final trimmedLeft = value.trimLeft();
    final startsWithFormula = trimmedLeft.isNotEmpty &&
        (trimmedLeft[0] == '=' ||
            trimmedLeft[0] == '+' ||
            trimmedLeft[0] == '-' ||
            trimmedLeft[0] == '@');
    if (first == '\t' || first == '\r' || startsWithFormula) {
      return "'$value";
    }
    return value;
  }

  ({
    Archive archive,
    Map<String, Object?> payload,
    BackupPreview preview,
  }) _decodeAndVerifyArchive(Uint8List zipBytes) {
    if (zipBytes.length > maxCompressedBytes) {
      throw BackupValidationException(
        'Das Backup-Archiv überschreitet das zulässige Größenlimit.',
      );
    }

    late final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (_) {
      throw BackupValidationException(
        'Die ausgewählte Datei ist kein gültiges ZIP-Archiv.',
      );
    }

    if (archive.length > maxEntries) {
      throw BackupValidationException(
        'Das Backup-Archiv überschreitet das zulässige Größenlimit.',
      );
    }

    var totalUncompressed = 0;
    for (final entry in archive) {
      totalUncompressed += entry.size;
      if (totalUncompressed > maxUncompressedBytes) {
        throw BackupValidationException(
          'Das Backup-Archiv überschreitet das zulässige Größenlimit.',
        );
      }
    }

    final manifestFile = archive.findFile(_manifestEntryName);
    final dataFile =
        archive.findFile(_dataEntryName) ?? archive.findFile(_legacyDataEntryName);
    if (manifestFile == null || dataFile == null) {
      throw BackupValidationException(
        'Unvollständiges Backup: manifest.json oder Daten fehlen.',
      );
    }

    late final Map<String, Object?> manifest;
    late final Map<String, Object?> payload;
    try {
      manifest = Map<String, Object?>.from(
        jsonDecode(utf8.decode(manifestFile.content as List<int>)) as Map,
      );
      payload = Map<String, Object?>.from(
        jsonDecode(utf8.decode(dataFile.content as List<int>)) as Map,
      );
    } catch (_) {
      throw BackupValidationException(
        'Die Backup-Daten konnten nicht als JSON gelesen werden.',
      );
    }

    if (!_acceptedAppIds.contains(manifest['app'])) {
      throw BackupValidationException(
        'Dieses Archiv gehört nicht zu FlinkRechnung.',
      );
    }

    final expectedHash = manifest['data_sha256'] as String?;
    final actualHash =
        sha256.convert(dataFile.content as List<int>).toString();
    if (expectedHash == null || expectedHash != actualHash) {
      throw BackupValidationException(
        'Prüfsummenfehler: Das Backup ist beschädigt oder wurde verändert.',
      );
    }

    final formatVersion = (manifest['format_version'] as int?) ?? 0;
    if (formatVersion < 1 || formatVersion > backupFormatVersion) {
      throw BackupValidationException(
        'Nicht unterstützte Backup-Version ($formatVersion).',
      );
    }

    final createdAt = DateTime.tryParse(
          (manifest['created_at'] as String?) ?? '',
        ) ??
        DateTime.now();
    final counts = Map<String, Object?>.from(
      (manifest['counts'] as Map?) ?? const {},
    );
    final rawProfile =
        Map<String, Object?>.from((payload['company_profile'] as Map?) ?? const {});

    final preview = BackupPreview(
      createdAt: createdAt,
      companyName: (rawProfile['company_name'] as String?) ?? '',
      clientCount: (counts['clients'] as int?) ??
          ((payload['clients'] as List?)?.length ?? 0),
      templateCount: (counts['service_templates'] as int?) ??
          ((payload['service_templates'] as List?)?.length ?? 0),
      invoiceCount: (counts['invoices'] as int?) ??
          ((payload['invoices'] as List?)?.length ?? 0),
      pdfCount: (counts['pdfs'] as int?) ?? 0,
    );

    return (archive: archive, payload: payload, preview: preview);
  }

  Uint8List _buildInvoicesCsvBytes(List<Invoice> invoices) {
    final rows = <List<Object?>>[
      [
        'Rechnungsnummer',
        'Typ',
        'Bezugsrechnung',
        'Status',
        'Kunde',
        'Datum',
        'Faelligkeitsdatum',
        'Netto',
        'MwSt',
        'Gesamtbetrag',
      ],
      for (final inv in invoices)
        [
          sanitizeCsvCell(inv.invoiceNumber ?? 'Entwurf'),
          inv.documentType.labelDe,
          sanitizeCsvCell(inv.referenceInvoiceNumber ?? ''),
          inv.status.labelDe,
          sanitizeCsvCell(inv.clientNameSnapshot),
          MoneyFormatter.formatDateDe(inv.issueDate),
          MoneyFormatter.formatDateDe(inv.dueDate),
          MoneyFormatter.formatEuroCents(inv.totals.netTotalCents),
          MoneyFormatter.formatEuroCents(inv.totals.vatTotalCents),
          MoneyFormatter.formatEuroCents(inv.totals.grossTotalCents),
        ],
    ];
    final csvText = Csv(fieldDelimiter: ';').encode(rows);
    return Uint8List.fromList(utf8.encode('\uFEFF$csvText'));
  }

  String _deduplicateName(String baseName, Set<String> usedNames) {
    if (!usedNames.contains(baseName)) return baseName;
    final stem = p.basenameWithoutExtension(baseName);
    final ext = p.extension(baseName);
    var i = 2;
    while (usedNames.contains('${stem}_$i$ext')) {
      i++;
    }
    return '${stem}_$i$ext';
  }

  Future<void> _cleanupStaleExportsInDirectory(Directory dir) async {
    try {
      await for (final entity in dir.list()) {
        if (entity is File && entity.path.toLowerCase().endsWith('.zip')) {
          await entity.delete();
        }
      }
    } catch (_) {
      // Ignore cleanup errors for transient export files.
    }
  }

  Future<Directory> _defaultBackupsDirectory() async {
    final temp = await getTemporaryDirectory();
    return Directory(p.join(temp.path, 'flinkrechnung_exports'));
  }

  Future<Directory> _defaultInvoicesDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'rechnungen_pdf'));
  }

  Future<Directory> _defaultAssetsDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'company_assets'));
  }
}
