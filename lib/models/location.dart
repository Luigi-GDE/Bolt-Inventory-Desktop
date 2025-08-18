class Location {
  final String id;
  final String name;
  final String qrCode;
  final DateTime createdAt;

  Location({
    required this.id,
    required this.name,
    required this.qrCode,
    required this.createdAt,
  });

  // Convert from Supabase JSON to Location object
  factory Location.fromJson(Map<String, dynamic> json) {
    return Location(
      id: json['id'] as String,
      name: json['name'] as String,
      qrCode: json['qr_code'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  // Convert Location object to JSON for Supabase
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'qr_code': qrCode,
      'created_at': createdAt.toIso8601String(),
    };
  }

  // For creating new locations (without ID and created_at)
  Map<String, dynamic> toInsertJson() {
    return {
      'name': name,
      'qr_code': qrCode,
    };
  }

  // Create a copy with updated fields
  Location copyWith({
    String? id,
    String? name,
    String? qrCode,
    DateTime? createdAt,
  }) {
    return Location(
      id: id ?? this.id,
      name: name ?? this.name,
      qrCode: qrCode ?? this.qrCode,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  String toString() {
    return 'Location(id: $id, name: $name, qrCode: $qrCode, createdAt: $createdAt)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Location &&
        other.id == id &&
        other.name == name &&
        other.qrCode == qrCode &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        name.hashCode ^
        qrCode.hashCode ^
        createdAt.hashCode;
  }
}
