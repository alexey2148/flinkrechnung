import 'dart:developer' as developer;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_dependencies.dart';
import '../../core/app_strings.dart';
import '../../core/invoice_calculator.dart';
import '../../core/ios_theme.dart';
import '../../core/money.dart';
import '../../core/widgets/keyboard_done_bar.dart';
import '../../core/widgets/salutation_field.dart';
import '../../data/models/client.dart';
import '../../data/models/company_profile.dart';
import '../../data/models/invoice.dart';
import '../../data/models/invoice_item.dart';
import '../../data/models/service_template.dart';
import 'invoice_pdf_screen.dart';

/// Schnelle Erfassung oder Bearbeitung eines Rechnungsentwurfs.
class InvoiceEditorScreen extends StatefulWidget {
  const InvoiceEditorScreen({
    super.key,
    required this.deps,
    this.existingDraft,
  });

  final AppDependencies deps;
  final Invoice? existingDraft;

  @override
  State<InvoiceEditorScreen> createState() => _InvoiceEditorScreenState();
}

class _InvoiceEditorScreenState extends State<InvoiceEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _clientNameCtrl = TextEditingController();
  final _salutationCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();
  final _postalCityCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _introCtrl = TextEditingController();
  final _outroCtrl = TextEditingController();

  CompanyProfile? _profile;
  List<Client> _clients = [];
  List<ServiceTemplate> _templates = [];
  int? _selectedClientId;
  bool _saveNewClient = true;
  late AppLanguage _invoiceLanguage;
  late DateTime _issueDate;
  late DateTime _dueDate;
  List<InvoiceItem> _items = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final draft = widget.existingDraft;
    _invoiceLanguage = draft?.language ?? widget.deps.languageNotifier.value;
    _issueDate = draft?.issueDate ?? DateTime.now();
    _dueDate = draft?.dueDate ?? DateTime.now().add(const Duration(days: 14));
    _loadInitialData();
  }

  @override
  void dispose() {
    _clientNameCtrl.dispose();
    _salutationCtrl.dispose();
    _streetCtrl.dispose();
    _postalCityCtrl.dispose();
    _emailCtrl.dispose();
    _introCtrl.dispose();
    _outroCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    final profile = await widget.deps.companyRepository.getProfile();
    final clients = await widget.deps.clientRepository.listClients();
    final templates = await widget.deps.templateRepository.listTemplates();

    if (!mounted) return;
    final draft = widget.existingDraft;
    if (draft != null) {
      _selectedClientId = draft.clientId;
      _saveNewClient = false;
      _clientNameCtrl.text = draft.clientNameSnapshot;
      _salutationCtrl.text = draft.clientSalutationSnapshot;
      final addressLines = draft.clientAddressSnapshot
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      if (addressLines.isNotEmpty) {
        _streetCtrl.text = addressLines.first;
      }
      if (addressLines.length > 1) {
        _postalCityCtrl.text = addressLines.sublist(1).join(', ');
      }
      _emailCtrl.text = draft.clientEmailSnapshot;
      _introCtrl.text = draft.introText;
      _outroCtrl.text = draft.outroText;
      _items = List<InvoiceItem>.from(draft.items);
    } else {
      _salutationCtrl.text = _invoiceLanguage == AppLanguage.en
          ? 'Dear Sir or Madam'
          : 'Sehr geehrte Damen und Herren';
      _introCtrl.text = _invoiceLanguage == AppLanguage.en
          ? 'please find below our invoice for the services provided in the past month:'
          : profile.defaultIntroText;
      _outroCtrl.text = _invoiceLanguage == AppLanguage.en
          ? 'Should you have any questions, please feel free to contact us at any time.'
          : profile.footerNote;
      _dueDate = _issueDate.add(Duration(days: profile.defaultPaymentDays));
    }

    setState(() {
      _profile = profile;
      _clients = clients;
      _templates = templates;
      _loading = false;
    });
  }

  void _applyClient(Client client) {
    final postalCity =
        '${client.postalCode.trim()} ${client.city.trim()}'.trim();
    setState(() {
      _selectedClientId = client.id;
      _saveNewClient = false;
      _clientNameCtrl.text = client.name;
      _salutationCtrl.text = client.salutation;
      _streetCtrl.text = client.street.trim();
      _postalCityCtrl.text = postalCity;
      _emailCtrl.text = client.email;
    });
  }

  void _setInvoiceLanguage(AppLanguage newLang) {
    if (newLang == _invoiceLanguage) return;
    const deIntroDefault =
        'für unsere Leistungen im vergangenen Monat erlauben wir uns folgende Leistungen in Rechnung zu stellen:';
    const enIntroDefault =
        'please find below our invoice for the services provided in the past month:';
    const deOutroDefault =
        'Bei Rückfragen stehen wir Ihnen wie gewohnt jederzeit gerne zur Verfügung.';
    const enOutroDefault =
        'Should you have any questions, please feel free to contact us at any time.';

    final profileIntro = _profile?.defaultIntroText.trim() ?? deIntroDefault;
    final profileOutro = _profile?.footerNote.trim() ?? deOutroDefault;

    if (newLang == AppLanguage.en) {
      if (_introCtrl.text.trim() == profileIntro ||
          _introCtrl.text.trim() == deIntroDefault) {
        _introCtrl.text = enIntroDefault;
      }
      if (_outroCtrl.text.trim() == profileOutro ||
          _outroCtrl.text.trim() == deOutroDefault) {
        _outroCtrl.text = enOutroDefault;
      }
    } else {
      if (_introCtrl.text.trim() == enIntroDefault) {
        _introCtrl.text = profileIntro;
      }
      if (_outroCtrl.text.trim() == enOutroDefault) {
        _outroCtrl.text = profileOutro;
      }
    }

    setState(() => _invoiceLanguage = newLang);
  }

  Future<void> _pickClientDialog() async {
    final s = widget.deps.strings;
    if (_clients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.noSavedClientsYet),
        ),
      );
      return;
    }

    final picked = await showModalBottomSheet<Client>(
      context: context,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: Text(
              s.chooseClientTitle,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          for (final client in _clients)
            ListTile(
              title: Text(client.name),
              subtitle: Text(
                [client.salutation, client.city]
                    .where((s) => s.trim().isNotEmpty)
                    .join(' • '),
              ),
              onTap: () => Navigator.of(context).pop(client),
            ),
        ],
      ),
    );

    if (picked != null) {
      _applyClient(picked);
    }
  }

  Future<void> _addFromTemplate() async {
    if (_templates.isEmpty) {
      await _openItemDialog();
      return;
    }

    final picked = await showModalBottomSheet<ServiceTemplate>(
      context: context,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: Text(
              widget.deps.strings.addFromTemplateTitle,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          for (final t in _templates)
            ListTile(
              title: Text(t.title),
              subtitle: Text(
                '${MoneyFormatter.formatEuroCents(t.unitPriceCents)} / ${t.unit}',
              ),
              onTap: () => Navigator.of(context).pop(t),
            ),
        ],
      ),
    );

    if (picked != null) {
      setState(() {
        _items.add(
          InvoiceItem(
            position: _items.length + 1,
            title: picked.title,
            description: picked.description,
            quantity: 1,
            unit: picked.unit,
            unitPriceCents: picked.unitPriceCents,
            vatRatePercent: (_profile?.isSmallBusiness ?? false)
                ? 0
                : picked.vatRatePercent,
          ),
        );
      });
    }
  }

  Future<void> _openItemDialog({int? editIndex}) async {
    final existing = editIndex != null ? _items[editIndex] : null;
    final defaultVat = (_profile?.isSmallBusiness ?? false)
        ? 0
        : (_profile?.defaultVatRatePercent ?? 19);

    final result = await showDialog<InvoiceItem>(
      context: context,
      builder: (context) => _InvoiceItemDialog(
        initialItem: existing,
        defaultVatRatePercent: defaultVat,
        isSmallBusiness: _profile?.isSmallBusiness ?? false,
        pricesIncludeVat: _profile?.pricesIncludeVat ?? true,
        strings: widget.deps.strings,
        invoiceLanguage: _invoiceLanguage,
      ),
    );

    if (result != null) {
      setState(() {
        if (editIndex != null) {
          _items[editIndex] = result.copyWith(position: editIndex + 1);
        } else {
          _items.add(result.copyWith(position: _items.length + 1));
        }
      });
    }
  }

  Future<void> _pickDate({required bool isIssueDate}) async {
    final initial = isIssueDate ? _issueDate : _dueDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        if (isIssueDate) {
          _issueDate = picked;
          final paymentDays = _profile?.defaultPaymentDays ?? 14;
          _dueDate = picked.add(Duration(days: paymentDays));
        } else {
          _dueDate = picked;
        }
      });
    }
  }

  Future<void> _save({required bool finalize}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final s = widget.deps.strings;
    if (!_formKey.currentState!.validate()) return;
    if (finalize && _items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.addAtLeastOneItem),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final profile = _profile!;
      final now = DateTime.now();
      final clientName = _clientNameCtrl.text.trim();
      final salutation = _salutationCtrl.text.trim();
      final street = _streetCtrl.text.trim();
      final postalCity = _postalCityCtrl.text.trim();
      final email = _emailCtrl.text.trim();

      var effectiveClientId = _selectedClientId;
      if (effectiveClientId == null && _saveNewClient) {
        final (plz, city) = Client.splitPostalAndCity(postalCity);
        final createdClient = await widget.deps.clientRepository.insert(
          Client(
            name: clientName,
            salutation: salutation,
            street: street,
            postalCode: plz,
            city: city,
            email: email,
            createdAt: now,
            updatedAt: now,
          ),
        );
        effectiveClientId = createdClient.id;
      }

      final addressLines = <String>[
        if (street.isNotEmpty) street,
        if (postalCity.isNotEmpty) postalCity,
      ];

      final draft = Invoice(
        id: widget.existingDraft?.id,
        clientId: effectiveClientId,
        clientNameSnapshot: clientName,
        clientSalutationSnapshot: salutation,
        clientAddressSnapshot: addressLines.join('\n'),
        clientEmailSnapshot: email,
        isSmallBusinessSnapshot: profile.isSmallBusiness,
        smallBusinessNoticeSnapshot:
            profile.isSmallBusiness ? profile.smallBusinessNotice : '',
        pricesIncludeVatSnapshot: profile.pricesIncludeVat,
        issueDate: _issueDate,
        dueDate: _dueDate,
        language: _invoiceLanguage,
        introText: _introCtrl.text.trim(),
        outroText: _outroCtrl.text.trim(),
        items: _items,
        createdAt: widget.existingDraft?.createdAt ?? now,
        updatedAt: now,
      );

      final savedDraft = widget.existingDraft == null
          ? await widget.deps.invoiceRepository.createDraft(draft)
          : await widget.deps.invoiceRepository.updateDraft(draft);

      if (!finalize) {
        if (!mounted) return;
        Navigator.of(context).pop(true);
        return;
      }

      final finalized = await widget.deps.invoiceRepository.finalizeInvoice(
        savedDraft.id!,
      );
      final pdfFile = await widget.deps.pdfInvoiceService.saveInvoicePdf(
        invoice: finalized,
        profile: profile,
      );
      await widget.deps.invoiceRepository.setPdfPath(
        finalized.id!,
        pdfFile.path,
      );

      if (!mounted) return;
      await Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => InvoicePdfScreen(
            deps: widget.deps,
            invoiceId: finalized.id!,
          ),
        ),
      );
    } on Exception catch (e, st) {
      developer.log('Save invoice failed', name: 'InvoiceEditor', error: e, stackTrace: st);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.saveFailed)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.deps.strings;
    final uiLang = s.lang;

    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: Text(s.newInvoice)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final isSmallBusiness = _profile?.isSmallBusiness ?? false;
    final pricesIncludeVat = _profile?.pricesIncludeVat ?? true;
    final totals = InvoiceCalculator.calculateInvoice(
      _items,
      isSmallBusiness: isSmallBusiness,
      pricesIncludeVat: pricesIncludeVat,
    );

    final isApple = IosDesignTheme.isApplePlatform(context);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existingDraft == null ? s.newInvoice : s.editDraftTitle,
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: Form(
                key: _formKey,
                child: ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.all(16),
                  children: [
            Text(
              s.invoiceLanguageLabel,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            SegmentedButton<AppLanguage>(
              segments: [
                for (final lang in AppLanguage.values)
                  ButtonSegment(
                    value: lang,
                    label: Text(lang.label),
                  ),
              ],
              selected: {_invoiceLanguage},
              onSelectionChanged: (sel) => _setInvoiceLanguage(sel.first),
            ),
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  s.clientRecipientSection,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                TextButton.icon(
                  onPressed: _pickClientDialog,
                  icon: const Icon(Icons.people_outline, size: 18),
                  label: Text(s.chooseFromList),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _clientNameCtrl,
              decoration: InputDecoration(
                labelText: s.clientNameField,
                border: const OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? s.pleaseEnterName : null,
            ),
            const SizedBox(height: 12),
            SalutationField(
              nameController: _clientNameCtrl,
              salutationController: _salutationCtrl,
              language: _invoiceLanguage,
              uiLanguage: uiLang,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _streetCtrl,
              decoration: InputDecoration(
                labelText: s.streetField,
                hintText: 'Musterstraße 12',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _postalCityCtrl,
              decoration: InputDecoration(
                labelText: s.postalCityField,
                hintText: '12345 Musterstadt',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: s.emailOptionalField,
                border: const OutlineInputBorder(),
              ),
            ),
            if (_selectedClientId == null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _saveNewClient,
                onChanged: (v) => setState(() => _saveNewClient = v),
                title: Text(s.saveNewClientSwitch),
                subtitle: Text(s.saveNewClientSubtitle),
              ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    onPressed: () => _pickDate(isIssueDate: true),
                    icon: const Icon(Icons.calendar_today, size: 16),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        s.dateButtonLabel(
                          MoneyFormatter.formatDate(_issueDate, language: uiLang),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    onPressed: () => _pickDate(isIssueDate: false),
                    icon: const Icon(Icons.event_available, size: 16),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        s.dueButtonLabel(
                          MoneyFormatter.formatDate(_dueDate, language: uiLang),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Text(
                  s.itemsSection,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (_templates.isNotEmpty)
                      TextButton.icon(
                        onPressed: _addFromTemplate,
                        icon: const Icon(Icons.bookmarks_outlined, size: 18),
                        label: Text(s.templateButton),
                      ),
                    FilledButton.tonalIcon(
                      onPressed: () => _openItemDialog(),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(s.positionButton),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_items.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(s.noItemsHint),
                ),
              )
            else
              for (var i = 0; i < _items.length; i++)
                Card(
                  child: ListTile(
                    title: Text(_items[i].title),
                    subtitle: Text(
                      [
                        '${MoneyFormatter.formatQuantity(_items[i].quantity, language: uiLang)} ${_items[i].unit} × ${MoneyFormatter.formatEuroCents(_items[i].unitPriceCents, language: uiLang)}',
                        if (_items[i].description.trim().isNotEmpty)
                          _items[i].description.trim(),
                      ].join('\n'),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          MoneyFormatter.formatEuroCents(
                            (() {
                              final line = InvoiceCalculator.calculateItem(
                                _items[i],
                                isSmallBusiness: isSmallBusiness,
                                pricesIncludeVat: pricesIncludeVat,
                              );
                              return (!isSmallBusiness && pricesIncludeVat)
                                  ? line.grossCents
                                  : line.netCents;
                            })(),
                            language: uiLang,
                          ),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () {
                            setState(() => _items.removeAt(i));
                          },
                        ),
                      ],
                    ),
                    onTap: () => _openItemDialog(editIndex: i),
                  ),
                ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _introCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: s.introTextField,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _outroCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: s.outroTextField,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              color: Theme.of(context).colorScheme.primaryContainer.withValues(
                    alpha: 0.4,
                  ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(child: Text(s.netAmountLabel)),
                        const SizedBox(width: 8),
                        Text(
                          MoneyFormatter.formatEuroCents(
                            totals.netTotalCents,
                            language: uiLang,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            isSmallBusiness
                                ? s.vatSmallBusinessLabel
                                : (pricesIncludeVat
                                    ? s.vatIncludedTotalLabel
                                    : s.vatTotalLabel),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          MoneyFormatter.formatEuroCents(
                            totals.vatTotalCents,
                            language: uiLang,
                          ),
                        ),
                      ],
                    ),
                    const Divider(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            s.grossTotalLabel,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          MoneyFormatter.formatEuroCents(
                            totals.grossTotalCents,
                            language: uiLang,
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => _save(finalize: false),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(s.saveDraftButton),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _saving ? null : () => _save(finalize: true),
                    icon: const Icon(Icons.picture_as_pdf),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(s.finalizeAndPdfButton),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
          if (isApple && keyboardOpen)
            KeyboardDoneBar(doneLabel: s.doneButton),
        ],
      ),
    );
  }
}

class _InvoiceItemDialog extends StatefulWidget {
  const _InvoiceItemDialog({
    this.initialItem,
    required this.defaultVatRatePercent,
    required this.isSmallBusiness,
    required this.pricesIncludeVat,
    required this.strings,
    required this.invoiceLanguage,
  });

  final InvoiceItem? initialItem;
  final int defaultVatRatePercent;
  final bool isSmallBusiness;
  final bool pricesIncludeVat;
  final AppStrings strings;
  final AppLanguage invoiceLanguage;

  @override
  State<_InvoiceItemDialog> createState() => _InvoiceItemDialogState();
}

class _InvoiceItemDialogState extends State<_InvoiceItemDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _unitCtrl;
  late final TextEditingController _priceCtrl;
  late int _vatRate;

  @override
  void initState() {
    super.initState();
    final item = widget.initialItem;
    final isEn = widget.invoiceLanguage == AppLanguage.en;
    _titleCtrl = TextEditingController(
      text: item?.title ??
          (isEn ? 'Sample Service' : 'Musterleistung'),
    );
    _descCtrl = TextEditingController(text: item?.description ?? '');
    _qtyCtrl = TextEditingController(
      text: item != null ? MoneyFormatter.formatQuantity(item.quantity) : '1',
    );
    _unitCtrl = TextEditingController(
      text: item?.unit ?? (isEn ? 'Hours' : 'Stunden'),
    );
    _priceCtrl = TextEditingController(
      text: item != null
          ? (item.unitPriceCents / 100.0).toStringAsFixed(2).replaceAll('.', ',')
          : '50,00',
    );
    _vatRate = widget.isSmallBusiness
        ? 0
        : (item?.vatRatePercent ?? widget.defaultVatRatePercent);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _qtyCtrl.dispose();
    _unitCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  double? _parseNumber(String raw) {
    final cleaned = raw.trim().replaceAll(',', '.');
    return double.tryParse(cleaned);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.strings;
    return AlertDialog(
      title: Text(
        widget.initialItem == null ? s.addItemTitle : s.editItemTitle,
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleCtrl,
                decoration: InputDecoration(labelText: s.itemTitleField),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? s.itemTitleRequired
                    : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _descCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: s.itemDescField,
                  hintText: s.tr(
                    'z. B. Zeitraum oder Projektdetails',
                    'e.g. Dates or project details',
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _qtyCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(labelText: s.itemQtyField),
                      validator: (v) {
                        final n = _parseNumber(v ?? '');
                        return (n == null || n <= 0) ? s.invalidValue : null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextFormField(
                      controller: _unitCtrl,
                      decoration: InputDecoration(labelText: s.itemUnitField),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _priceCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: s.itemPriceFieldFor(
                    pricesIncludeVat:
                        !widget.isSmallBusiness && widget.pricesIncludeVat,
                  ),
                ),
                validator: (v) {
                  final n = _parseNumber(v ?? '');
                  return (n == null || n < 0) ? s.invalidValue : null;
                },
              ),
              if (!widget.isSmallBusiness) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: _vatRate,
                  decoration: InputDecoration(labelText: s.vatRateField),
                  items: [
                    DropdownMenuItem(value: 19, child: Text(s.tr('19 % MwSt.', '19% VAT'))),
                    DropdownMenuItem(value: 7, child: Text(s.tr('7 % MwSt.', '7% VAT'))),
                    DropdownMenuItem(value: 0, child: Text(s.tr('0 % MwSt.', '0% VAT'))),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _vatRate = v);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.cancel),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            final qty = _parseNumber(_qtyCtrl.text)!;
            final priceEuro = _parseNumber(_priceCtrl.text)!;
            Navigator.of(context).pop(
              InvoiceItem(
                id: widget.initialItem?.id,
                invoiceId: widget.initialItem?.invoiceId,
                position: widget.initialItem?.position ?? 1,
                title: _titleCtrl.text.trim(),
                description: _descCtrl.text.trim(),
                quantity: qty,
                unit: _unitCtrl.text.trim().isEmpty
                    ? (widget.invoiceLanguage == AppLanguage.en ? 'pcs' : 'Stk.')
                    : _unitCtrl.text.trim(),
                unitPriceCents: MoneyFormatter.roundHalfUp(priceEuro * 100),
                vatRatePercent: widget.isSmallBusiness ? 0 : _vatRate,
              ),
            );
          },
          child: Text(s.apply),
        ),
      ],
    );
  }
}
