class Shipment {
  final String id;
  final String? supplierId;
  final String? customerId;
  final int quantity;
  final String type;
  final String status;
  final DateTime shipmentDate;
  final DateTime createdAt;
  final String? supplierName;
  final String? customerName;
  final DateTime? expectedDeliveryDate;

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
  });

  // Backward compatibility getters
  String? get inventoryId => null;
  String? get itemName => 'Multiple Items';
  String get itemsSummary => 'Mixed Items ($quantity)';
  List<String> get items => ['Multiple Items'];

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
    );
  }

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
    );
  }

  @override
  String toString() {
    return 'Shipment(id: $id, type: $type, status: $status)';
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
        other.status == status;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        supplierId.hashCode ^
        customerId.hashCode ^
        quantity.hashCode ^
        type.hashCode ^
        status.hashCode;
  }
}