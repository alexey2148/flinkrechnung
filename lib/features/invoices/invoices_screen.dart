import 'dart:async';
import 'dart:developer' as developer;

import 'package:material_ui/material_ui.dart';

import '../../app/app_dependencies.dart';
import '../../core/app_strings.dart';
import '../../core/ios_theme.dart';
import '../../core/money.dart';
import '../../data/models/invoice.dart';
import '../../data/repositories/settings_repository.dart';
import '../backup/backup_and_security_screen.dart';
import 'csv_import_screen.dart';
import 'delete_invoice_dialog.dart';
import 'invoice_editor_screen.dart';
import 'invoice_pdf_screen.dart';

enum _InvoiceFilter { all, drafts, open, paid, creditNotes }

/// Startseite mit Rechnungsübersicht, Suche, Status-Filter und CSV-Serienimport.
class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({
    super.key,
    required this.deps,
  });

  final AppDependencies deps;

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  final _searchCtrl = TextEditingController();
  List<Invoice> _invoices = [];
  AppSecuritySettings _securitySettings = const AppSecuritySettings();
  _InvoiceFilter _filter = _InvoiceFilter.all;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadInvoices();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInvoices() async {
    setState(() => _loading = true);
    final items = await widget.deps.invoiceRepository.listInvoices();
    final settings = await widget.deps.settingsRepository.getSettings();
    if (!mounted) return;
    setState(() {
      _invoices = items;
      _securitySettings = settings;
      _loading = false;
    });
  }

  List<Invoice> get _filteredInvoices {
    final query = _searchCtrl.text.trim().toLowerCase();
    return _invoices.where((inv) {
      final matchesFilter = switch (_filter) {
        _InvoiceFilter.all => true,
        _InvoiceFilter.drafts => inv.status == InvoiceStatus.draft,
        _InvoiceFilter.open =>
          !inv.isCreditNote &&
              (inv.status == InvoiceStatus.finalized ||
                  inv.status == InvoiceStatus.sent),
        _InvoiceFilter.paid => inv.status == InvoiceStatus.paid,
        _InvoiceFilter.creditNotes => inv.isCreditNote,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      final nr = (inv.invoiceNumber ?? '').toLowerCase();
      final client = inv.clientNameSnapshot.toLowerCase();
      return nr.contains(query) || client.contains(query);
    }).toList();
  }

  int get _openTotalCents {
    var sum = 0;
    for (final inv in _invoices) {
      if (!inv.isCreditNote &&
          (inv.status == InvoiceStatus.finalized ||
              inv.status == InvoiceStatus.sent)) {
        sum += inv.totals.grossTotalCents;
      }
    }
    return sum;
  }

  Future<void> _openNewInvoice() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InvoiceEditorScreen(deps: widget.deps),
      ),
    );
    await _loadInvoices();
  }

  Future<void> _openCsvImport() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CsvImportScreen(deps: widget.deps),
      ),
    );
    await _loadInvoices();
  }

  Future<void> _openBackups() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BackupAndSecurityScreen(deps: widget.deps),
      ),
    );
    await _loadInvoices();
  }

  Future<void> _openInvoice(Invoice invoice) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InvoicePdfScreen(
          deps: widget.deps,
          invoiceId: invoice.id!,
        ),
      ),
    );
    await _loadInvoices();
  }

  Future<bool> _confirmAndDeleteInvoice(Invoice invoice) async {
    if (invoice.id == null) return false;
    final s = widget.deps.strings;
    final confirmed = await confirmDeleteInvoiceDialog(
      context,
      invoice: invoice,
      strings: s,
    );
    if (!confirmed || !mounted) return false;

    try {
      await widget.deps.invoiceRepository.deleteInvoice(invoice.id!);
      if (!mounted) return false;
      setState(() {
        _invoices.removeWhere((item) => item.id == invoice.id);
      });
      unawaited(_loadInvoices());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.invoiceDeletedNotice)),
      );
      return true;
    } on Exception catch (e, st) {
      developer.log(
        'Delete invoice from list failed',
        name: 'InvoicesScreen',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return false;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.deleteFailed)),
      );
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.deps.strings;
    final lang = widget.deps.languageNotifier.value;
    final filtered = _filteredInvoices;
    final isApple = IosDesignTheme.isApplePlatform(context);
    final scheme = Theme.of(context).colorScheme;

    final heroContent = Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                s.openInvoicesLabel,
                style: TextStyle(
                  color: isApple
                      ? IosDesignTheme.heroForegroundMuted
                      : scheme.onPrimaryContainer.withValues(alpha: 0.8),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  MoneyFormatter.formatEuroCents(
                    _openTotalCents,
                    language: lang,
                  ),
                  style: TextStyle(
                    color: isApple
                        ? IosDesignTheme.heroForeground
                        : scheme.onPrimaryContainer,
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.8,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: isApple
                ? IosDesignTheme.heroBadgeBackground
                : scheme.surface.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            s.totalCount(_invoices.length),
            style: TextStyle(
              color: isApple ? IosDesignTheme.heroForeground : scheme.onSurface,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );

    final fab = FloatingActionButton.extended(
      onPressed: _openNewInvoice,
      icon: const Icon(Icons.add_rounded, size: 22),
      label: Text(s.newInvoice),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(s.appTitle),
        actions: [
          IconButton(
            tooltip: s.backupSecurityCardTitle,
            onPressed: _openBackups,
            icon: const Icon(Icons.shield_rounded),
          ),
          TextButton.icon(
            onPressed: _openCsvImport,
            icon: const Icon(Icons.file_upload_outlined, size: 18),
            label: Text(s.csvBatchShort),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: isApple
          ? Padding(padding: const EdgeInsets.only(bottom: 76), child: fab)
          : fab,
      body: RefreshIndicator(
        onRefresh: _loadInvoices,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_securitySettings.shouldRemindBackup) ...[
                      Card(
                        color: IosDesignTheme.systemOrange.withValues(alpha: 0.14),
                        child: ListTile(
                          leading: const Icon(
                            Icons.verified_user_rounded,
                            color: IosDesignTheme.systemOrange,
                          ),
                          title: Text(s.backupRecommended),
                          subtitle: Text(
                            s.backupReminderSubtitle(
                              _securitySettings.finalizedSinceBackup,
                            ),
                          ),
                          trailing: FilledButton.tonal(
                            onPressed: _openBackups,
                            child: Text(s.backupNowShort),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    if (isApple)
                      IosHeroGradientCard(child: heroContent)
                    else
                      Card(
                        color: scheme.primaryContainer,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: heroContent,
                        ),
                      ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _searchCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search_rounded, size: 20),
                        hintText: s.searchInvoicesHint,
                        suffixIcon: _searchCtrl.text.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() {});
                                },
                                icon: const Icon(
                                  Icons.cancel_rounded,
                                  size: 18,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildChip(_InvoiceFilter.all, s.filterAll),
                          const SizedBox(width: 8),
                          _buildChip(_InvoiceFilter.drafts, s.filterDrafts),
                          const SizedBox(width: 8),
                          _buildChip(_InvoiceFilter.open, s.filterOpen),
                          const SizedBox(width: 8),
                          _buildChip(_InvoiceFilter.paid, s.filterPaid),
                          const SizedBox(width: 8),
                          _buildChip(
                            _InvoiceFilter.creditNotes,
                            s.filterCreditNotes,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, isApple ? 160 : 88),
              sliver: _loading
                  ? const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    )
                  : filtered.isEmpty
                      ? SliverToBoxAdapter(
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                children: [
                                  const Icon(Icons.receipt_long_outlined, size: 42),
                                  const SizedBox(height: 8),
                                  Text(
                                    s.noInvoicesTitle,
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      FilledButton.tonalIcon(
                                        onPressed: _openNewInvoice,
                                        icon: const Icon(Icons.add),
                                        label: Text(s.firstInvoiceButton),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: _openCsvImport,
                                        icon: const Icon(Icons.upload_file),
                                        label: Text(s.importCsvButton),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        )
                      : SliverList.builder(
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final inv = filtered[index];
                            return Dismissible(
                              key: ValueKey('invoice_${inv.id ?? index}'),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                padding: const EdgeInsets.symmetric(horizontal: 20),
                                alignment: Alignment.centerRight,
                                decoration: BoxDecoration(
                                  color: scheme.error,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Icon(
                                  Icons.delete_outline,
                                  color: scheme.onError,
                                ),
                              ),
                              confirmDismiss: (_) =>
                                  _confirmAndDeleteInvoice(inv),
                              child: Card(
                                child: ListTile(
                                  title: Text(
                                    inv.clientNameSnapshot,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Text(
                                    '${inv.invoiceNumber ?? s.draftLabel}'
                                    '${inv.isCreditNote && (inv.referenceInvoiceNumber ?? '').isNotEmpty ? ' (${s.tr('zu', 'for')} ${inv.referenceInvoiceNumber})' : ''}'
                                    '  •  '
                                    '${MoneyFormatter.formatDate(inv.issueDate, language: lang)}'
                                    '${inv.language == AppLanguage.en ? '  •  EN' : ''}',
                                  ),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        MoneyFormatter.formatEuroCents(
                                          inv.totals.grossTotalCents,
                                          language: lang,
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 15,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      IosStatusBadge(
                                        label: inv.isCreditNote
                                            ? inv.documentType.label(lang)
                                            : inv.status.label(lang),
                                        color: inv.isCreditNote
                                            ? IosDesignTheme.systemIndigo
                                            : _statusColor(context, inv.status),
                                      ),
                                    ],
                                  ),
                                  onTap: () => _openInvoice(inv),
                                  onLongPress: () =>
                                      _confirmAndDeleteInvoice(inv),
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChip(_InvoiceFilter value, String label) {
    return ChoiceChip(
      selected: _filter == value,
      label: Text(label),
      onSelected: (_) => setState(() => _filter = value),
    );
  }

  Color _statusColor(BuildContext context, InvoiceStatus status) {
    final scheme = Theme.of(context).colorScheme;
    return switch (status) {
      InvoiceStatus.paid => IosDesignTheme.systemGreen,
      InvoiceStatus.cancelled => IosDesignTheme.systemRed,
      InvoiceStatus.draft => scheme.onSurfaceVariant,
      InvoiceStatus.finalized || InvoiceStatus.sent => IosDesignTheme.systemBlue,
    };
  }
}
