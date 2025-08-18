class AppNotification {
  final String id;
  final String? inventoryId;
  final String message;
  final bool isRead;
  final DateTime createdAt;

  AppNotification({
    required this.id,
    this.inventoryId,
    required this.message,
    required this.isRead,
    required this.createdAt,
  });

  // Convert from Supabase JSON to AppNotification object
  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'] as String,
      inventoryId: json['inventory_id'] as String?,
      message: json['message'] as String,
      isRead: json['is_read'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }

  // Convert AppNotification object to JSON for Supabase
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'inventory_id': inventoryId,
      'message': message,
      'is_read': isRead,
      'created_at': createdAt.toIso8601String(),
    };
  }

  // For creating new notifications (without ID and created_at)
  Map<String, dynamic> toInsertJson() {
    return {
      'inventory_id': inventoryId,
      'message': message,
      'is_read': isRead,
    };
  }

  // Create a copy with updated fields
  AppNotification copyWith({
    String? id,
    String? inventoryId,
    String? message,
    bool? isRead,
    DateTime? createdAt,
  }) {
    return AppNotification(
      id: id ?? this.id,
      inventoryId: inventoryId ?? this.inventoryId,
      message: message ?? this.message,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  String toString() {
    return 'AppNotification(id: $id, inventoryId: $inventoryId, message: $message, isRead: $isRead, createdAt: $createdAt)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppNotification &&
        other.id == id &&
        other.inventoryId == inventoryId &&
        other.message == message &&
        other.isRead == isRead &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        inventoryId.hashCode ^
        message.hashCode ^
        isRead.hashCode ^
        createdAt.hashCode;
  }
}
