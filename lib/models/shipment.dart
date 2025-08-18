class Shipment {
  final String id;
  final String? inventoryId;
  final String? supplierId;
  final String? customerId;
  final int quantity;
  final String type; // 'incoming' or 'outgoing'
  final String status; // 'pending', 'arrived', 'delivered'
  final DateTime shipmentDate;
  final DateTime createdAt;

  // Additional fields for display
  final String? itemName;
  final String? supplierName;
  final String? customerName;
  final DateTime? expectedDeliveryDate;

  Shipment({
    required this.id,
    this.inventoryId,
    this.supplierId,
    this.customerId,
    required this.quantity,
    required this.type,
    required this.status,
    required this.shipmentDate,
    required this.createdAt,
    this.itemName,
    this.supplierName,
    this.customerName,
    this.expectedDeliveryDate,
  });

  // Convert from Supabase JSON to Shipment object
  factory Shipment.fromJson(Map<String, dynamic> json) {
    return Shipment(
      id: json['id'] as String,
      inventoryId: json['inventory_id'] as String?,
      supplierId: json['supplier_id'] as String?,
      customerId: json['customer_id'] as String?,
      quantity: json['quantity'] as int,
      type: json['type'] as String,
      status: json['status'] as String,
      shipmentDate: DateTime.parse(json['shipment_date'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      itemName: json['item_name'] as String?,
      supplierName: json['supplier_name'] as String?,
      customerName: json['customer_name'] as String?,
      expectedDeliveryDate: json['expected_delivery_date'] != null 
          ? DateTime.parse(json['expected_delivery_date'] as String)
          : null,
    );
  }

  // Convert Shipment object to JSON for Supabase
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'inventory_id': inventoryId,
      'supplier_id': supplierId,
      'customer_id': customerId,
      'quantity': quantity,
      'type': type,
      'status': status,
      'shipment_date': shipmentDate.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
    };
  }

  // For creating new shipments (without ID and created_at)
  Map<String, dynamic> toInsertJson() {
    return {
      'inventory_id': inventoryId,
      'supplier_id': supplierId,
      'customer_id': customerId,
      'quantity': quantity,
      'type': type,
      'status': status,
      'shipment_date': shipmentDate.toIso8601String(),
    };
  }

  // Create a copy with updated fields
  Shipment copyWith({
    String? id,
    String? inventoryId,
    String? supplierId,
    String? customerId,
    int? quantity,
    String? type,
    String? status,
    DateTime? shipmentDate,
    DateTime? createdAt,
    String? itemName,
    String? supplierName,
    String? customerName,
    DateTime? expectedDeliveryDate,
  }) {
    return Shipment(
      id: id ?? this.id,
      inventoryId: inventoryId ?? this.inventoryId,
      supplierId: supplierId ?? this.supplierId,
      customerId: customerId ?? this.customerId,
      quantity: quantity ?? this.quantity,
      type: type ?? this.type,
      status: status ?? this.status,
      shipmentDate: shipmentDate ?? this.shipmentDate,
      createdAt: createdAt ?? this.createdAt,
      itemName: itemName ?? this.itemName,
      supplierName: supplierName ?? this.supplierName,
      customerName: customerName ?? this.customerName,
      expectedDeliveryDate: expectedDeliveryDate ?? this.expectedDeliveryDate,
    );
  }

  bool get isIncoming => type == 'incoming';
  bool get isOutgoing => type == 'outgoing';
  bool get isPending => status == 'pending';
  bool get isArrived => status == 'arrived';
  bool get isDelivered => status == 'delivered';

  @override
  String toString() {
    return 'Shipment(id: $id, type: $type, status: $status, quantity: $quantity, itemName: $itemName)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Shipment &&
        other.id == id &&
        other.inventoryId == inventoryId &&
        other.supplierId == supplierId &&
        other.customerId == customerId &&
        other.quantity == quantity &&
        other.type == type &&
        other.status == status &&
        other.shipmentDate == shipmentDate &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        inventoryId.hashCode ^
        supplierId.hashCode ^
        customerId.hashCode ^
        quantity.hashCode ^
        type.hashCode ^
        status.hashCode ^
        shipmentDate.hashCode ^
        createdAt.hashCode;
  }
}
