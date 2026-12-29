import '../../core/app_strings.dart';
import '../../core/invoice_calculator.dart';
import 'invoice_item.dart';

/// Invoice lifecycle status.
enum InvoiceStatus {
  draft('draft', 'Entwurf', 'Draft'),
  finalized('finalized', 'Erstellt', 'Finalized'),
  sent('sent', 'Versendet', 'Sent'),
  paid('paid', 'Bezahlt', 'Paid'),
  cancelled('cancelled', 'Storniert', 'Cancelled');

  const InvoiceStatus(this.dbValue, this.labelDe, this.labelEn);

  final String dbValue;
  final String labelDe;
  final String labelEn;

  String label(AppLanguage language) =>
      language == AppLanguage.en ? labelEn : labelDe;

  /// Once an invoice is finalized, amounts and invoice number are locked.
  bool get isLocked => this != InvoiceStatus.draft;

  static InvoiceStatus fromDbValue(String value) {
    return InvoiceStatus.values.firstWhere(
      (s) => s.dbValue == value,
      orElse: () => InvoiceStatus.draft,
    );
  }
}

/// Document type: regular invoice or credit note / cancellation invoice.
enum InvoiceDocumentType {
  invoice('invoice', 'Rechnung', 'Invoice'),
  creditNote('credit_note', 'Gutschrift', 'Credit Note');

  const InvoiceDocumentType(this.dbValue, this.labelDe, this.labelEn);

  final String dbValue;
  final String labelDe;
  final String labelEn;

  String label(AppLanguage language) =>
      language == AppLanguage.en ? labelEn : labelDe;

  static InvoiceDocumentType fromDbValue(String? value) {
    return InvoiceDocumentType.values.firstWhere(
      (t) => t.dbValue == value,
      orElse: () => InvoiceDocumentType.invoice,
    );
  }
}

/// Invoice with immutable client snapshots after finalization.
class Invoice {
  const Invoice({
    this.id,
    this.invoiceNumber,
    this.documentType = InvoiceDocumentType.invoice,
    this.referenceInvoiceId,
    this.referenceInvoiceNumber,
    this.clientId,
    required this.clientNameSnapshot,
    this.clientSalutationSnapshot = 'Sehr geehrte Damen und Herren',
    this.clientAddressSnapshot = '',
    this.clientEmailSnapshot = '',
    this.isSmallBusinessSnapshot = false,
    this.smallBusinessNoticeSnapshot = '',
    this.pricesIncludeVatSnapshot = true,
    required this.issueDate,
    this.serviceDateFrom,
    this.serviceDateTo,
    required this.dueDate,
    this.status = InvoiceStatus.draft,
    this.language = AppLanguage.de,
    this.introText = '',
    this.outroText = '',
    this.pdfPath,
    this.items = const [],
    required this.createdAt,
    required this.updatedAt,
    this.finalizedAt,
  });

  final int? id;
  final String? invoiceNumber;
  final InvoiceDocumentType documentType;
  final int? referenceInvoiceId;
  final String? referenceInvoiceNumber;
  final int? clientId;
  final String clientNameSnapshot;
  final String clientSalutationSnapshot;
  final String clientAddressSnapshot;
  final String clientEmailSnapshot;
  final bool isSmallBusinessSnapshot;
  final String smallBusinessNoticeSnapshot;
  final bool pricesIncludeVatSnapshot;
  final DateTime issueDate;
  final DateTime? serviceDateFrom;
  final DateTime? serviceDateTo;
  final DateTime dueDate;
  final InvoiceStatus status;
  final AppLanguage language;
  final String introText;
  final String outroText;
  final String? pdfPath;
  final List<InvoiceItem> items;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? finalizedAt;

  bool get isLocked => status.isLocked;
  bool get isCreditNote => documentType == InvoiceDocumentType.creditNote;

  InvoiceTotals get totals => InvoiceCalculator.calculateInvoice(
        items,
        isSmallBusiness: isSmallBusinessSnapshot,
        pricesIncludeVat: pricesIncludeVatSnapshot,
      );

