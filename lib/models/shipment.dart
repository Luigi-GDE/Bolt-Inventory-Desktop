import 'shipment_item.dart';

class Shipment {
  final String id;
  final String? supplierId;
  final String? customerId;
  final int quantity;
  final String type; // 'incoming' or 'outgoing'
  final String status; // 'pending', 'in_transit', 'arrived', 'processing', 'complete', 'preparing', 'delivered', 'cancelled'
  final DateTime shipmentDate;
  final DateTime createdAt;

  // Additional fields for display
  final String? supplierName;
  final String? customerName;
  final DateTime? expectedDeliveryDate;
  
  // Items in this shipment
  final List<ShipmentItem> items;

  Shipment({
    required this.id,
    this.supplierId,
    this.customerId,
    required this.quantity,
    required this.type,
    required this.status,
    required this.shipmentDate,
    required this.createdAt,
    this.supplierName,
    this.customerName,
    this.expectedDeliveryDate,
    this.items = const [],
  });

  // Convert from Supabase JSON to Shipment object
  factory Shipment.fromJson(Map<String, dynamic> json) {
    return Shipment(
      id: json['id'] as String,
      supplierId: json['supplier_id'] as String?,
      customerId: json['customer_id'] as String?,
      quantity: json['quantity'] as int,
      type: json['type'] as String,
      status: json['status'] as String,
      shipmentDate: DateTime.parse(json['shipment_date'] as String),
      createdAt: DateTime.parse(json['created_at'] as String),
      supplierName: json['supplier_name'] as String?,
      customerName: json['customer_name'] as String?,
      expectedDeliveryDate: json['expected_delivery_date'] != null 
          ? DateTime.parse(json['expected_delivery_date'] as String)
          : null,
      items: (json['shipment_items'] as List<dynamic>?)
          ?.map((item) => ShipmentItem.fromJson(item as Map<String, dynamic>))
          .toList() ?? const [],
    );
  }

  // Convert Shipment object to JSON for Supabase
  Map<String, dynamic> toJson() {
    return {
      'id': id,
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
    String? supplierId,
    String? customerId,
    int? quantity,
    String? type,
    String? status,
    DateTime? shipmentDate,
    DateTime? createdAt,
    String? supplierName,
    String? customerName,
    DateTime? expectedDeliveryDate,
    List<ShipmentItem>? items,
  }) {
    return Shipment(
      id: id ?? this.id,
      supplierId: supplierId ?? this.supplierId,
      customerId: customerId ?? this.customerId,
      quantity: quantity ?? this.quantity,
      type: type ?? this.type,
      status: status ?? this.status,
      shipmentDate: shipmentDate ?? this.shipmentDate,
      createdAt: createdAt ?? this.createdAt,
      supplierName: supplierName ?? this.supplierName,
      customerName: customerName ?? this.customerName,
      expectedDeliveryDate: expectedDeliveryDate ?? this.expectedDeliveryDate,
      items: items ?? this.items,
    );
  }

  bool get isIncoming => type == 'incoming';
  bool get isOutgoing => type == 'outgoing';
  bool get isPending => status == 'pending';
  bool get isArrived => status == 'arrived';
  bool get isDelivered => status == 'delivered';

  // Helper getters
  String get itemsDescription {
    if (items.isEmpty) return 'No items';
    if (items.length == 1) return items.first.itemName;
    return '${items.length} different items';
  }

  int get totalItemsQuantity {
    return items.fold(0, (sum, item) => sum + item.quantity);
  }

  List<String> get uniqueItemNames {
    return items.map((item) => item.itemName).toSet().toList();
  }

  @override
  String toString() {
    return 'Shipment(id: $id, type: $type, status: $status, quantity: $quantity, items: ${items.length})';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Shipment &&
        other.id == id &&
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
        supplierId.hashCode ^
        customerId.hashCode ^
        quantity.hashCode ^
        type.hashCode ^
        status.hashCode ^
        shipmentDate.hashCode ^
        createdAt.hashCode;
  }
}
