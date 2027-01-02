import '../../core/pdf_style.dart';

/// Company / freelancer profile for letterhead, bank details, and invoice numbering.
class CompanyProfile {
  const CompanyProfile({
    this.id = 1,
    required this.companyName,
    this.ownerName = '',
    this.street = '',
    this.postalCode = '',
    this.city = '',
    this.country = 'Deutschland',
    this.email = '',
    this.phone = '',
    this.website = '',
    this.taxNumber = '',
    this.vatId = '',
    this.iban = '',
    this.bic = '',
    this.bankName = '',
    this.bankAccountHolder = '',
    this.logoPath,
    this.showCompanyNameInHeader = false,
    this.isSmallBusiness = false,
    this.smallBusinessNotice =
        'Gemäß § 19 UStG wird keine Umsatzsteuer berechnet.',
    this.defaultVatRatePercent = 19,
    this.pricesIncludeVat = true,
    this.invoiceNumberPrefix = 'RE-',
    this.includeYearInNumber = true,
    this.nextInvoiceNumber = 1,
    this.invoiceNumberPadding = 4,
    this.defaultPaymentDays = 14,
    this.defaultIntroText =
        'für unsere Leistungen im vergangenen Monat erlauben wir uns folgende Leistungen in Rechnung zu stellen:',
    this.footerNote =
        'Bei Rückfragen stehen wir Ihnen wie gewohnt jederzeit gerne zur Verfügung.',
    this.closingGreeting =
        'Wir bedanken uns für Ihr Vertrauen und verbleiben\nMit freundlichen Grüßen',
    this.signatureName = '',
    this.machineGeneratedNotice =
        'Dieses Schreiben wurde maschinell erstellt und ist ohne Unterschrift gültig.',
    this.pdfDesignEnabled = true,
    this.pdfFontFamily = 'rubik',
    this.pdfTextColorHex = PdfStyleOptions.defaultTextColorHex,
    this.pdfFooterPrimaryColorHex = PdfStyleOptions.defaultFooterPrimaryHex,
    this.pdfFooterSecondaryColorHex = PdfStyleOptions.defaultFooterSecondaryHex,
    this.showGiroCode = true,
  });

  static const String defaultSmallBusinessNotice =
      'Gemäß § 19 UStG wird keine Umsatzsteuer berechnet.';

  final int id;
  final String companyName;
  final String ownerName;
  final String street;
  final String postalCode;
  final String city;
  final String country;
  final String email;
  final String phone;
  final String website;
  final String taxNumber;
  final String vatId;
  final String iban;
  final String bic;
  final String bankName;
  final String bankAccountHolder;
  final String? logoPath;
  final bool showCompanyNameInHeader;
  final bool isSmallBusiness;
  final String smallBusinessNotice;
  final int defaultVatRatePercent;
  final bool pricesIncludeVat;
  final String invoiceNumberPrefix;
  final bool includeYearInNumber;
  final int nextInvoiceNumber;
  final int invoiceNumberPadding;
  final int defaultPaymentDays;
  final String defaultIntroText;
  final String footerNote;
  final String closingGreeting;
  final String signatureName;
  final String machineGeneratedNotice;
  final bool pdfDesignEnabled;
  final String pdfFontFamily;
  final String pdfTextColorHex;
  final String pdfFooterPrimaryColorHex;
  final String pdfFooterSecondaryColorHex;
  final bool showGiroCode;

  /// First footer line with company and owner name (e.g. `FlinkRechnung Inh. Max Mustermann`).
  String get footerCompanyLine {
    final company = companyName.trim();
    final owner = ownerName.trim();
    if (company.isNotEmpty && owner.isNotEmpty) {
      return '$company Inh. $owner';
    }
    return company.isNotEmpty ? company : owner;
  }

  /// Second footer line with contact details (e.g. `www.flinkrechnung.de - info@flinkrechnung.de - 0123...`).
  String get footerContactLine {
    final parts = <String>[
      if (website.trim().isNotEmpty) website.trim(),
      if (email.trim().isNotEmpty) email.trim(),
      if (phone.trim().isNotEmpty) phone.trim(),
    ];
    return parts.join(' - ');
  }

  /// Single-line return sender line above the recipient address (window envelope).
  String get senderOneLine {
    final namePart = ownerName.trim().isNotEmpty
        ? ownerName.trim()
        : companyName.trim();
    final cityPart = '${postalCode.trim()} ${city.trim()}'.trim();
    final parts = <String>[
      if (namePart.isNotEmpty) namePart,
      if (street.trim().isNotEmpty) street.trim(),
      if (cityPart.isNotEmpty) cityPart,
    ];
    return parts.join(', ');
  }

  String get effectiveAccountHolder {
    if (bankAccountHolder.trim().isNotEmpty) return bankAccountHolder.trim();
    if (ownerName.trim().isNotEmpty) return ownerName.trim();
    return companyName.trim();
  }

  String get effectiveSignatureName {
    if (signatureName.trim().isNotEmpty) return signatureName.trim();
    if (companyName.trim().isNotEmpty) return companyName.trim();
    return ownerName.trim();
  }

