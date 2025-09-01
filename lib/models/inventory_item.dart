import 'inventory_item_detail.dart';

class InventoryItem {
  final String id;
  final String itemName;
  final String inventoryNumber;
  final int quantity;
  final int lowStockThreshold;
  final String? locationId;
  final String? supplierId;
  final String trackingType;
  final DateTime createdAt;

  // Additional fields for display
  final String? locationName;
  final String? supplierName;

  InventoryItem({
    required this.id,
    required this.itemName,
    required this.inventoryNumber,
    required this.quantity,
    required this.lowStockThreshold,
    this.locationId,
    this.supplierId,
    this.trackingType = 'location',
    required this.createdAt,
    this.locationName,
    this.supplierName,
  });

  // Convert from Supabase JSON to InventoryItem object
  factory InventoryItem.fromJson(Map<String, dynamic> json) {
    return InventoryItem(
      id: json['id'] as String,
      itemName: json['item_name'] as String,
      inventoryNumber: json['inventory_number'] as String,
      quantity: json['quantity'] as int,
      lowStockThreshold: json['low_stock_threshold'] as int,
      locationId: json['location_id'] as String?,
      supplierId: json['supplier_id'] as String?,
      trackingType: json['tracking_type'] as String? ?? 'location',
      createdAt: DateTime.parse(json['created_at'] as String),
      locationName: json['location_name'] as String?,
      supplierName: json['supplier_name'] as String?,
    );
  }

  // Convert InventoryItem object to JSON for Supabase
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'item_name': itemName,
      'inventory_number': inventoryNumber,
      'quantity': quantity,
      'low_stock_threshold': lowStockThreshold,
      'location_id': locationId,
      'supplier_id': supplierId,
      'tracking_type': trackingType,
      'created_at': createdAt.toIso8601String(),
    };
  }

  // For creating new inventory items (without ID and created_at)
  Map<String, dynamic> toInsertJson() {
    return {
      'item_name': itemName,
      'inventory_number': inventoryNumber,
      'quantity': quantity,
      'low_stock_threshold': lowStockThreshold,
      'location_id': locationId,
      'supplier_id': supplierId,
      'tracking_type': trackingType,
    };
  }

  // Create a copy with updated fields
  InventoryItem copyWith({
    String? id,
    String? itemName,
    String? inventoryNumber,
    int? quantity,
    int? lowStockThreshold,
    String? locationId,
    String? supplierId,
    String? trackingType,
    DateTime? createdAt,
    String? locationName,
    String? supplierName,
  }) {
    return InventoryItem(
      id: id ?? this.id,
      itemName: itemName ?? this.itemName,
      inventoryNumber: inventoryNumber ?? this.inventoryNumber,
      quantity: quantity ?? this.quantity,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      locationId: locationId ?? this.locationId,
      supplierId: supplierId ?? this.supplierId,
      trackingType: trackingType ?? this.trackingType,
      createdAt: createdAt ?? this.createdAt,
      locationName: locationName ?? this.locationName,
      supplierName: supplierName ?? this.supplierName,
    );
  }

  bool get isLowStock => quantity <= lowStockThreshold;

  /// Calculate actual stock count based on tracking type
  /// If individual items exist, use their count; otherwise use bulk quantity
  int getActualStockCount(List<InventoryItemDetail> individualItems) {
    final itemsForThis = individualItems
        .where((item) => item.inventoryId == id)
        .toList();
    
    if (itemsForThis.isNotEmpty) {
      // QR-based tracking: count individual items with 'in_stock' status
      return itemsForThis
          .where((item) => item.status == ItemStatus.inStock)
          .length;
    } else {
      // Location-based tracking: use bulk quantity
      return quantity;
    }
  }

  /// Check if this item uses individual (QR-based) tracking
  bool hasIndividualTracking(List<InventoryItemDetail> individualItems) {
    return individualItems.any((item) => item.inventoryId == id);
  }

  /// Check if item is low stock based on actual count
  bool isLowStockActual(List<InventoryItemDetail> individualItems) {
    return getActualStockCount(individualItems) <= lowStockThreshold;
  }

  /// Get status breakdown for individual items
  Map<String, int> getStatusBreakdown(List<InventoryItemDetail> individualItems) {
    final itemsForThis = individualItems
        .where((item) => item.inventoryId == id)
        .toList();
    
    if (itemsForThis.isEmpty) return {};
    
    final breakdown = <String, int>{};
    for (final status in ItemStatus.values) {
      final count = itemsForThis
          .where((item) => item.status == status)
          .length;
      if (count > 0) {
        breakdown[status.toString().split('.').last] = count;
      }
    }
    return breakdown;
  }

  @override
  String toString() {
    return 'InventoryItem(id: $id, itemName: $itemName, inventoryNumber: $inventoryNumber, quantity: $quantity, lowStockThreshold: $lowStockThreshold)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is InventoryItem &&
        other.id == id &&
        other.itemName == itemName &&
        other.inventoryNumber == inventoryNumber &&
        other.quantity == quantity &&
        other.lowStockThreshold == lowStockThreshold &&
        other.locationId == locationId &&
        other.supplierId == supplierId &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        itemName.hashCode ^
        inventoryNumber.hashCode ^
        quantity.hashCode ^
        lowStockThreshold.hashCode ^
        locationId.hashCode ^
        supplierId.hashCode ^
        createdAt.hashCode;
  }
}
