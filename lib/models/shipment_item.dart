class ShipmentItem {
  final String id;
  final String shipmentId;
  final int quantity;
  final DateTime createdAt;
  final String itemName;
  final String? inventoryNumber;
  final String? serialNumber;
  final String? qrCode;
  final String? originalInventoryId;

  ShipmentItem({
    required this.id,
    required this.shipmentId,
    required this.quantity,
    required this.createdAt,
    required this.itemName,
    this.inventoryNumber,
    this.serialNumber,
    this.qrCode,
    this.originalInventoryId,
  });

  factory ShipmentItem.fromJson(Map<String, dynamic> json) {
    return ShipmentItem(
      id: json['id'] as String,
      shipmentId: json['shipment_id'] as String,
      quantity: json['quantity'] as int,
      createdAt: DateTime.parse(json['created_at'] as String),
      itemName: json['item_name'] as String,
      inventoryNumber: json['inventory_number'] as String?,
      serialNumber: json['serial_number'] as String?,
      qrCode: json['qr_code'] as String?,
      originalInventoryId: json['original_inventory_id'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'shipment_id': shipmentId,
      'quantity': quantity,
      'created_at': createdAt.toIso8601String(),
      'item_name': itemName,
      'inventory_number': inventoryNumber,
      'serial_number': serialNumber,
      'qr_code': qrCode,
      'original_inventory_id': originalInventoryId,
    };
  }

  Map<String, dynamic> toInsertJson() {
    return {
      'shipment_id': shipmentId,
      'quantity': quantity,
      'item_name': itemName,
      'inventory_number': inventoryNumber,
      'serial_number': serialNumber,
      'qr_code': qrCode,
      'original_inventory_id': originalInventoryId,
    };
  }

  ShipmentItem copyWith({
    String? id,
    String? shipmentId,
    int? quantity,
    DateTime? createdAt,
    String? itemName,
    String? inventoryNumber,
    String? serialNumber,
    String? qrCode,
    String? originalInventoryId,
  }) {
    return ShipmentItem(
      id: id ?? this.id,
      shipmentId: shipmentId ?? this.shipmentId,
      quantity: quantity ?? this.quantity,
      createdAt: createdAt ?? this.createdAt,
      itemName: itemName ?? this.itemName,
      inventoryNumber: inventoryNumber ?? this.inventoryNumber,
      serialNumber: serialNumber ?? this.serialNumber,
      qrCode: qrCode ?? this.qrCode,
      originalInventoryId: originalInventoryId ?? this.originalInventoryId,
    );
  }

  @override
  String toString() {
    return 'ShipmentItem(id: $id, itemName: $itemName, quantity: $quantity)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ShipmentItem &&
        other.id == id &&
        other.shipmentId == shipmentId &&
        other.quantity == quantity &&
        other.itemName == itemName &&
        other.inventoryNumber == inventoryNumber &&
        other.serialNumber == serialNumber &&
        other.qrCode == qrCode &&
        other.originalInventoryId == originalInventoryId;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        shipmentId.hashCode ^
        quantity.hashCode ^
        itemName.hashCode ^
        inventoryNumber.hashCode ^
        serialNumber.hashCode ^
        qrCode.hashCode ^
        originalInventoryId.hashCode;
  }
}