  /// Formats an invoice number using the current profile numbering scheme.
  String formatInvoiceNumber(int sequenceNumber, {DateTime? date}) {
    final padded = sequenceNumber.toString().padLeft(invoiceNumberPadding, '0');
    if (includeYearInNumber) {
      final year = (date ?? DateTime.now()).year;
      return '$invoiceNumberPrefix$year-$padded';
    }
    return '$invoiceNumberPrefix$padded';
  }

  /// Multi-line formatted sender address.
  String get formattedAddress {
    final lines = <String>[
      if (companyName.trim().isNotEmpty) companyName.trim(),
      if (ownerName.trim().isNotEmpty) ownerName.trim(),
      if (street.trim().isNotEmpty) street.trim(),
      if (postalCode.trim().isNotEmpty || city.trim().isNotEmpty)
        '${postalCode.trim()} ${city.trim()}'.trim(),
      if (country.trim().isNotEmpty && country.trim() != 'Deutschland')
        country.trim(),
    ];
    return lines.join('\n');
  }

  CompanyProfile copyWith({
    int? id,
    String? companyName,
    String? ownerName,
    String? street,
    String? postalCode,
    String? city,
    String? country,
    String? email,
    String? phone,
    String? website,
    String? taxNumber,
    String? vatId,
    String? iban,
    String? bic,
    String? bankName,
    String? bankAccountHolder,
    String? logoPath,
    bool clearLogoPath = false,
    bool? showCompanyNameInHeader,
    bool? isSmallBusiness,
    String? smallBusinessNotice,
    int? defaultVatRatePercent,
    bool? pricesIncludeVat,
    String? invoiceNumberPrefix,
    bool? includeYearInNumber,
    int? nextInvoiceNumber,
    int? invoiceNumberPadding,
    int? defaultPaymentDays,
    String? defaultIntroText,
    String? footerNote,
    String? closingGreeting,
    String? signatureName,
    String? machineGeneratedNotice,
    bool? pdfDesignEnabled,
    String? pdfFontFamily,
    String? pdfTextColorHex,
    String? pdfFooterPrimaryColorHex,
    String? pdfFooterSecondaryColorHex,
    bool? showGiroCode,
  }) {
    return CompanyProfile(
      id: id ?? this.id,
      companyName: companyName ?? this.companyName,
      ownerName: ownerName ?? this.ownerName,
      street: street ?? this.street,
      postalCode: postalCode ?? this.postalCode,
      city: city ?? this.city,
      country: country ?? this.country,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      website: website ?? this.website,
      taxNumber: taxNumber ?? this.taxNumber,
      vatId: vatId ?? this.vatId,
      iban: iban ?? this.iban,
      bic: bic ?? this.bic,
      bankName: bankName ?? this.bankName,
      bankAccountHolder: bankAccountHolder ?? this.bankAccountHolder,
      logoPath: clearLogoPath ? null : (logoPath ?? this.logoPath),
      showCompanyNameInHeader:
          showCompanyNameInHeader ?? this.showCompanyNameInHeader,
      isSmallBusiness: isSmallBusiness ?? this.isSmallBusiness,
      smallBusinessNotice: smallBusinessNotice ?? this.smallBusinessNotice,
      defaultVatRatePercent:
          defaultVatRatePercent ?? this.defaultVatRatePercent,
      pricesIncludeVat: pricesIncludeVat ?? this.pricesIncludeVat,
      invoiceNumberPrefix: invoiceNumberPrefix ?? this.invoiceNumberPrefix,
      includeYearInNumber: includeYearInNumber ?? this.includeYearInNumber,
      nextInvoiceNumber: nextInvoiceNumber ?? this.nextInvoiceNumber,
      invoiceNumberPadding: invoiceNumberPadding ?? this.invoiceNumberPadding,
      defaultPaymentDays: defaultPaymentDays ?? this.defaultPaymentDays,
      defaultIntroText: defaultIntroText ?? this.defaultIntroText,
      footerNote: footerNote ?? this.footerNote,
      closingGreeting: closingGreeting ?? this.closingGreeting,
      signatureName: signatureName ?? this.signatureName,
      machineGeneratedNotice:
          machineGeneratedNotice ?? this.machineGeneratedNotice,
      pdfDesignEnabled: pdfDesignEnabled ?? this.pdfDesignEnabled,
      pdfFontFamily: pdfFontFamily ?? this.pdfFontFamily,
      pdfTextColorHex: pdfTextColorHex ?? this.pdfTextColorHex,
      pdfFooterPrimaryColorHex:
          pdfFooterPrimaryColorHex ?? this.pdfFooterPrimaryColorHex,
      pdfFooterSecondaryColorHex:
          pdfFooterSecondaryColorHex ?? this.pdfFooterSecondaryColorHex,
      showGiroCode: showGiroCode ?? this.showGiroCode,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'company_name': companyName,
      'owner_name': ownerName,
      'street': street,
      'postal_code': postalCode,
      'city': city,
      'country': country,
      'email': email,
      'phone': phone,
      'website': website,
      'tax_number': taxNumber,
      'vat_id': vatId,
      'iban': iban,
      'bic': bic,
      'bank_name': bankName,
      'bank_account_holder': bankAccountHolder,
      'logo_path': logoPath,
      'show_company_name_in_header': showCompanyNameInHeader ? 1 : 0,
      'is_small_business': isSmallBusiness ? 1 : 0,
      'small_business_notice': smallBusinessNotice,
      'default_vat_rate_percent': defaultVatRatePercent,
      'prices_include_vat': pricesIncludeVat ? 1 : 0,
      'invoice_number_prefix': invoiceNumberPrefix,
      'include_year_in_number': includeYearInNumber ? 1 : 0,
      'next_invoice_number': nextInvoiceNumber,
      'invoice_number_padding': invoiceNumberPadding,
      'default_payment_days': defaultPaymentDays,
      'default_intro_text': defaultIntroText,
      'footer_note': footerNote,
      'closing_greeting': closingGreeting,
      'signature_name': signatureName,
      'machine_generated_notice': machineGeneratedNotice,
      'pdf_design_enabled': pdfDesignEnabled ? 1 : 0,
      'pdf_font_family': pdfFontFamily,
      'pdf_text_color_hex': pdfTextColorHex,
      'pdf_footer_primary_color_hex': pdfFooterPrimaryColorHex,
      'pdf_footer_secondary_color_hex': pdfFooterSecondaryColorHex,
      'show_giro_code': showGiroCode ? 1 : 0,
    };
  }

