import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../app/app_dependencies.dart';
import '../../core/app_strings.dart';
import '../../core/girocode_builder.dart';
import '../../core/ios_theme.dart';
import '../../core/pdf_style.dart';
import '../../core/widgets/keyboard_done_bar.dart';
import '../../data/models/company_profile.dart';
import '../backup/backup_and_security_screen.dart';
import '../help/help_screen.dart';

/// Einstellungen für eigenes Firmenprofil, Briefkopf, Bankdaten und Nummernkreis.
class CompanyProfileScreen extends StatefulWidget {
  const CompanyProfileScreen({
    super.key,
    required this.deps,
  });

  final AppDependencies deps;

  @override
  State<CompanyProfileScreen> createState() => _CompanyProfileScreenState();
}

class _CompanyProfileScreenState extends State<CompanyProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _companyNameCtrl = TextEditingController();
  final _ownerNameCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();
  final _plzCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  final _taxNumberCtrl = TextEditingController();
  final _vatIdCtrl = TextEditingController();
  final _accountHolderCtrl = TextEditingController();
  final _ibanCtrl = TextEditingController();
  final _bicCtrl = TextEditingController();
  final _prefixCtrl = TextEditingController();
  final _nextNrCtrl = TextEditingController();
  final _paymentDaysCtrl = TextEditingController();
  final _introCtrl = TextEditingController();
  final _footerCtrl = TextEditingController();
  final _greetingCtrl = TextEditingController();
  final _signatureCtrl = TextEditingController();
  final _machineNoticeCtrl = TextEditingController();

  bool _isSmallBusiness = false;
  bool _pricesIncludeVat = true;
  bool _includeYear = true;
  bool _showGiroCode = true;
  int _defaultVatRate = 19;
  String? _logoPath;
  bool _showCompanyNameInHeader = false;
  bool _pdfDesignEnabled = true;
  String _pdfFontFamily = PdfFontChoice.rubik.id;
  String _pdfTextColorHex = PdfStyleOptions.defaultTextColorHex;
  String _pdfFooterPrimaryHex = PdfStyleOptions.defaultFooterPrimaryHex;
  String _pdfFooterSecondaryHex = PdfStyleOptions.defaultFooterSecondaryHex;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _companyNameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _streetCtrl.dispose();
    _plzCtrl.dispose();
    _cityCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _websiteCtrl.dispose();
    _taxNumberCtrl.dispose();
    _vatIdCtrl.dispose();
    _accountHolderCtrl.dispose();
    _ibanCtrl.dispose();
    _bicCtrl.dispose();
    _prefixCtrl.dispose();
    _nextNrCtrl.dispose();
    _paymentDaysCtrl.dispose();
    _introCtrl.dispose();
    _footerCtrl.dispose();
    _greetingCtrl.dispose();
    _signatureCtrl.dispose();
    _machineNoticeCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final p = await widget.deps.companyRepository.getProfile();
    if (!mounted) return;
    _companyNameCtrl.text = p.companyName;
    _ownerNameCtrl.text = p.ownerName;
    _streetCtrl.text = p.street;
    _plzCtrl.text = p.postalCode;
    _cityCtrl.text = p.city;
    _emailCtrl.text = p.email;
    _phoneCtrl.text = p.phone;
    _websiteCtrl.text = p.website;
    _taxNumberCtrl.text = p.taxNumber;
    _vatIdCtrl.text = p.vatId;
    _accountHolderCtrl.text = p.bankAccountHolder;
    _ibanCtrl.text = p.iban;
    _bicCtrl.text = p.bic;
    _prefixCtrl.text = p.invoiceNumberPrefix;
    _nextNrCtrl.text = p.nextInvoiceNumber.toString();
    _paymentDaysCtrl.text = p.defaultPaymentDays.toString();
    _introCtrl.text = p.defaultIntroText;
    _footerCtrl.text = p.footerNote;
    _greetingCtrl.text = p.closingGreeting;
    _signatureCtrl.text = p.signatureName;
    _machineNoticeCtrl.text = p.machineGeneratedNotice;
    setState(() {
      _isSmallBusiness = p.isSmallBusiness;
      _pricesIncludeVat = p.pricesIncludeVat;
      _includeYear = p.includeYearInNumber;
      _showGiroCode = p.showGiroCode;
      _defaultVatRate = p.defaultVatRatePercent;
      _logoPath = p.logoPath;
      _showCompanyNameInHeader = p.showCompanyNameInHeader;
      _pdfDesignEnabled = p.pdfDesignEnabled;
      _pdfFontFamily = PdfFontChoice.fromId(p.pdfFontFamily).id;
      _pdfTextColorHex = p.pdfTextColorHex;
      _pdfFooterPrimaryHex = p.pdfFooterPrimaryColorHex;
      _pdfFooterSecondaryHex = p.pdfFooterSecondaryColorHex;
      _loading = false;
    });
  }

  Future<void> _pickLogo() async {
    final picked = await FilePicker.pickFile(type: FileType.image);
    if (picked == null) return;

    final bytes = await picked.readAsBytes();
    final ext = picked.extension != null && picked.extension!.isNotEmpty
        ? '.${picked.extension}'
        : '.png';
    if (kIsWeb) {
      final lower = ext.toLowerCase();
      final mime = lower == '.jpg' || lower == '.jpeg'
          ? 'image/jpeg'
          : (lower == '.webp' ? 'image/webp' : 'image/png');
      final dataUri = UriData.fromBytes(bytes, mimeType: mime).toString();
      if (!mounted) return;
      setState(() => _logoPath = dataUri);
      return;
    }

    final docs = await getApplicationDocumentsDirectory();
    final assetsDir = Directory(p.join(docs.path, 'company_assets'));
    if (!await assetsDir.exists()) {
      await assetsDir.create(recursive: true);
    }
    final targetFile = File(p.join(assetsDir.path, 'company_logo$ext'));
    await targetFile.writeAsBytes(bytes, flush: true);

    if (!mounted) return;
    setState(() => _logoPath = targetFile.path);
  }

  Future<void> _save() async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final profile = CompanyProfile(
        id: 1,
        companyName: _companyNameCtrl.text.trim(),
        ownerName: _ownerNameCtrl.text.trim(),
        street: _streetCtrl.text.trim(),
        postalCode: _plzCtrl.text.trim(),
        city: _cityCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        website: _websiteCtrl.text.trim(),
        taxNumber: _taxNumberCtrl.text.trim(),
        vatId: _vatIdCtrl.text.trim(),
        bankAccountHolder: _accountHolderCtrl.text.trim(),
        iban: _ibanCtrl.text.trim(),
        bic: _bicCtrl.text.trim(),
        logoPath: _logoPath,
        showCompanyNameInHeader: _showCompanyNameInHeader,
        isSmallBusiness: _isSmallBusiness,
        pricesIncludeVat: _pricesIncludeVat,
        defaultVatRatePercent: _defaultVatRate,
        invoiceNumberPrefix: _prefixCtrl.text.trim(),
        includeYearInNumber: _includeYear,
        nextInvoiceNumber: int.tryParse(_nextNrCtrl.text.trim()) ?? 1,
        defaultPaymentDays: int.tryParse(_paymentDaysCtrl.text.trim()) ?? 14,
        defaultIntroText: _introCtrl.text.trim(),
        footerNote: _footerCtrl.text.trim(),
        closingGreeting: _greetingCtrl.text.trim(),
        signatureName: _signatureCtrl.text.trim(),
        machineGeneratedNotice: _machineNoticeCtrl.text.trim(),
        pdfDesignEnabled: _pdfDesignEnabled,
        pdfFontFamily: _pdfFontFamily,
        pdfTextColorHex: _pdfTextColorHex,
        pdfFooterPrimaryColorHex: _pdfFooterPrimaryHex,
        pdfFooterSecondaryColorHex: _pdfFooterSecondaryHex,
        showGiroCode: _showGiroCode,
      );
      await widget.deps.companyRepository.saveProfile(profile);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.deps.strings.profileSaved)),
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
        appBar: AppBar(title: Text(s.profileTitle)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final previewNr = CompanyProfile(
      companyName: _companyNameCtrl.text,
      invoiceNumberPrefix: _prefixCtrl.text,
      includeYearInNumber: _includeYear,
    ).formatInvoiceNumber(int.tryParse(_nextNrCtrl.text) ?? 1);

    final isApple = IosDesignTheme.isApplePlatform(context);
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(s.profileTitle),
        actions: [
          TextButton(
            onPressed: _saving ? null : _save,
            child: Text(s.save),
          ),
        ],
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
                  padding: EdgeInsets.fromLTRB(
                    16,
                    10,
                    16,
                    keyboardOpen ? 16 : (isApple ? 128 : 24),
                  ),
                  children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.appLanguageSection,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<AppLanguage>(
                        segments: [
                          for (final lang in AppLanguage.values)
                            ButtonSegment(
                              value: lang,
                              label: Text(lang.label),
                            ),
                        ],
                        selected: {uiLang},
                        onSelectionChanged: (sel) {
                          widget.deps.setAppLanguage(sel.first);
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: const Icon(Icons.security_outlined),
                title: Text(s.backupSecurityCardTitle),
                subtitle: Text(s.backupSecurityCardSubtitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          BackupAndSecurityScreen(deps: widget.deps),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: ListTile(
                leading: const Icon(Icons.help_outline_rounded),
                title: Text(s.helpCardTitle),
                subtitle: Text(s.helpCardSubtitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => HelpScreen(deps: widget.deps),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            Text(s.senderHeaderSection,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextFormField(
              controller: _companyNameCtrl,
              decoration: InputDecoration(
                labelText: s.companyNameField,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _ownerNameCtrl,
              decoration: InputDecoration(
                labelText: s.ownerNameField,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _streetCtrl,
              decoration: InputDecoration(
                labelText: s.streetField,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _plzCtrl,
                    decoration: InputDecoration(
                      labelText: s.postalShort,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: _cityCtrl,
                    decoration: InputDecoration(
                      labelText: s.cityShort,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _showCompanyNameInHeader,
              onChanged: (v) => setState(() => _showCompanyNameInHeader = v),
              title: Text(s.showCompanyNameInHeaderSwitch),
              subtitle: Text(s.showCompanyNameInHeaderSubtitle),
            ),
            if (!_showCompanyNameInHeader) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickLogo,
                      icon: const Icon(Icons.image_outlined),
                      label: Text(
                        _logoPath == null ? s.pickLogo : s.changeLogo,
                      ),
                    ),
                  ),
                  if (_logoPath != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: s.removeLogo,
                      onPressed: () => setState(() => _logoPath = null),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ],
              ),
            ],
            const SizedBox(height: 20),
            Text(s.footerContactSection,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextFormField(
              controller: _websiteCtrl,
              keyboardType: TextInputType.url,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: s.websiteField,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: s.emailLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: s.phoneLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(s.pdfDesignSection,
                style: Theme.of(context).textTheme.titleMedium),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _pdfDesignEnabled,
              onChanged: (v) => setState(() => _pdfDesignEnabled = v),
              title: Text(s.pdfDesignToggleTitle),
              subtitle: Text(s.pdfDesignToggleSubtitle),
            ),
            if (_pdfDesignEnabled) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _pdfFontFamily,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: s.pdfFontField,
                  border: const OutlineInputBorder(),
                ),
                items: [
                  for (final font in PdfFontChoice.values)
                    DropdownMenuItem(
                      value: font.id,
                      child: Text(
                        '${font.label} – ${font.description}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _pdfFontFamily = v);
                },
              ),
              const SizedBox(height: 12),
              _ColorPickerRow(
                title: s.pdfTextColorLabel,
                presets: PdfStyleOptions.textColorPresets,
                selectedHex: _pdfTextColorHex,
                onSelected: (hex) => setState(() => _pdfTextColorHex = hex),
              ),
              const SizedBox(height: 12),
              _ColorPickerRow(
                title: s.pdfFooterColor1Label,
                presets: PdfStyleOptions.footerColorPresets,
                selectedHex: _pdfFooterPrimaryHex,
                onSelected: (hex) =>
                    setState(() => _pdfFooterPrimaryHex = hex),
              ),
              const SizedBox(height: 12),
              _ColorPickerRow(
                title: s.pdfFooterColor2Label,
                presets: PdfStyleOptions.footerColorPresets,
                selectedHex: _pdfFooterSecondaryHex,
                onSelected: (hex) =>
                    setState(() => _pdfFooterSecondaryHex = hex),
              ),
              const SizedBox(height: 10),
              _FooterPreviewCard(
                title: s.footerPreviewTitle,
                companyLine: CompanyProfile(
                  companyName: _companyNameCtrl.text,
                  ownerName: _ownerNameCtrl.text,
                ).footerCompanyLine,
                contactLine: CompanyProfile(
                  companyName: _companyNameCtrl.text,
                  website: _websiteCtrl.text,
                  email: _emailCtrl.text,
                  phone: _phoneCtrl.text,
                ).footerContactLine,
                primaryHex: _pdfFooterPrimaryHex,
                secondaryHex: _pdfFooterSecondaryHex,
              ),
            ],
            const SizedBox(height: 20),
            Text(s.taxesNumberingSection,
                style: Theme.of(context).textTheme.titleMedium),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _isSmallBusiness,
              onChanged: (v) => setState(() => _isSmallBusiness = v),
              title: Text(s.smallBusinessSwitch),
              subtitle: Text(s.smallBusinessSubtitle),
            ),
            if (!_isSmallBusiness) ...[
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _pricesIncludeVat,
                onChanged: (v) => setState(() => _pricesIncludeVat = v),
                title: Text(s.pricesIncludeVatSwitch),
                subtitle: Text(s.pricesIncludeVatSubtitle),
              ),
              DropdownButtonFormField<int>(
                initialValue: _defaultVatRate,
                decoration: InputDecoration(
                  labelText: s.defaultVatField,
                  border: const OutlineInputBorder(),
                ),
                items: [
                  DropdownMenuItem(value: 19, child: Text(s.tr('19 % MwSt.', '19% VAT'))),
                  DropdownMenuItem(value: 7, child: Text(s.tr('7 % MwSt.', '7% VAT'))),
                  DropdownMenuItem(value: 0, child: Text(s.tr('0 % MwSt.', '0% VAT'))),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _defaultVatRate = v);
                },
              ),
              const SizedBox(height: 10),
            ],
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _taxNumberCtrl,
                    decoration: InputDecoration(
                      labelText: s.taxNumberField,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _vatIdCtrl,
                    decoration: InputDecoration(
                      labelText: s.vatIdField,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _prefixCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: s.prefixField,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _nextNrCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: false,
                      signed: false,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: s.nextNumberField,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _includeYear,
              onChanged: (v) => setState(() => _includeYear = v),
              title: Text(s.includeYearSwitch),
              subtitle: Text(s.nextNumberPreview(previewNr)),
            ),
            const SizedBox(height: 16),
            Text(s.bankPaymentSection,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextFormField(
              controller: _accountHolderCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: s.accountHolderField,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _ibanCtrl,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 \-]' )),
              ],
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'IBAN',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextFormField(
                    controller: _bicCtrl,
                    autocorrect: false,
                    enableSuggestions: false,
                    textCapitalization: TextCapitalization.characters,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 ]')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'BIC',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: _paymentDaysCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: false,
                      signed: false,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                    textInputAction: TextInputAction.done,
                    onChanged: (_) => setState(() {}),
                    onFieldSubmitted: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    decoration: InputDecoration(
                      labelText: s.paymentDaysField,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final days in const [7, 14, 30])
                  ChoiceChip(
                    selected: _paymentDaysCtrl.text.trim() == days.toString(),
                    label: Text(s.paymentDaysPreset(days)),
                    visualDensity: VisualDensity.compact,
                    onSelected: (_) {
                      FocusManager.instance.primaryFocus?.unfocus();
                      setState(() {
                        _paymentDaysCtrl.text = days.toString();
                      });
                    },
                  ),
              ],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _showGiroCode,
              onChanged: (v) => setState(() => _showGiroCode = v),
              title: Text(s.showGiroCodeSwitch),
              subtitle: Text(s.showGiroCodeSubtitle),
            ),
            if (_showGiroCode) ...[
              Builder(
                builder: (context) {
                  final effectiveRecipient =
                      _accountHolderCtrl.text.trim().isNotEmpty
                          ? _accountHolderCtrl.text.trim()
                          : (_ownerNameCtrl.text.trim().isNotEmpty
                              ? _ownerNameCtrl.text.trim()
                              : _companyNameCtrl.text.trim());
                  final readiness = GiroCodeBuilder.checkReadiness(
                    enabled: _showGiroCode,
                    recipientName: effectiveRecipient,
                    iban: _ibanCtrl.text,
                  );
                  final isReady = readiness == GiroCodeReadiness.ready;
                  final color = isReady
                      ? IosDesignTheme.systemGreen
                      : IosDesignTheme.systemOrange;
                  final message = switch (readiness) {
                    GiroCodeReadiness.ready => s.giroCodeStatusReady,
                    GiroCodeReadiness.invalidIban => s.giroCodeStatusInvalidIban,
                    GiroCodeReadiness.missingRecipient =>
                      s.giroCodeStatusMissingRecipient,
                    GiroCodeReadiness.disabled => '',
                  };
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isReady
                              ? Icons.check_circle_outline_rounded
                              : Icons.warning_amber_rounded,
                          size: 16,
                          color: color,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            message,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: color),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 20),
            Text(s.letterTextsSection,
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            TextFormField(
              controller: _introCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: s.introTextField,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _footerCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: s.closingBeforeGreetingField,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _greetingCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: s.greetingField,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _signatureCtrl,
              decoration: InputDecoration(
                labelText: s.signatureField,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _machineNoticeCtrl,
              decoration: InputDecoration(
                labelText: s.machineNoticeField,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(s.saveProfileButton),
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

class _ColorPickerRow extends StatelessWidget {
  const _ColorPickerRow({
    required this.title,
    required this.presets,
    required this.selectedHex,
    required this.onSelected,
  });

  final String title;
  final List<PdfColorPreset> presets;
  final String selectedHex;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in presets)
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => onSelected(preset.hex),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: selectedHex.toUpperCase() == preset.hex
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.outlineVariant,
                      width: selectedHex.toUpperCase() == preset.hex ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: Color(PdfStyleOptions.parseHexArgb(preset.hex)),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(preset.name, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _FooterPreviewCard extends StatelessWidget {
  const _FooterPreviewCard({
    required this.title,
    required this.companyLine,
    required this.contactLine,
    required this.primaryHex,
    required this.secondaryHex,
  });

  final String title;
  final String companyLine;
  final String contactLine;
  final String primaryHex;
  final String secondaryHex;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.labelSmall,
            ),
            const SizedBox(height: 6),
            Text(
              companyLine.isEmpty
                  ? 'FlinkRechnung Inh. Max Mustermann'
                  : companyLine,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(PdfStyleOptions.parseHexArgb(primaryHex)),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              contactLine.isEmpty
                  ? 'www.flinkrechnung.de - info@flinkrechnung.de - 01234 567890'
                  : contactLine,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: Color(PdfStyleOptions.parseHexArgb(secondaryHex)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
