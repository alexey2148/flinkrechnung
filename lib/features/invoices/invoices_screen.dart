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

sealed class _OverviewListEntry {
  const _OverviewListEntry();
}

final class _MonthHeaderEntry extends _OverviewListEntry {
  const _MonthHeaderEntry({
    required this.year,
    required this.month,
    required this.totalCents,
  });

  final int year;
  final int month;
  final int totalCents;
}

final class _InvoiceRowEntry extends _OverviewListEntry {
  const _InvoiceRowEntry(this.invoice);

  final Invoice invoice;
}

/// Startseite im Modern-Banking-Look mit Finanz-KPIs, Suche, Filtern und Monatsgruppen.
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

  int _countForFilter(_InvoiceFilter filter) {
    var count = 0;
    for (final inv in _invoices) {
      if (_matchesFilter(inv, filter)) count++;
    }
    return count;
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

  ({int openTotalCents, int paidThisMonthCents, int overdueCount})
      _computeKpis(DateTime today) {
    var openTotal = 0;
    var paidMonth = 0;
    var overdue = 0;
    for (final inv in _invoices) {
      if (!inv.isCreditNote &&
          (inv.status == InvoiceStatus.finalized ||
              inv.status == InvoiceStatus.sent)) {
        openTotal += inv.totals.grossTotalCents;
        if (_overdueDays(inv, today) > 0) overdue++;
      }
      if (!inv.isCreditNote &&
          inv.status == InvoiceStatus.paid &&
          inv.issueDate.year == today.year &&
          inv.issueDate.month == today.month) {
        paidMonth += inv.totals.grossTotalCents;
      }
    }
    return (
      openTotalCents: openTotal,
      paidThisMonthCents: paidMonth,
      overdueCount: overdue,
    );
  }

  List<_OverviewListEntry> _buildGroupedEntries(List<Invoice> invoices) {
    final groups = <({int year, int month}), List<Invoice>>{};
    for (final inv in invoices) {
      final key = (year: inv.issueDate.year, month: inv.issueDate.month);
      groups.putIfAbsent(key, () => []).add(inv);
    }

    final sortedKeys = groups.keys.toList()
      ..sort((a, b) {
        final yearCmp = b.year.compareTo(a.year);
        return yearCmp != 0 ? yearCmp : b.month.compareTo(a.month);
      });

    final entries = <_OverviewListEntry>[];
    for (final key in sortedKeys) {
      final list = groups[key]!;
      var monthTotal = 0;
      for (final inv in list) {
        if (inv.status != InvoiceStatus.cancelled) {
          monthTotal += inv.totals.grossTotalCents;
        }
      }
      entries.add(
        _MonthHeaderEntry(
          year: key.year,
          month: key.month,
          totalCents: monthTotal,
        ),
      );
      for (final inv in list) {
        entries.add(_InvoiceRowEntry(inv));
      }
    }
    return entries;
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
    final lang = widget.deps.languageNotifier.value;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final kpis = _computeKpis(today);
    final filtered = _filteredInvoices;
    final entries = _buildGroupedEntries(filtered);
    final isApple = IosDesignTheme.isApplePlatform(context);
    final showFab = !_loading && _invoices.isNotEmpty;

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
          const SizedBox(width: 6),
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
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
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
                      openTotalCents: kpis.openTotalCents,
                      paidThisMonthCents: kpis.paidThisMonthCents,
                      overdueCount: kpis.overdueCount,
                      totalCount: _invoices.length,
                      onTapOverdue: () =>
                          setState(() => _filter = _InvoiceFilter.open),
                    ),
                    const SizedBox(height: 10),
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
                        colors: [Colors.white, Colors.white, Colors.transparent],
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
                            hasAnyInvoices: _invoices.isNotEmpty,
                            onCreateFirst: _openNewInvoice,
                            onImportCsv: _openCsvImport,
                            onResetFilters: _resetFilters,
                          ),
                        )
                      : SliverList.builder(
                          itemCount: entries.length,
                          itemBuilder: (context, index) {
                            final entry = entries[index];
                            return switch (entry) {
                              _MonthHeaderEntry() => InvoiceMonthHeader(
                                  label: s.monthYearLabel(
                                    entry.year,
                                    entry.month,
                                  ),
                                  totalCents: entry.totalCents,
                                  language: lang,
                                ),
                              _InvoiceRowEntry() => InvoiceListTileCard(
                                  invoice: entry.invoice,
                                  strings: s,
                                  overdueDays:
                                      _overdueDays(entry.invoice, today),
                                  onTap: () => _openInvoice(entry.invoice),
                                  onConfirmDelete: () =>
                                      _confirmAndDeleteInvoice(entry.invoice),
                                ),
                            };
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChip(_InvoiceFilter value, String label) {
    final count = _countForFilter(value);
    final text = count > 0 ? '$label · $count' : label;
    return ChoiceChip(
      selected: _filter == value,
      label: Text(text),
      visualDensity: VisualDensity.compact,
      onSelected: (_) => setState(() => _filter = value),
    );
  }
}
