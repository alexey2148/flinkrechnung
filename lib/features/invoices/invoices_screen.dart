import 'dart:async';
import 'dart:developer' as developer;

import 'package:material_ui/material_ui.dart';

import '../../app/app_dependencies.dart';
import '../../core/ios_theme.dart';
import '../../data/models/invoice.dart';
import '../../data/repositories/settings_repository.dart';
import '../backup/backup_and_security_screen.dart';
import 'csv_import_screen.dart';
import 'delete_invoice_dialog.dart';
import 'invoice_editor_screen.dart';
import 'invoice_pdf_screen.dart';
import 'widgets/invoice_overview_widgets.dart';

enum _InvoiceFilter { all, drafts, open, paid, creditNotes }

/// Ultra-minimalistische Startseite mit ruhiger Hero-Karte, Suche und klarer Rechnungsliste.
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
    unawaited(_loadInvoices());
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

  bool _matchesFilter(Invoice inv, _InvoiceFilter filter) {
    return switch (filter) {
      _InvoiceFilter.all => true,
      _InvoiceFilter.drafts => inv.status == InvoiceStatus.draft,
      _InvoiceFilter.open =>
        !inv.isCreditNote &&
            (inv.status == InvoiceStatus.finalized ||
                inv.status == InvoiceStatus.sent),
      _InvoiceFilter.paid => inv.status == InvoiceStatus.paid,
      _InvoiceFilter.creditNotes => inv.isCreditNote,
    };
  }

  List<Invoice> get _filteredInvoices {
    final query = _searchCtrl.text.trim().toLowerCase();
    return _invoices.where((inv) {
      if (!_matchesFilter(inv, _filter)) return false;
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

  int _overdueDays(Invoice inv, DateTime today) {
    if (inv.isCreditNote) return 0;
    if (inv.status != InvoiceStatus.finalized &&
        inv.status != InvoiceStatus.sent) {
      return 0;
    }
    final dueDay = DateTime(inv.dueDate.year, inv.dueDate.month, inv.dueDate.day);
    if (!dueDay.isBefore(today)) return 0;
    return today.difference(dueDay).inDays;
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

  void _resetFilters() {
    _searchCtrl.clear();
    setState(() => _filter = _InvoiceFilter.all);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.deps.strings;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final filtered = _filteredInvoices;
    final isApple = IosDesignTheme.isApplePlatform(context);
    final hasInvoices = _invoices.isNotEmpty;
    final showFab = !_loading && hasInvoices;

    final fab = FloatingActionButton.extended(
      onPressed: _openNewInvoice,
      icon: const Icon(Icons.add_rounded, size: 22),
      label: Text(s.newInvoice),
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(s.appTitle),
        actions: [
          HeaderIconButton(
            icon: Icons.shield_rounded,
            tooltip: s.backupSecurityCardTitle,
            onPressed: _openBackups,
            showBadge: _securitySettings.shouldRemindBackup,
          ),
          HeaderIconButton(
            icon: Icons.file_upload_outlined,
            tooltip: s.csvBatchShort,
            onPressed: _openCsvImport,
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: !showFab
          ? null
          : isApple
              ? Padding(
                  padding: EdgeInsets.only(
                    bottom: IosDesignTheme.fabBottomPadding(context),
                  ),
                  child: fab,
                )
              : fab,
      body: RefreshIndicator(
        onRefresh: _loadInvoices,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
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
                    InvoiceFinanceHeroCard(
                      strings: s,
                      openTotalCents: _openTotalCents,
                      totalCount: _invoices.length,
                    ),
                    if (!_loading && hasInvoices) ...[
                      const SizedBox(height: 12),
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
                      ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (bounds) => const LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          stops: [0.0, 0.92, 1.0],
                          colors: [
                            Colors.white,
                            Colors.white,
                            Colors.transparent,
                          ],
                        ).createShader(bounds),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.only(right: 16),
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
                      ),
                    ],
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                16,
                0,
                16,
                isApple ? IosDesignTheme.fabBottomPadding(context) + 84 : 88,
              ),
              sliver: _loading
                  ? const SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    )
                  : filtered.isEmpty
                      ? SliverToBoxAdapter(
                          child: EmptyInvoicesCard(
                            strings: s,
                            hasAnyInvoices: hasInvoices,
                            onCreateFirst: _openNewInvoice,
                            onImportCsv: _openCsvImport,
                            onResetFilters: _resetFilters,
                          ),
                        )
                      : SliverList.builder(
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final inv = filtered[index];
                            return InvoiceListTileCard(
                              invoice: inv,
                              strings: s,
                              overdueDays: _overdueDays(inv, today),
                              onTap: () => _openInvoice(inv),
                              onConfirmDelete: () =>
                                  _confirmAndDeleteInvoice(inv),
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
      visualDensity: VisualDensity.compact,
      onSelected: (_) => setState(() => _filter = value),
    );
  }
}
