class Contact {
  const Contact({
    this.id,
    required this.name,
    this.phone,
    this.address,
    this.notes,
    this.isCustomer = false,
    this.isSupplier = false,
  }) : assert(isCustomer || isSupplier, 'يجب تحديد عميل أو مورد واحد على الأقل');

  final int? id;
  final String name;
  final String? phone;
  final String? address;
  final String? notes;
  final bool isCustomer;
  final bool isSupplier;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'phone': phone,
        'address': address,
        'notes': notes,
        'is_customer': isCustomer ? 1 : 0,
        'is_supplier': isSupplier ? 1 : 0,
      };

  factory Contact.fromMap(Map<String, Object?> map) => Contact(
        id: map['id'] as int?,
        name: map['name'] as String,
        phone: map['phone'] as String?,
        address: map['address'] as String?,
        notes: map['notes'] as String?,
        isCustomer: map['is_customer'] == 1,
        isSupplier: map['is_supplier'] == 1,
      );
}
