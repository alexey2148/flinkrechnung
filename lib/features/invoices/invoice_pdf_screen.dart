import 'dart:developer' as developer;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_email_sender/flutter_email_sender.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app_dependencies.dart';
import '../../core/app_strings.dart';
import '../../core/money.dart';
import '../../data/models/company_profile.dart';
import '../../data/models/invoice.dart';
import '../../services/email_composer_service.dart';
import 'delete_invoice_dialog.dart';
import 'invoice_editor_screen.dart';

/// Zeigt die Live-PDF-Vorschau einer Rechnung inkl. Statuswechsel und Teilen/Mailen.
class InvoicePdfScreen extends StatefulWidget {
  const InvoicePdfScreen({
    super.key,
    required this.deps,
    required this.invoiceId,
  });

  final AppDependencies deps;
  final int invoiceId;

  @override
  State<InvoicePdfScreen> createState() => _InvoicePdfScreenState();
}

class _InvoicePdfScreenState extends State<InvoicePdfScreen> {
  Invoice? _invoice;
  Invoice? _linkedCreditNote;
  CompanyProfile? _profile;
  Uint8List? _cachedPdfBytes;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final invoice = await widget.deps.invoiceRepository.getById(widget.invoiceId);
      final profile = await widget.deps.companyRepository.getProfile();
      Invoice? linkedCreditNote;
      if (invoice != null &&
          !invoice.isCreditNote &&
          invoice.status == InvoiceStatus.cancelled &&
          invoice.id != null) {
        linkedCreditNote =
            await widget.deps.invoiceRepository.findCreditNoteForInvoice(
          invoice.id!,
        );
      }
      if (!mounted) return;
      setState(() {
        _invoice = invoice;
        _linkedCreditNote = linkedCreditNote;
        _profile = profile;
        _cachedPdfBytes = null;
        _loading = false;
      });
    } on Exception catch (e, st) {
      developer.log('Load invoice failed', name: 'InvoicePdf', error: e, stackTrace: st);
      if (!mounted) return;
      setState(() {
        _error = widget.deps.strings.loadError;
        _loading = false;
      });
    }
  }

  Future<Uint8List> _buildPdfBytes() async {
    final invoice = _invoice!;
    final profile = _profile!;
    final bytes = await widget.deps.pdfInvoiceService.generateInvoicePdf(
      invoice: invoice,
      profile: profile,
    );
    _cachedPdfBytes = bytes;
    return bytes;
  }

  Future<Uint8List> _getOrBuildPdfBytes(
    Invoice invoice,
    CompanyProfile profile,
  ) async {
    final cached = _cachedPdfBytes;
    if (cached != null) return cached;
    final bytes = await widget.deps.pdfInvoiceService.generateInvoicePdf(
      invoice: invoice,
      profile: profile,
    );
    _cachedPdfBytes = bytes;
    return bytes;
  }

  Future<void> _finalizeNow() async {
    final invoice = _invoice;
    final profile = _profile;
    if (invoice == null || profile == null || invoice.isLocked) return;

    setState(() => _busy = true);
    try {
      final finalized = await widget.deps.invoiceRepository.finalizeInvoice(
        invoice.id!,
      );
      if (!kIsWeb) {
        final pdfFile = await widget.deps.pdfInvoiceService.saveInvoicePdf(
          invoice: finalized,
          profile: profile,
        );
        await widget.deps.invoiceRepository.setPdfPath(
          finalized.id!,
          pdfFile.path,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.deps.strings.finalizedNotice(finalized.invoiceNumber ?? ''),
          ),
        ),
      );
      await _loadData();
    } on Exception catch (e, st) {
      developer.log('Finalize invoice failed', name: 'InvoicePdf', error: e, stackTrace: st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.deps.strings.finalizeFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeStatus(InvoiceStatus newStatus) async {
    final invoice = _invoice;
    final profile = _profile;
    if (invoice == null || profile == null || !invoice.isLocked) return;

    if (newStatus == InvoiceStatus.cancelled && !invoice.isCreditNote) {
      await _cancelWithCreditNote(invoice, profile);
      return;
    }

    setState(() => _busy = true);
    try {
      await widget.deps.invoiceRepository.updateStatus(invoice.id!, newStatus);
      await _loadData();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelWithCreditNote(
    Invoice invoice,
    CompanyProfile profile,
  ) async {
    final s = widget.deps.strings;
    final formattedAmount = MoneyFormatter.formatEuroCents(
      invoice.totals.grossTotalCents.abs(),
      language: s.lang,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.cancelDialogTitle),
        content: Text(
          s.cancelDialogBody(invoice.invoiceNumber ?? '', formattedAmount),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(s.cancelAndCreateCreditNoteButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final result =
          await widget.deps.invoiceRepository.cancelInvoiceWithCreditNote(
        invoice.id!,
      );
      if (!kIsWeb) {
        final pdfFile = await widget.deps.pdfInvoiceService.saveInvoicePdf(
          invoice: result.creditNote,
          profile: profile,
        );
        await widget.deps.invoiceRepository.setPdfPath(
          result.creditNote.id!,
          pdfFile.path,
        );
      }
      if (!mounted) return;
      await _loadData();
      if (!mounted) return;
      final creditNr = result.creditNote.invoiceNumber ?? '';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.creditNoteCreatedNotice(creditNr)),
          action: SnackBarAction(
            label: s.openButton,
            onPressed: () => _openLinkedDocument(result.creditNote.id!),
          ),
        ),
      );
    } on Exception catch (e, st) {
      developer.log('Cancel invoice failed', name: 'InvoicePdf', error: e, stackTrace: st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.cancelFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openLinkedDocument(int documentId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => InvoicePdfScreen(
          deps: widget.deps,
          invoiceId: documentId,
        ),
      ),
    );
    await _loadData();
  }

  Future<void> _sendByEmail() async {
    final invoice = _invoice;
    final profile = _profile;
    if (invoice == null || profile == null) return;

    final s = widget.deps.strings;
    if (kIsWeb) {
      setState(() => _busy = true);
      try {
        final bytes = await _getOrBuildPdfBytes(invoice, profile);
        final draft = const EmailComposerService().buildEmailDraft(
          invoice: invoice,
          profile: profile,
        );
        final filename = widget.deps.pdfInvoiceService.buildPdfFileName(invoice);
        await Printing.sharePdf(bytes: bytes, filename: filename);
        try {
          await FlutterEmailSender.send(
            Email(
              recipients: draft.recipients,
              subject: draft.subject,
              body: draft.body,
              isHTML: false,
            ),
          );
        } on Exception catch (e, st) {
          developer.log(
            'Web mailto launch failed',
            name: 'InvoicePdf',
            error: e,
            stackTrace: st,
          );
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.emailWebDownloadAndMailHint),
            action: (invoice.isLocked && invoice.status == InvoiceStatus.finalized)
                ? SnackBarAction(
                    label: s.markSentShort,
                    onPressed: () => _changeStatus(InvoiceStatus.sent),
                  )
                : null,
          ),
        );
      } on Exception catch (e, st) {
        developer.log('Web email failed', name: 'InvoicePdf', error: e, stackTrace: st);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.emailFailed)),
        );
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }

    setState(() => _busy = true);
    try {
      final pdfFile = await widget.deps.pdfInvoiceService.saveInvoicePdf(
        invoice: invoice,
        profile: profile,
      );
      if (invoice.isLocked) {
        await widget.deps.invoiceRepository.setPdfPath(
          invoice.id!,
          pdfFile.path,
        );
      }

      final draft = const EmailComposerService().buildEmailDraft(
        invoice: invoice,
        profile: profile,
      );

      final capabilities = await FlutterEmailSender.getCapabilities();
      if (!capabilities.canSend || !capabilities.supportsAttachments) {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(pdfFile.path, mimeType: 'application/pdf')],
            subject: draft.subject,
            text: draft.body,
          ),
        );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.emailFallbackToShare)),
        );
        return;
      }

      final result = await FlutterEmailSender.send(
        Email(
          recipients: draft.recipients,
          subject: draft.subject,
          body: draft.body,
          attachmentPaths: [pdfFile.path],
          isHTML: false,
        ),
      );

      if (!mounted) return;
      if (result == EmailSendResult.sent) {
        if (invoice.isLocked && invoice.status == InvoiceStatus.finalized) {
          await widget.deps.invoiceRepository.updateStatus(
            invoice.id!,
            InvoiceStatus.sent,
          );
          await _loadData();
        }
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.emailSentMarkedAsSent)),
        );
      } else if (result == EmailSendResult.saved) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(s.emailSavedAsDraft)),
        );
      } else if (result == EmailSendResult.unknown &&
          invoice.isLocked &&
          invoice.status == InvoiceStatus.finalized) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.emailOpenedAskMarkSent),
            action: SnackBarAction(
              label: s.markSentShort,
              onPressed: () => _changeStatus(InvoiceStatus.sent),
            ),
          ),
        );
      }
    } on FlutterEmailSenderNotAvailableException {
      await _sharePdf(fallbackHint: s.emailFallbackToShare);
    } on FlutterEmailSenderUnsupportedFeatureException {
      await _sharePdf(fallbackHint: s.emailFallbackToShare);
    } on Exception catch (e, st) {
      developer.log('Send email failed', name: 'InvoicePdf', error: e, stackTrace: st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.emailFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sharePdf({String? fallbackHint}) async {
    final invoice = _invoice;
    final profile = _profile;
    if (invoice == null || profile == null) return;

    setState(() => _busy = true);
    try {
      if (kIsWeb) {
        final bytes = await _getOrBuildPdfBytes(invoice, profile);
        final draft = const EmailComposerService().buildEmailDraft(
          invoice: invoice,
          profile: profile,
        );
        final filename = widget.deps.pdfInvoiceService.buildPdfFileName(invoice);
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(
                bytes,
                name: filename,
                mimeType: 'application/pdf',
              ),
            ],
            subject: draft.subject,
            text: draft.body,
          ),
        );
        return;
      }

      final pdfFile = await widget.deps.pdfInvoiceService.saveInvoicePdf(
        invoice: invoice,
        profile: profile,
      );
      if (invoice.isLocked) {
        await widget.deps.invoiceRepository.setPdfPath(
          invoice.id!,
          pdfFile.path,
        );
      }
      final draft = const EmailComposerService().buildEmailDraft(
        invoice: invoice,
        profile: profile,
      );
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(pdfFile.path, mimeType: 'application/pdf')],
          subject: draft.subject,
          text: draft.body,
        ),
      );
      if (fallbackHint != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(fallbackHint)),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editDraft() async {
    final invoice = _invoice;
    if (invoice == null || invoice.isLocked) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => InvoiceEditorScreen(
          deps: widget.deps,
          existingDraft: invoice,
        ),
      ),
    );
    if (changed == true) {
      await _loadData();
    }
  }

  Future<void> _deleteInvoice() async {
    final invoice = _invoice;
    if (invoice == null || invoice.id == null) return;

    final s = widget.deps.strings;
    final confirmed = await confirmDeleteInvoiceDialog(
      context,
      invoice: invoice,
      strings: s,
    );
    if (!confirmed || !mounted) return;

    setState(() => _busy = true);
    try {
      await widget.deps.invoiceRepository.deleteInvoice(invoice.id!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.invoiceDeletedNotice)),
      );
      Navigator.of(context).pop(true);
    } on Exception catch (e, st) {
      developer.log(
        'Delete invoice failed',
        name: 'InvoicePdf',
        error: e,
        stackTrace: st,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.deleteFailed)),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.deps.strings;
    final invoice = _invoice;
    final title = invoice?.invoiceNumber ?? s.draftPreviewTitle;

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (invoice != null && !invoice.isLocked)
            IconButton(
              tooltip: s.editDraftTooltip,
              onPressed: _busy ? null : _editDraft,
              icon: const Icon(Icons.edit_outlined),
            ),
          if (invoice != null) ...[
            IconButton(
              tooltip: s.sendEmailTooltip,
              onPressed: _busy ? null : _sendByEmail,
              icon: const Icon(Icons.email_outlined),
            ),
            IconButton(
              tooltip: s.sharePdfTooltip,
              onPressed: _busy ? null : () => _sharePdf(),
              icon: const Icon(Icons.ios_share),
            ),
            IconButton(
              tooltip: s.deleteInvoiceTooltip,
              onPressed: _busy ? null : _deleteInvoice,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ],
      ),
      body: _buildBody(s),
    );
  }

  Widget _buildBody(AppStrings s) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null || _invoice == null || _profile == null) {
      return Center(
        child: Text(_error ?? s.invoiceNotFound),
      );
    }

    final invoice = _invoice!;
    return Column(
      children: [
        _StatusHeaderBar(
          invoice: invoice,
          strings: s,
          busy: _busy,
          onFinalize: _finalizeNow,
          onChangeStatus: _changeStatus,
        ),
        if (invoice.isCreditNote &&
            invoice.referenceInvoiceId != null &&
            (invoice.referenceInvoiceNumber ?? '').isNotEmpty)
          Material(
            color: Theme.of(context)
                .colorScheme
                .secondaryContainer
                .withValues(alpha: 0.6),
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.link),
              title: Text(
                s.creditNoteForBanner(invoice.referenceInvoiceNumber!),
              ),
              trailing: TextButton(
                onPressed: () =>
                    _openLinkedDocument(invoice.referenceInvoiceId!),
                child: Text(s.openButton),
              ),
            ),
          )
        else if (_linkedCreditNote != null &&
            _linkedCreditNote!.id != null)
          Material(
            color: Theme.of(context)
                .colorScheme
                .errorContainer
                .withValues(alpha: 0.55),
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(
                s.creditNoteCreatedBanner(
                  _linkedCreditNote!.invoiceNumber ?? '',
                ),
              ),
              trailing: TextButton(
                onPressed: () => _openLinkedDocument(_linkedCreditNote!.id!),
                child: Text(s.openButton),
              ),
            ),
          ),
        Expanded(
          child: PdfPreview.builder(
            key: ValueKey(
              '${invoice.id}-${invoice.updatedAt.toIso8601String()}-${invoice.status.dbValue}-${invoice.language.code}-${_profile!.showGiroCode}-${_profile!.iban}-${_profile!.bic}-${_profile!.effectiveAccountHolder}-${_profile!.showCompanyNameInHeader}-${_profile!.companyName}-${_profile!.pdfDesignEnabled}-${_profile!.pdfFontFamily}-${_profile!.pdfTextColorHex}-${_profile!.pdfFooterPrimaryColorHex}-${_profile!.pdfFooterSecondaryColorHex}',
            ),
            build: (_) => _buildPdfBytes(),
            dpi: 200,
            canChangeOrientation: false,
            canChangePageFormat: false,
            canDebug: false,
            allowSharing: true,
            allowPrinting: true,
            scrollViewDecoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
            ),
            pdfFileName: widget.deps.pdfInvoiceService.buildPdfFileName(invoice),
            pagesBuilder: (context, pages) => ZoomablePdfPages(pages: pages),
          ),
        ),
      ],
    );
  }
}

