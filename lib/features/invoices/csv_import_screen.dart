import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app_dependencies.dart';
import '../../core/app_strings.dart';
import '../../core/money.dart';
import '../../data/models/company_profile.dart';
import '../../services/csv_import_service.dart';

/// Serien-Import bestehender Tabellen (Google Sheets / Excel als CSV) -> direkte PDFs.
class CsvImportScreen extends StatefulWidget {
  const CsvImportScreen({
    super.key,
    required this.deps,
  });

  final AppDependencies deps;

  @override
  State<CsvImportScreen> createState() => _CsvImportScreenState();
}

class _CsvImportScreenState extends State<CsvImportScreen> {
  CompanyProfile? _profile;
  CsvParseResult? _parseResult;
  String? _fileName;
  bool _finalizeAndBuildPdfs = true;
  late AppLanguage _batchLanguage;
  bool _busy = false;
  List<({String name, String? path, Uint8List bytes})> _generatedPdfs = [];

  static const String _sampleCsv = '''
kd_name;kd_street;kd_plz_city;first_line;hours;invoice_amount;date_line_1;date_line_2;date;payment_date
Musterfirma GmbH;Musterstraße 12;12345 Musterstadt;Sehr geehrte Frau Mustermann;4;200,00;Projekt: Musterprojekt A;Beratung & Umsetzung;15.12.2026;29.12.2026
Max Mustermann;Beispielweg 5;54321 Beispielort;Sehr geehrter Herr Mustermann;2;100,00;Leistung: Musterleistung;Einzeltermin;15.12.2026;29.12.2026
''';

  @override
  void initState() {
    super.initState();
    _batchLanguage = widget.deps.languageNotifier.value;
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final profile = await widget.deps.companyRepository.getProfile();
    if (!mounted) return;
    setState(() => _profile = profile);
  }

