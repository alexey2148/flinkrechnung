import 'package:csv/csv.dart';

import '../core/app_strings.dart';
import '../core/money.dart';
import '../data/models/client.dart';
import '../data/models/company_profile.dart';
import '../data/models/invoice.dart';
import '../data/models/invoice_item.dart';
import '../data/repositories/client_repository.dart';
import '../data/repositories/invoice_repository.dart';

/// Single parsed row from a CSV spreadsheet prior to import.
class CsvInvoicePreviewRow {
  const CsvInvoicePreviewRow({
    required this.rowNumber,
    required this.clientName,
    required this.salutation,
    required this.street,
    required this.postalCity,
    required this.email,
    required this.issueDate,
    required this.dueDate,
    required this.itemTitle,
    required this.itemDescription,
    required this.quantity,
    required this.unit,
    required this.unitPriceCents,
    required this.vatRatePercent,
    this.externalBillNumber,
  });

  final int rowNumber;
  final String clientName;
  final String salutation;
  final String street;
  final String postalCity;
  final String email;
  final DateTime issueDate;
  final DateTime dueDate;
  final String itemTitle;
  final String itemDescription;
  final double quantity;
  final String unit;
  final int unitPriceCents;
  final int vatRatePercent;
  final String? externalBillNumber;

  int get netCents => MoneyFormatter.roundHalfUp(quantity * unitPriceCents);
}

/// Result of parsing a CSV file, including detected rows and warnings.
class CsvParseResult {
  const CsvParseResult({
    required this.rows,
    required this.warnings,
  });

  final List<CsvInvoicePreviewRow> rows;
  final List<String> warnings;
}

/// Imports existing spreadsheets (e.g. from Google Sheets / Excel) as invoices.
class CsvImportService {
  const CsvImportService();

