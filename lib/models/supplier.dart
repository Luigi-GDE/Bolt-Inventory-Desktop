class Supplier {
  final String id;
  final String name;
  final String? contactInfo;
  final DateTime createdAt;

  Supplier({
    required this.id,
    required this.name,
    this.contactInfo,
    required this.createdAt,
  });

  // Convert from Supabase JSON to Supplier object
  factory Supplier.fromJson(Map<String, dynamic> json) {
    return Supplier(
      id: json['id'] as String,
      name: json['name'] as String,
      contactInfo: json['contact_info'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  // Convert Supplier object to JSON for Supabase
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'contact_info': contactInfo,
      'created_at': createdAt.toIso8601String(),
    };
  }

  // For creating new suppliers (without ID and created_at)
  Map<String, dynamic> toInsertJson() {
    return {
      'name': name,
      'contact_info': contactInfo,
    };
  }

  // Create a copy with updated fields
  Supplier copyWith({
    String? id,
    String? name,
    String? contactInfo,
    DateTime? createdAt,
  }) {
    return Supplier(
      id: id ?? this.id,
      name: name ?? this.name,
      contactInfo: contactInfo ?? this.contactInfo,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  String toString() {
    return 'Supplier(id: $id, name: $name, contactInfo: $contactInfo, createdAt: $createdAt)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Supplier &&
        other.id == id &&
        other.name == name &&
        other.contactInfo == contactInfo &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        name.hashCode ^
        contactInfo.hashCode ^
        createdAt.hashCode;
  }
}