  factory CompanyProfile.fromMap(Map<String, Object?> map) {
    return CompanyProfile(
      id: (map['id'] as int?) ?? 1,
      companyName: (map['company_name'] as String?) ?? '',
      ownerName: (map['owner_name'] as String?) ?? '',
      street: (map['street'] as String?) ?? '',
      postalCode: (map['postal_code'] as String?) ?? '',
      city: (map['city'] as String?) ?? '',
      country: (map['country'] as String?) ?? 'Deutschland',
      email: (map['email'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      website: (map['website'] as String?) ?? '',
      taxNumber: (map['tax_number'] as String?) ?? '',
      vatId: (map['vat_id'] as String?) ?? '',
      iban: (map['iban'] as String?) ?? '',
      bic: (map['bic'] as String?) ?? '',
      bankName: (map['bank_name'] as String?) ?? '',
      bankAccountHolder: (map['bank_account_holder'] as String?) ?? '',
      logoPath: map['logo_path'] as String?,
      showCompanyNameInHeader:
          ((map['show_company_name_in_header'] as int?) ?? 0) == 1,
      isSmallBusiness: ((map['is_small_business'] as int?) ?? 0) == 1,
      smallBusinessNotice:
          (map['small_business_notice'] as String?) ?? defaultSmallBusinessNotice,
      defaultVatRatePercent: (map['default_vat_rate_percent'] as int?) ?? 19,
      pricesIncludeVat: ((map['prices_include_vat'] as int?) ?? 1) == 1,
      invoiceNumberPrefix: (map['invoice_number_prefix'] as String?) ?? 'RE-',
      includeYearInNumber: ((map['include_year_in_number'] as int?) ?? 1) == 1,
      nextInvoiceNumber: (map['next_invoice_number'] as int?) ?? 1,
      invoiceNumberPadding: (map['invoice_number_padding'] as int?) ?? 4,
      defaultPaymentDays: (map['default_payment_days'] as int?) ?? 14,
      defaultIntroText: (map['default_intro_text'] as String?) ??
          'für unsere Leistungen im vergangenen Monat erlauben wir uns folgende Leistungen in Rechnung zu stellen:',
      footerNote: (map['footer_note'] as String?) ?? '',
      closingGreeting: (map['closing_greeting'] as String?) ??
          'Wir bedanken uns für Ihr Vertrauen und verbleiben\nMit freundlichen Grüßen',
      signatureName: (map['signature_name'] as String?) ?? '',
      machineGeneratedNotice: (map['machine_generated_notice'] as String?) ??
          'Dieses Schreiben wurde maschinell erstellt und ist ohne Unterschrift gültig.',
      pdfDesignEnabled: ((map['pdf_design_enabled'] as int?) ?? 1) == 1,
      pdfFontFamily: (map['pdf_font_family'] as String?) ?? 'rubik',
      pdfTextColorHex: (map['pdf_text_color_hex'] as String?) ??
          PdfStyleOptions.defaultTextColorHex,
      pdfFooterPrimaryColorHex:
          (map['pdf_footer_primary_color_hex'] as String?) ??
              PdfStyleOptions.defaultFooterPrimaryHex,
      pdfFooterSecondaryColorHex:
          (map['pdf_footer_secondary_color_hex'] as String?) ??
              PdfStyleOptions.defaultFooterSecondaryHex,
      showGiroCode: ((map['show_giro_code'] as int?) ?? 1) == 1,
    );
  }
}