  Future<void> _pickCsvFile() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['csv', 'txt'],
    );
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    final content = utf8.decode(bytes, allowMalformed: true);
    _parseCsvText(content, fileName: picked.name);
  }

  void _loadSample() {
    _parseCsvText(_sampleCsv, fileName: 'FlinkRechnung_Muster.csv');
  }

  void _parseCsvText(String rawCsv, {required String fileName}) {
    final profile = _profile ?? const CompanyProfile(companyName: '');
    final parsed = widget.deps.csvImportService.parseCsv(
      rawCsv,
      profile: profile,
    );
    setState(() {
      _fileName = fileName;
      _parseResult = parsed;
      _generatedPdfs = [];
    });
  }

  Future<void> _runImport() async {
    final parsed = _parseResult;
    final profile = _profile;
    if (parsed == null || parsed.rows.isEmpty || profile == null) return;

    setState(() => _busy = true);
    try {
      final createdInvoices = await widget.deps.csvImportService.importRows(
        rows: parsed.rows,
        profile: profile,
        clientRepository: widget.deps.clientRepository,
        invoiceRepository: widget.deps.invoiceRepository,
        finalizeImmediately: _finalizeAndBuildPdfs,
        language: _batchLanguage,
      );

      final pdfFiles = <({String name, String? path, Uint8List bytes})>[];
      if (_finalizeAndBuildPdfs) {
        for (final inv in createdInvoices) {
          final fileName = widget.deps.pdfInvoiceService.buildPdfFileName(inv);
          if (kIsWeb) {
            final bytes = await widget.deps.pdfInvoiceService.generateInvoicePdf(
              invoice: inv,
              profile: profile,
            );
            pdfFiles.add((name: fileName, path: null, bytes: bytes));
          } else {
            final file = await widget.deps.pdfInvoiceService.saveInvoicePdf(
              invoice: inv,
              profile: profile,
            );
            await widget.deps.invoiceRepository.setPdfPath(inv.id!, file.path);
            final bytes = await file.readAsBytes();
            pdfFiles.add((name: fileName, path: file.path, bytes: bytes));
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _generatedPdfs = pdfFiles;
        _busy = false;
      });

      final s = widget.deps.strings;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _finalizeAndBuildPdfs
                ? s.csvFinalizedNotice(pdfFiles.length)
                : s.csvDraftsImportedNotice(createdInvoices.length),
          ),
        ),
      );
    } on Exception catch (e, st) {
      developer.log('CSV import failed', name: 'CsvImport', error: e, stackTrace: st);
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.deps.strings.csvImportFailed)),
      );
    }
  }

  Future<void> _shareGeneratedPdfs() async {
    if (_generatedPdfs.isEmpty) return;
    final s = widget.deps.strings;
    if (kIsWeb) {
      if (_generatedPdfs.length == 1) {
        final single = _generatedPdfs.first;
        await Printing.sharePdf(bytes: single.bytes, filename: single.name);
        return;
      }
      final archive = Archive();
      for (final item in _generatedPdfs) {
        archive.addFile(ArchiveFile(item.name, item.bytes.length, item.bytes));
      }
      final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));
      await FilePicker.saveFile(
        fileName: 'FlinkRechnung_CSV_PDFs.zip',
        bytes: zipBytes,
        mimeType: 'application/zip',
        dialogTitle: s.shareAllPdfs,
      );
      return;
    }

    await SharePlus.instance.share(
      ShareParams(
        files: _generatedPdfs
            .where((f) => f.path != null)
            .map((f) => XFile(f.path!, mimeType: 'application/pdf'))
            .toList(),
        subject: s.csvShareSubject(_generatedPdfs.length),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.deps.strings;
    final uiLang = s.lang;
    final parsed = _parseResult;
    return Scaffold(
      appBar: AppBar(
        title: Text(s.csvScreenTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.csvHeroTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(s.csvHeroDesc),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _busy ? null : _pickCsvFile,
                        icon: const Icon(Icons.upload_file),
                        label: Text(s.pickCsvFile),
                      ),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : _loadSample,
                        icon: const Icon(Icons.table_chart_outlined),
                        label: Text(s.loadSampleCsv),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (parsed != null) ...[
            const SizedBox(height: 12),
            Text(
              '${_fileName ?? ''} • ${parsed.rows.length}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            if (parsed.warnings.isNotEmpty) ...[
              const SizedBox(height: 8),
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final w in parsed.warnings) Text('• $w'),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              s.invoiceLanguageLabel,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            SegmentedButton<AppLanguage>(
              segments: [
                for (final lang in AppLanguage.values)
                  ButtonSegment(value: lang, label: Text(lang.label)),
              ],
              selected: {_batchLanguage},
              onSelectionChanged:
                  _busy ? null : (sel) => setState(() => _batchLanguage = sel.first),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              value: _finalizeAndBuildPdfs,
              onChanged: _busy
                  ? null
                  : (v) => setState(() => _finalizeAndBuildPdfs = v),
              title: Text(s.finalizeCsvSwitch),
              subtitle: Text(s.finalizeCsvSubtitle),
            ),
            const SizedBox(height: 8),
            for (final row in parsed.rows)
              Card(
                child: ListTile(
                  title: Text(row.clientName),
                  subtitle: Text(
                    [
                      row.salutation,
                      '${MoneyFormatter.formatQuantity(row.quantity, language: uiLang)} ${row.unit} • ${row.itemTitle}',
                      if (row.itemDescription.isNotEmpty) row.itemDescription,
                    ].join('\n'),
                  ),
                  trailing: Text(
                    MoneyFormatter.formatEuroCents(row.netCents, language: uiLang),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            if (parsed.rows.isNotEmpty)
              FilledButton.icon(
                onPressed: _busy ? null : _runImport,
                icon: const Icon(Icons.picture_as_pdf),
                label: Text(
                  _busy
                      ? s.processing
                      : _finalizeAndBuildPdfs
                          ? s.generatePdfsCount(parsed.rows.length)
                          : s.importDraftsCount(parsed.rows.length),
                ),
              ),
          ],
          if (_generatedPdfs.isNotEmpty) ...[
            const SizedBox(height: 16),
            Card(
              color: Theme.of(context).colorScheme.primaryContainer.withValues(
                    alpha: 0.45,
                  ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${_generatedPdfs.length} PDFs',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: _shareGeneratedPdfs,
                      icon: const Icon(Icons.ios_share),
                      label: Text(s.shareAllPdfs),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
