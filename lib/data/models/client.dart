/// Client record used for invoices and batch CSV imports.
class Client {
  const Client({
    this.id,
    required this.name,
    this.salutation = 'Sehr geehrte Damen und Herren',
    this.contactPerson = '',
    this.street = '',
    this.postalCode = '',
    this.city = '',
    this.country = 'Deutschland',
    this.email = '',
    this.phone = '',
    this.customerNumber = '',
    this.notes = '',
    required this.createdAt,
    required this.updatedAt,
  });

  final int? id;
  final String name;
  final String salutation;
  final String contactPerson;
  final String street;
  final String postalCode;
  final String city;
  final String country;
  final String email;
  final String phone;
  final String customerNumber;
  final String notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// Splits a combined string like `12345 Musterstadt` into `(postalCode, city)`.
  static (String, String) splitPostalAndCity(String postalCity) {
    final trimmed = postalCity.trim();
    final match = RegExp(r'^(\d{4,5})\s+(.+)$').firstMatch(trimmed);
    if (match != null) {
      return (match.group(1)!, match.group(2)!.trim());
    }
    return ('', trimmed);
  }

  /// Formatted recipient address block for invoice PDFs.
  String get formattedAddress {
    final lines = <String>[
      name.trim(),
      if (contactPerson.trim().isNotEmpty) 'z. Hd. ${contactPerson.trim()}',
      if (street.trim().isNotEmpty) street.trim(),
      if (postalCode.trim().isNotEmpty || city.trim().isNotEmpty)
        '${postalCode.trim()} ${city.trim()}'.trim(),
      if (country.trim().isNotEmpty && country.trim() != 'Deutschland')
        country.trim(),
    ];
    return lines.join('\n');
  }

  Client copyWith({
    int? id,
    String? name,
    String? salutation,
    String? contactPerson,
    String? street,
    String? postalCode,
    String? city,
    String? country,
    String? email,
    String? phone,
    String? customerNumber,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Client(
      id: id ?? this.id,
      name: name ?? this.name,
      salutation: salutation ?? this.salutation,
      contactPerson: contactPerson ?? this.contactPerson,
      street: street ?? this.street,
      postalCode: postalCode ?? this.postalCode,
      city: city ?? this.city,
      country: country ?? this.country,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      customerNumber: customerNumber ?? this.customerNumber,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'salutation': salutation,
      'contact_person': contactPerson,
      'street': street,
      'postal_code': postalCode,
      'city': city,
      'country': country,
      'email': email,
      'phone': phone,
      'customer_number': customerNumber,
      'notes': notes,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  factory Client.fromMap(Map<String, Object?> map) {
    return Client(
      id: map['id'] as int?,
      name: (map['name'] as String?) ?? '',
      salutation: (map['salutation'] as String?) ?? 'Sehr geehrte Damen und Herren',
      contactPerson: (map['contact_person'] as String?) ?? '',
      street: (map['street'] as String?) ?? '',
      postalCode: (map['postal_code'] as String?) ?? '',
      city: (map['city'] as String?) ?? '',
      country: (map['country'] as String?) ?? 'Deutschland',
      email: (map['email'] as String?) ?? '',
      phone: (map['phone'] as String?) ?? '',
      customerNumber: (map['customer_number'] as String?) ?? '',
      notes: (map['notes'] as String?) ?? '',
      createdAt: DateTime.parse(map['created_at']! as String),
      updatedAt: DateTime.parse(map['updated_at']! as String),
    );
  }
}
