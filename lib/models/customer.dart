class Customer {
  final String id;
  final String name;
  final String? contactInfo;
  final DateTime createdAt;

  Customer({
    required this.id,
    required this.name,
    this.contactInfo,
    required this.createdAt,
  });

  // Convert from Supabase JSON to Customer object
  factory Customer.fromJson(Map<String, dynamic> json) {
    return Customer(
      id: json['id'] as String,
      name: json['name'] as String,
      contactInfo: json['contact_info'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  // Convert Customer object to JSON for Supabase
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'contact_info': contactInfo,
      'created_at': createdAt.toIso8601String(),
    };
  }

  // For creating new customers (without ID and created_at)
  Map<String, dynamic> toInsertJson() {
    return {
      'name': name,
      'contact_info': contactInfo,
    };
  }

  // Create a copy with updated fields
  Customer copyWith({
    String? id,
    String? name,
    String? contactInfo,
    DateTime? createdAt,
  }) {
    return Customer(
      id: id ?? this.id,
      name: name ?? this.name,
      contactInfo: contactInfo ?? this.contactInfo,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  String toString() {
    return 'Customer(id: $id, name: $name, contactInfo: $contactInfo)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Customer &&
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