  Invoice copyWith({
    int? id,
    String? invoiceNumber,
    bool clearInvoiceNumber = false,
    InvoiceDocumentType? documentType,
    int? referenceInvoiceId,
    String? referenceInvoiceNumber,
    int? clientId,
    String? clientNameSnapshot,
    String? clientSalutationSnapshot,
    String? clientAddressSnapshot,
    String? clientEmailSnapshot,
    bool? isSmallBusinessSnapshot,
    String? smallBusinessNoticeSnapshot,
    bool? pricesIncludeVatSnapshot,
    DateTime? issueDate,
    DateTime? serviceDateFrom,
    DateTime? serviceDateTo,
    DateTime? dueDate,
    InvoiceStatus? status,
    AppLanguage? language,
    String? introText,
    String? outroText,
    String? pdfPath,
    List<InvoiceItem>? items,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? finalizedAt,
  }) {
    return Invoice(
      id: id ?? this.id,
      invoiceNumber:
          clearInvoiceNumber ? null : (invoiceNumber ?? this.invoiceNumber),
      documentType: documentType ?? this.documentType,
      referenceInvoiceId: referenceInvoiceId ?? this.referenceInvoiceId,
      referenceInvoiceNumber:
          referenceInvoiceNumber ?? this.referenceInvoiceNumber,
      clientId: clientId ?? this.clientId,
      clientNameSnapshot: clientNameSnapshot ?? this.clientNameSnapshot,
      clientSalutationSnapshot:
          clientSalutationSnapshot ?? this.clientSalutationSnapshot,
      clientAddressSnapshot:
          clientAddressSnapshot ?? this.clientAddressSnapshot,
      clientEmailSnapshot: clientEmailSnapshot ?? this.clientEmailSnapshot,
      isSmallBusinessSnapshot:
          isSmallBusinessSnapshot ?? this.isSmallBusinessSnapshot,
      smallBusinessNoticeSnapshot:
          smallBusinessNoticeSnapshot ?? this.smallBusinessNoticeSnapshot,
      pricesIncludeVatSnapshot:
          pricesIncludeVatSnapshot ?? this.pricesIncludeVatSnapshot,
      issueDate: issueDate ?? this.issueDate,
      serviceDateFrom: serviceDateFrom ?? this.serviceDateFrom,
      serviceDateTo: serviceDateTo ?? this.serviceDateTo,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      language: language ?? this.language,
      introText: introText ?? this.introText,
      outroText: outroText ?? this.outroText,
      pdfPath: pdfPath ?? this.pdfPath,
      items: items ?? this.items,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      finalizedAt: finalizedAt ?? this.finalizedAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'invoice_number': invoiceNumber,
      'document_type': documentType.dbValue,
      'reference_invoice_id': referenceInvoiceId,
      'reference_invoice_number': referenceInvoiceNumber,
      'client_id': clientId,
      'client_name_snapshot': clientNameSnapshot,
      'client_salutation_snapshot': clientSalutationSnapshot,
      'client_address_snapshot': clientAddressSnapshot,
      'client_email_snapshot': clientEmailSnapshot,
      'is_small_business_snapshot': isSmallBusinessSnapshot ? 1 : 0,
      'small_business_notice_snapshot': smallBusinessNoticeSnapshot,
      'prices_include_vat_snapshot': pricesIncludeVatSnapshot ? 1 : 0,
      'issue_date': issueDate.toIso8601String(),
      'service_date_from': serviceDateFrom?.toIso8601String(),
      'service_date_to': serviceDateTo?.toIso8601String(),
      'due_date': dueDate.toIso8601String(),
      'status': status.dbValue,
      'language': language.code,
      'intro_text': introText,
      'outro_text': outroText,
      'pdf_path': pdfPath,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
      'finalized_at': finalizedAt?.toIso8601String(),
    };
  }

  factory Invoice.fromMap(
    Map<String, Object?> map, {
    List<InvoiceItem> items = const [],
  }) {
    return Invoice(
      id: map['id'] as int?,
      invoiceNumber: map['invoice_number'] as String?,
      documentType:
          InvoiceDocumentType.fromDbValue(map['document_type'] as String?),
      referenceInvoiceId: map['reference_invoice_id'] as int?,
      referenceInvoiceNumber: map['reference_invoice_number'] as String?,
      clientId: map['client_id'] as int?,
      clientNameSnapshot: (map['client_name_snapshot'] as String?) ?? '',
      clientSalutationSnapshot:
          (map['client_salutation_snapshot'] as String?) ??
              'Sehr geehrte Damen und Herren',
      clientAddressSnapshot:
          (map['client_address_snapshot'] as String?) ?? '',
      clientEmailSnapshot: (map['client_email_snapshot'] as String?) ?? '',
      isSmallBusinessSnapshot:
          ((map['is_small_business_snapshot'] as int?) ?? 0) == 1,
      smallBusinessNoticeSnapshot:
          (map['small_business_notice_snapshot'] as String?) ?? '',
      pricesIncludeVatSnapshot:
          ((map['prices_include_vat_snapshot'] as int?) ?? 0) == 1,
      issueDate: DateTime.parse(map['issue_date']! as String),
      serviceDateFrom: map['service_date_from'] != null
          ? DateTime.parse(map['service_date_from']! as String)
          : null,
      serviceDateTo: map['service_date_to'] != null
          ? DateTime.parse(map['service_date_to']! as String)
          : null,
      dueDate: DateTime.parse(map['due_date']! as String),
      status: InvoiceStatus.fromDbValue((map['status'] as String?) ?? 'draft'),
      language: AppLanguage.fromCode(map['language'] as String?),
      introText: (map['intro_text'] as String?) ?? '',
      outroText: (map['outro_text'] as String?) ?? '',
      pdfPath: map['pdf_path'] as String?,
      items: items,
      createdAt: DateTime.parse(map['created_at']! as String),
      updatedAt: DateTime.parse(map['updated_at']! as String),
      finalizedAt: map['finalized_at'] != null
          ? DateTime.parse(map['finalized_at']! as String)
          : null,
    );
  }
}
