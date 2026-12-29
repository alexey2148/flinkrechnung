/// Single service or product line item within an invoice.
class InvoiceItem {
  const InvoiceItem({
    this.id,
    this.invoiceId,
    this.position = 1,
    required this.title,
    this.description = '',
    this.quantity = 1.0,
    this.unit = 'Std.',
    required this.unitPriceCents,
    this.vatRatePercent = 19,
  });

  final int? id;
  final int? invoiceId;
  final int position;
  final String title;
  final String description;
  final double quantity;
  final String unit;
  final int unitPriceCents;
  final int vatRatePercent;

  InvoiceItem copyWith({
    int? id,
    int? invoiceId,
    int? position,
    String? title,
    String? description,
    double? quantity,
    String? unit,
    int? unitPriceCents,
    int? vatRatePercent,
  }) {
    return InvoiceItem(
      id: id ?? this.id,
      invoiceId: invoiceId ?? this.invoiceId,
      position: position ?? this.position,
      title: title ?? this.title,
      description: description ?? this.description,
      quantity: quantity ?? this.quantity,
      unit: unit ?? this.unit,
      unitPriceCents: unitPriceCents ?? this.unitPriceCents,
      vatRatePercent: vatRatePercent ?? this.vatRatePercent,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      if (invoiceId != null) 'invoice_id': invoiceId,
      'position': position,
      'title': title,
      'description': description,
      'quantity': quantity,
      'unit': unit,
      'unit_price_cents': unitPriceCents,
      'vat_rate_percent': vatRatePercent,
    };
  }

  factory InvoiceItem.fromMap(Map<String, Object?> map) {
    return InvoiceItem(
      id: map['id'] as int?,
      invoiceId: map['invoice_id'] as int?,
      position: (map['position'] as int?) ?? 1,
      title: (map['title'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      quantity: ((map['quantity'] as num?) ?? 1).toDouble(),
      unit: (map['unit'] as String?) ?? 'Std.',
      unitPriceCents: (map['unit_price_cents'] as int?) ?? 0,
      vatRatePercent: (map['vat_rate_percent'] as int?) ?? 19,
    );
  }
}
