/// Individual inventory item model for per-item tracking
/// Represents a single physical item that can be scanned via QR codes
class InventoryItemDetail {
  final String id;
  final String inventoryId;
  final String? serialNumber;
  final String? barcode;
  final String? qrCode;
  final ItemStatus status;
  final DateTime createdAt;

  // Related inventory information (from joins)
  final String? itemName;
  final String? inventoryNumber;

  InventoryItemDetail({
    required this.id,
    required this.inventoryId,
    this.serialNumber,
    this.barcode,
    this.qrCode,
    required this.status,
    required this.createdAt,
    this.itemName,
    this.inventoryNumber,
  });

  factory InventoryItemDetail.fromJson(Map<String, dynamic> json) {
    return InventoryItemDetail(
      id: json['id'] as String,
      inventoryId: json['inventory_id'] as String,
      serialNumber: json['serial_number'] as String?,
      barcode: json['barcode'] as String?,
      qrCode: json['qr_code'] as String?,
      status: ItemStatus.fromString(json['status'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      itemName: json['inventory']?['item_name'] as String?,
      inventoryNumber: json['inventory']?['inventory_number'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'inventory_id': inventoryId,
      'serial_number': serialNumber,
      'barcode': barcode,
      'qr_code': qrCode,
      'status': status.value,
      'created_at': createdAt.toIso8601String(),
    };
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'inventory_id': inventoryId,
      'serial_number': serialNumber,
      'barcode': barcode,
      'qr_code': qrCode,
      'status': status.value,
    };
  }

  InventoryItemDetail copyWith({
    String? id,
    String? inventoryId,
    String? serialNumber,
    String? barcode,
    String? qrCode,
    ItemStatus? status,
    DateTime? createdAt,
    String? itemName,
    String? inventoryNumber,
  }) {
    return InventoryItemDetail(
      id: id ?? this.id,
      inventoryId: inventoryId ?? this.inventoryId,
      serialNumber: serialNumber ?? this.serialNumber,
      barcode: barcode ?? this.barcode,
      qrCode: qrCode ?? this.qrCode,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      itemName: itemName ?? this.itemName,
      inventoryNumber: inventoryNumber ?? this.inventoryNumber,
    );
  }

  /// Check if this item has a scannable identifier
  bool get isScannable => qrCode != null || barcode != null;

  /// Get the primary scannable identifier
  String? get primaryIdentifier => qrCode ?? barcode ?? serialNumber;

  /// Get display name for the item
  String get displayName => itemName ?? 'Item $inventoryNumber';
}

/// Enum for inventory item status
enum ItemStatus {
  inStock('in_stock'),
  reserved('reserved'),
  shipped('shipped'),
  damaged('damaged'),
  lost('lost');

  const ItemStatus(this.value);
  final String value;

  static ItemStatus fromString(String value) {
    return ItemStatus.values.firstWhere(
      (status) => status.value == value,
      orElse: () => ItemStatus.inStock,
    );
  }

  /// User-friendly display name
  String get displayName {
    switch (this) {
      case ItemStatus.inStock:
        return 'In Stock';
      case ItemStatus.reserved:
        return 'Reserved';
      case ItemStatus.shipped:
        return 'Shipped';
      case ItemStatus.damaged:
        return 'Damaged';
      case ItemStatus.lost:
        return 'Lost';
    }
  }

  /// Color for UI display
  String get colorHex {
    switch (this) {
      case ItemStatus.inStock:
        return '#4CAF50'; // Green
      case ItemStatus.reserved:
        return '#FF9800'; // Orange
      case ItemStatus.shipped:
        return '#2196F3'; // Blue
      case ItemStatus.damaged:
        return '#F44336'; // Red
      case ItemStatus.lost:
        return '#9E9E9E'; // Grey
    }
  }
}