  /// Parses a CSV string using `;`, `,`, or tab as delimiter.
  CsvParseResult parseCsv(
    String rawCsv, {
    required CompanyProfile profile,
    DateTime? fallbackDate,
  }) {
    final cleaned = rawCsv.replaceFirst('\uFEFF', '').trim();
    if (cleaned.isEmpty) {
      return const CsvParseResult(
        rows: [],
        warnings: ['Die CSV-Datei ist leer.'],
      );
    }

    final delimiter = _detectDelimiter(cleaned);
    final table = Csv(
      fieldDelimiter: delimiter,
      lineDelimiter: '\n',
      dynamicTyping: false,
    ).decode(cleaned.replaceAll('\r\n', '\n').replaceAll('\r', '\n'));

    if (table.length < 2) {
      return const CsvParseResult(
        rows: [],
        warnings: ['Es wurden keine Datenzeilen unterhalb der Kopfzeile gefunden.'],
      );
    }

    final headers = table.first
        .map((cell) => _normalizeHeader(cell.toString()))
        .toList();

    final rows = <CsvInvoicePreviewRow>[];
    final warnings = <String>[];
    final today = fallbackDate ?? DateTime.now();

    for (var i = 1; i < table.length; i++) {
      final rawRow = table[i];
      if (rawRow.every((c) => c.toString().trim().isEmpty)) {
        continue;
      }

      String field(List<String> keys, {String fallback = ''}) {
        for (final key in keys) {
          final idx = headers.indexOf(key);
          if (idx != -1 && idx < rawRow.length) {
            final value = rawRow[idx].toString().trim();
            if (value.isNotEmpty) return value;
          }
        }
        return fallback;
      }

      final clientName = field(['kd_name', 'kunde', 'kundin', 'name', 'client']);
      if (clientName.isEmpty) {
        warnings.add('Zeile ${i + 1} übersprungen: Kein Kundenname gefunden.');
        continue;
      }

      final salutation = field(
        ['first_line', 'anrede', 'salutation'],
        fallback: 'Sehr geehrte Damen und Herren',
      );
      final street = field(['kd_street', 'strasse', 'straße', 'street', 'adresse']);
      final postalCity = field(['kd_plz_city', 'plz_ort', 'plz_stadt', 'ort', 'city']);
      final email = field(['email', 'e_mail', 'kd_email', 'mail']);

      final issueDate = _parseDate(field(['date', 'datum', 'rechnungsdatum'])) ?? today;
      final dueDate =
          _parseDate(field(['payment_date', 'faelligkeit', 'fälligkeit', 'zahlungsziel'])) ??
              issueDate.add(Duration(days: profile.defaultPaymentDays));

      final title = field(
        ['title', 'leistung', 'fach', 'beschreibung_kurz', 'position'],
        fallback: 'Musterleistung / Dienstleistung',
      );

      final dateLine1 = field(['date_line_1', 'termine_1', 'termin_1', 'beschreibung']);
      final dateLine2 = field(['date_line_2', 'termine_2', 'termin_2', 'notiz']);
      final descriptionLines = <String>[
        if (dateLine1.isNotEmpty) dateLine1,
        if (dateLine2.isNotEmpty) dateLine2,
      ];

      final rawHours = field(['hours', 'stunden', 'menge', 'anzahl', 'quantity']);
      final rawUnit = field(['unit', 'einheit'], fallback: 'Stunden');
      final rawUnitPrice = field(['unit_price', 'einzelpreis', 'stundensatz', 'preis']);
      final rawTotal = field(['invoice_amount', 'betrag', 'gesamtbetrag', 'summe', 'amount']);

      final parsedQty = _parseGermanNumber(rawHours) ?? 1.0;
      final parsedUnitPrice = _parseEuroToCents(rawUnitPrice);
      final parsedTotal = _parseEuroToCents(rawTotal);

      late final double finalQty;
      late final String finalUnit;
      late final int finalUnitPriceCents;

      if (parsedUnitPrice != null) {
        finalQty = parsedQty > 0 ? parsedQty : 1.0;
        finalUnit = rawUnit;
        finalUnitPriceCents = parsedUnitPrice;
      } else if (parsedTotal != null) {
        if (parsedQty > 0) {
          final estimatedUnit = MoneyFormatter.roundHalfUp(parsedTotal / parsedQty);
          final reconstructed = MoneyFormatter.roundHalfUp(parsedQty * estimatedUnit);
          if (reconstructed == parsedTotal) {
            finalQty = parsedQty;
            finalUnit = rawUnit;
            finalUnitPriceCents = estimatedUnit;
          } else {
            // Preserve the exact total when not evenly divisible by quantity.
            finalQty = 1.0;
            finalUnit = rawHours.isNotEmpty
                ? '${MoneyFormatter.formatQuantity(parsedQty)} $rawUnit'
                : 'Pauschale';
            finalUnitPriceCents = parsedTotal;
          }
        } else {
          finalQty = 1.0;
          finalUnit = 'Pauschale';
          finalUnitPriceCents = parsedTotal;
        }
      } else {
        warnings.add('Zeile ${i + 1} ($clientName) übersprungen: Kein Betrag/Preis gefunden.');
        continue;
      }

      final vatRate = int.tryParse(field(['mwst', 'steuersatz', 'vat'])) ??
          (profile.isSmallBusiness ? 0 : profile.defaultVatRatePercent);

      final billNr = field(['bill_nr', 'rechnungsnummer', 'invoice_number']);

      rows.add(
        CsvInvoicePreviewRow(
          rowNumber: i + 1,
          clientName: clientName,
          salutation: salutation,
          street: street,
          postalCity: postalCity,
          email: email,
          issueDate: issueDate,
          dueDate: dueDate,
          itemTitle: title,
          itemDescription: descriptionLines.join('\n'),
          quantity: finalQty,
          unit: finalUnit,
          unitPriceCents: finalUnitPriceCents,
          vatRatePercent: vatRate,
          externalBillNumber: billNr.isEmpty ? null : billNr,
        ),
      );
    }

    return CsvParseResult(rows: rows, warnings: warnings);
  }

