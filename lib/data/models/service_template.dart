/// Reusable service template for fast invoice entry.
class ServiceTemplate {
  const ServiceTemplate({
    this.id,
    required this.title,
    this.description = '',
    this.unit = 'Std.',
    required this.unitPriceCents,
    this.vatRatePercent = 19,
  });

  final int? id;
  final String title;
  final String description;
  final String unit;
  final int unitPriceCents;
  final int vatRatePercent;

  ServiceTemplate copyWith({
    int? id,
    String? title,
    String? description,
    String? unit,
    int? unitPriceCents,
    int? vatRatePercent,
  }) {
    return ServiceTemplate(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      unit: unit ?? this.unit,
      unitPriceCents: unitPriceCents ?? this.unitPriceCents,
      vatRatePercent: vatRatePercent ?? this.vatRatePercent,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'description': description,
      'unit': unit,
      'unit_price_cents': unitPriceCents,
      'vat_rate_percent': vatRatePercent,
    };
  }

  factory ServiceTemplate.fromMap(Map<String, Object?> map) {
    return ServiceTemplate(
      id: map['id'] as int?,
      title: (map['title'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      unit: (map['unit'] as String?) ?? 'Std.',
      unitPriceCents: (map['unit_price_cents'] as int?) ?? 0,
      vatRatePercent: (map['vat_rate_percent'] as int?) ?? 19,
    );
  }
}