/// PDF preview pages supporting immediate 2-finger pinch-to-zoom (1x–5x)
/// and double-tap zoom toggle (1x ↔ 2.5x).
class ZoomablePdfPages extends StatefulWidget {
  const ZoomablePdfPages({
    super.key,
    required this.pages,
  });

  final List<PdfPreviewPageData> pages;

  @override
  State<ZoomablePdfPages> createState() => _ZoomablePdfPagesState();
}

class _ZoomablePdfPagesState extends State<ZoomablePdfPages> {
  final _transformationController = TransformationController();
  TapDownDetails? _doubleTapDetails;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _transformationController.addListener(_onTransformChanged);
  }

  @override
  void dispose() {
    _transformationController.removeListener(_onTransformChanged);
    _transformationController.dispose();
    super.dispose();
  }

  void _onTransformChanged() {
    final zoomed = _transformationController.value.getMaxScaleOnAxis() > 1.02;
    if (zoomed != _isZoomed && mounted) {
      setState(() => _isZoomed = zoomed);
    }
  }

  void _handleDoubleTap() {
    if (_transformationController.value.getMaxScaleOnAxis() > 1.05) {
      _transformationController.value = Matrix4.identity();
      return;
    }

    const scale = 2.5;
    final pos = _doubleTapDetails?.localPosition ?? Offset.zero;
    final matrix = Matrix4.identity()
      ..setEntry(0, 0, scale)
      ..setEntry(1, 1, scale)
      ..setEntry(0, 3, -pos.dx * (scale - 1))
      ..setEntry(1, 3, -pos.dy * (scale - 1));
    _transformationController.value = matrix;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (details) => _doubleTapDetails = details,
      onDoubleTap: _handleDoubleTap,
      child: InteractiveViewer(
        transformationController: _transformationController,
        minScale: 1.0,
        maxScale: 5.0,
        panEnabled: true,
        scaleEnabled: true,
        child: SingleChildScrollView(
          physics: _isZoomed
              ? const NeverScrollableScrollPhysics()
              : const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          child: Column(
            children: [
              for (final page in widget.pages)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(4),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.14),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: AspectRatio(
                    aspectRatio: page.aspectRatio,
                    child: Image(image: page.image, fit: BoxFit.contain),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusHeaderBar extends StatelessWidget {
  const _StatusHeaderBar({
    required this.invoice,
    required this.strings,
    required this.busy,
    required this.onFinalize,
    required this.onChangeStatus,
  });

  final Invoice invoice;
  final AppStrings strings;
  final bool busy;
  final VoidCallback onFinalize;
  final ValueChanged<InvoiceStatus> onChangeStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lang = strings.lang;
    return Material(
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    invoice.clientNameSnapshot,
                    style: theme.textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    '${invoice.isCreditNote ? '${invoice.documentType.label(lang)} • ' : ''}'
                    '${invoice.status.label(lang)}  •  '
                    '${MoneyFormatter.formatEuroCents(invoice.totals.grossTotalCents, language: lang)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            if (!invoice.isLocked)
              FilledButton.icon(
                onPressed: busy ? null : onFinalize,
                icon: const Icon(Icons.lock_outline, size: 18),
                label: Text(strings.finalizeButton),
              )
            else
              PopupMenuButton<InvoiceStatus>(
                enabled: !busy,
                initialValue: invoice.status,
                onSelected: onChangeStatus,
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: InvoiceStatus.finalized,
                    child: Text(strings.statusFinalizedOpen),
                  ),
                  PopupMenuItem(
                    value: InvoiceStatus.sent,
                    child: Text(strings.statusMarkSent),
                  ),
                  PopupMenuItem(
                    value: InvoiceStatus.paid,
                    child: Text(strings.statusMarkPaid),
                  ),
                  if (!invoice.isCreditNote &&
                      invoice.status != InvoiceStatus.cancelled)
                    PopupMenuItem(
                      value: InvoiceStatus.cancelled,
                      child: Text(strings.statusCancelled),
                    ),
                ],
                child: Chip(
                  avatar: const Icon(Icons.flag_outlined, size: 16),
                  label: Text(invoice.status.label(lang)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