  /// Imports validated CSV rows as drafts or immediately finalized invoices.
  Future<List<Invoice>> importRows({
    required List<CsvInvoicePreviewRow> rows,
    required CompanyProfile profile,
    required ClientRepository clientRepository,
    required InvoiceRepository invoiceRepository,
    bool finalizeImmediately = false,
    AppLanguage language = AppLanguage.de,
  }) async {
    final existingClients = await clientRepository.listClients();
    final createdInvoices = <Invoice>[];

    for (final row in rows) {
      var matchedClient = existingClients.cast<Client?>().firstWhere(
            (c) => c!.name.trim().toLowerCase() == row.clientName.toLowerCase(),
            orElse: () => null,
          );

      if (matchedClient == null) {
        final now = DateTime.now();
        final (plz, city) = Client.splitPostalAndCity(row.postalCity);
        matchedClient = await clientRepository.insert(
          Client(
            name: row.clientName,
            salutation: row.salutation,
            street: row.street,
            postalCode: plz,
            city: city,
            email: row.email,
            createdAt: now,
            updatedAt: now,
          ),
        );
        existingClients.add(matchedClient);
      }

      final addressLines = <String>[
        if (row.street.isNotEmpty) row.street,
        if (row.postalCity.isNotEmpty) row.postalCity,
      ];

      final draft = await invoiceRepository.createDraft(
        Invoice(
          clientId: matchedClient.id,
          clientNameSnapshot: row.clientName,
          clientSalutationSnapshot: row.salutation,
          clientAddressSnapshot: addressLines.join('\n'),
          clientEmailSnapshot: row.email,
          isSmallBusinessSnapshot: profile.isSmallBusiness,
          smallBusinessNoticeSnapshot:
              profile.isSmallBusiness ? profile.smallBusinessNotice : '',
          pricesIncludeVatSnapshot: profile.pricesIncludeVat,
          issueDate: row.issueDate,
          dueDate: row.dueDate,
          language: language,
          introText: profile.defaultIntroText,
          outroText: profile.footerNote,
          items: [
            InvoiceItem(
              position: 1,
              title: row.itemTitle,
              description: row.itemDescription,
              quantity: row.quantity,
              unit: row.unit,
              unitPriceCents: row.unitPriceCents,
              vatRatePercent: row.vatRatePercent,
            ),
          ],
          createdAt: DateTime.now(),
          updatedAt: DateTime.now(),
        ),
      );

      if (finalizeImmediately) {
        final finalized = await invoiceRepository.finalizeInvoice(draft.id!);
        createdInvoices.add(finalized);
      } else {
        createdInvoices.add(draft);
      }
    }

    return createdInvoices;
  }

  String _detectDelimiter(String csv) {
    final firstLine = csv.split('\n').first;
    final semicolons = ';'.allMatches(firstLine).length;
    final commas = ','.allMatches(firstLine).length;
    final tabs = '\t'.allMatches(firstLine).length;
    if (tabs >= semicolons && tabs >= commas && tabs > 0) return '\t';
    if (semicolons >= commas && semicolons > 0) return ';';
    return ',';
  }

  String _normalizeHeader(String raw) {
    return raw
        .trim()
        .replaceAll('%', '')
        .toLowerCase()
        .replaceAll(RegExp(r'[\s-]+'), '_');
  }

  double? _parseGermanNumber(String raw) {
    final cleaned = raw.replaceAll('€', '').trim();
    if (cleaned.isEmpty) return null;
    if (cleaned.contains(',') && cleaned.contains('.')) {
      final noThousands = cleaned.replaceAll('.', '').replaceAll(',', '.');
      return double.tryParse(noThousands);
    }
    if (cleaned.contains(',')) {
      return double.tryParse(cleaned.replaceAll(',', '.'));
    }
    return double.tryParse(cleaned);
  }

  int? _parseEuroToCents(String raw) {
    final number = _parseGermanNumber(raw);
    if (number == null) return null;
    return MoneyFormatter.roundHalfUp(number * 100.0);
  }

  DateTime? _parseDate(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    // DD.MM.YYYY
    final deMatch = RegExp(r'^(\d{1,2})\.(\d{1,2})\.(\d{4})$').firstMatch(trimmed);
    if (deMatch != null) {
      final day = int.parse(deMatch.group(1)!);
      final month = int.parse(deMatch.group(2)!);
      final year = int.parse(deMatch.group(3)!);
      return DateTime(year, month, day);
    }

    // YYYY-MM-DD
    return DateTime.tryParse(trimmed);
  }
}
