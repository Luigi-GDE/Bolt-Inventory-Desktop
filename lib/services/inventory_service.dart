import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/inventory_item.dart';
import '../models/supplier.dart';
import '../models/location.dart';
import '../config/supabase_config.dart';

class InventoryService {
  final SupabaseClient _client = SupabaseConfig.client;

  Future<List<InventoryItem>> getAllInventoryItems() async {
    try {
      final response = await _client
          .from('inventory')
          .select('''
            *,
            suppliers(name),
            locations(name)
          ''')
          .order('created_at', ascending: false);
      
      return (response as List).map((item) {
        final supplierName = item['suppliers']?['name'] as String?;
        final locationName = item['locations']?['name'] as String?;
        
        return InventoryItem.fromJson({
          ...item,
          'supplier_name': supplierName,
          'location_name': locationName,
        });
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch inventory items: $e');
    }
  }

  /// Get only inventory items with QR-based (per_item) tracking
  Future<List<InventoryItem>> getQRTrackingInventoryItems() async {
    try {
      final response = await _client
          .from('inventory')
          .select('''
            *,
            suppliers(name),
            locations(name)
          ''')
          .eq('tracking_type', 'per_item')
          .order('created_at', ascending: false);
      
      return (response as List).map((item) {
        final supplierName = item['suppliers']?['name'] as String?;
        final locationName = item['locations']?['name'] as String?;
        
        return InventoryItem.fromJson({
          ...item,
          'supplier_name': supplierName,
          'location_name': locationName,
        });
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch QR tracking inventory items: $e');
    }
  }

  Future<List<InventoryItem>> getInventoryItemsPaginated({
    required int page,
    required int limit,
    String? searchTerm,
  }) async {
    try {
      var query = _client
          .from('inventory')
          .select('''
            *,
            suppliers(name),
            locations(name)
          ''');

      if (searchTerm != null && searchTerm.isNotEmpty) {
        query = query.or('item_name.ilike.%$searchTerm%,inventory_number.ilike.%$searchTerm%');
      }

      final response = await query
          .order('created_at', ascending: false)
          .range(page * limit, (page + 1) * limit - 1);
      
      return (response as List).map((item) {
        final supplierName = item['suppliers']?['name'] as String?;
        final locationName = item['locations']?['name'] as String?;
        
        return InventoryItem.fromJson({
          ...item,
          'supplier_name': supplierName,
          'location_name': locationName,
        });
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch inventory items: $e');
    }
  }

  Future<int> getInventoryItemsCount({String? searchTerm}) async {
    try {
      var query = _client
          .from('inventory')
          .select('*');

      if (searchTerm != null && searchTerm.isNotEmpty) {
        query = query.or('item_name.ilike.%$searchTerm%,inventory_number.ilike.%$searchTerm%');
      }

      final response = await query;
      return (response as List).length;
    } catch (e) {
      throw Exception('Failed to get inventory count: $e');
    }
  }

  Future<List<InventoryItem>> getLowStockItems() async {
    try {
      final allItems = await getAllInventoryItems();
      
      return allItems.where((item) => 
          item.quantity <= item.lowStockThreshold
      ).toList()..sort((a, b) => a.quantity.compareTo(b.quantity));
      
    } catch (e) {
      throw Exception('Failed to fetch low stock items: $e');
    }
  }

  /// Get inventory items by their names to check tracking types
  Future<List<InventoryItem>> getInventoryItemsByNames(List<String> itemNames) async {
    try {
      if (itemNames.isEmpty) return [];
      
      final response = await _client
          .from('inventory')
          .select('''
            *,
            suppliers(name),
            locations(name)
          ''')
          .inFilter('item_name', itemNames);
      
      return (response as List).map((item) {
        final supplierName = item['suppliers']?['name'] as String?;
        final locationName = item['locations']?['name'] as String?;
        
        return InventoryItem.fromJson({
          ...item,
          'supplier_name': supplierName,
          'location_name': locationName,
        });
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch inventory items by names: $e');
    }
  }

  Future<InventoryItem?> getInventoryItemById(String id) async {
    try {
      final response = await _client
          .from('inventory')
          .select('''
            *,
            suppliers(name),
            locations(name)
          ''')
          .eq('id', id)
          .single();
      
      final supplierName = response['suppliers']?['name'] as String?;
      final locationName = response['locations']?['name'] as String?;
      
      return InventoryItem.fromJson({
        ...response,
        'supplier_name': supplierName,
        'location_name': locationName,
      });
    } catch (e) {
      throw Exception('Failed to fetch inventory item: $e');
    }
  }

  Future<InventoryItem> createInventoryItem({
    required String itemName,
    required String inventoryNumber,
    required int quantity,
    required int lowStockThreshold,
    String? locationId,
    String? supplierId,
    String trackingType = 'location',
  }) async {
    try {
      final newItem = InventoryItem(
        id: '',
        itemName: itemName,
        inventoryNumber: inventoryNumber,
        quantity: quantity,
        lowStockThreshold: lowStockThreshold,
        locationId: locationId,
        supplierId: supplierId,
        trackingType: trackingType,
        createdAt: DateTime.now(),
      );

      final response = await _client
          .from('inventory')
          .insert(newItem.toInsertJson())
          .select()
          .single();
      
      return InventoryItem.fromJson(response);
    } catch (e) {
      throw Exception('Failed to create inventory item: $e');
    }
  }

  Future<InventoryItem> updateInventoryItem({
    required String id,
    required String itemName,
    required String inventoryNumber,
    required int quantity,
    required int lowStockThreshold,
    String? locationId,
    String? supplierId,
    String? trackingType,
  }) async {
    try {
      final updateData = <String, dynamic>{
        'item_name': itemName,
        'inventory_number': inventoryNumber,
        'quantity': quantity,
        'low_stock_threshold': lowStockThreshold,
        'location_id': locationId,
        'supplier_id': supplierId,
      };
      
      if (trackingType != null) {
        updateData['tracking_type'] = trackingType;
      }

      final response = await _client
          .from('inventory')
          .update(updateData)
          .eq('id', id)
          .select()
          .single();
      
      return InventoryItem.fromJson(response);
    } catch (e) {
      throw Exception('Failed to update inventory item: $e');
    }
  }

  Future<InventoryItem> updateInventoryQuantity(String id, int newQuantity) async {
    try {
      final response = await _client
          .from('inventory')
          .update({'quantity': newQuantity})
          .eq('id', id)
          .select()
          .single();
      
      return InventoryItem.fromJson(response);
    } catch (e) {
      throw Exception('Failed to update inventory quantity: $e');
    }
  }

  Future<void> deleteInventoryItem(String id) async {
    try {
      await _client
          .from('inventory')
          .delete()
          .eq('id', id);
    } catch (e) {
      throw Exception('Failed to delete inventory item: $e');
    }
  }

  Future<List<InventoryItem>> searchInventoryItems(String searchTerm) async {
    try {
      final response = await _client
          .from('inventory')
          .select('''
            *,
            suppliers(name),
            locations(name)
          ''')
          .or('item_name.ilike.%$searchTerm%,inventory_number.ilike.%$searchTerm%')
          .order('created_at', ascending: false);
      
      return (response as List).map((item) {
        final supplierName = item['suppliers']?['name'] as String?;
        final locationName = item['locations']?['name'] as String?;
        
        return InventoryItem.fromJson({
          ...item,
          'supplier_name': supplierName,
          'location_name': locationName,
        });
      }).toList();
    } catch (e) {
      throw Exception('Failed to search inventory items: $e');
    }
  }

  Future<List<Supplier>> getAllSuppliers() async {
    try {
      final response = await _client
          .from('suppliers')
          .select()
          .order('name', ascending: true);
      
      return (response as List)
          .map((supplier) => Supplier.fromJson(supplier))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch suppliers: $e');
    }
  }

  Future<List<Location>> getAllLocations() async {
    try {
      final response = await _client
          .from('locations')
          .select()
          .order('name', ascending: true);
      
      return (response as List)
          .map((location) => Location.fromJson(location))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch locations: $e');
    }
  }

  Future<bool> isInventoryNumberUnique(String inventoryNumber, {String? excludeId}) async {
    try {
      var query = _client
          .from('inventory')
          .select('id')
          .eq('inventory_number', inventoryNumber);
      
      if (excludeId != null) {
        query = query.neq('id', excludeId);
      }
      
      final response = await query;
      return (response as List).isEmpty;
    } catch (e) {
      throw Exception('Failed to check inventory number uniqueness: $e');
    }
  }

  /// Update inventory stock quantity (for shipments)
  Future<InventoryItem> updateInventoryStock({
    required String inventoryId,
    required int quantityChange,
    required String operation, // 'add' for incoming, 'subtract' for outgoing
  }) async {
    try {
      // First get current stock
      final currentItem = await getInventoryItemById(inventoryId);
      if (currentItem == null) {
        throw Exception('Inventory item not found');
      }

      int newQuantity;
      if (operation == 'add') {
        newQuantity = currentItem.quantity + quantityChange;
      } else if (operation == 'subtract') {
        newQuantity = currentItem.quantity - quantityChange;
        if (newQuantity < 0) {
          throw Exception('Insufficient stock. Available: ${currentItem.quantity}, Requested: $quantityChange');
        }
      } else {
        throw Exception('Invalid operation. Use "add" or "subtract"');
      }

      // Update the stock
      final response = await _client
          .from('inventory')
          .update({'quantity': newQuantity})
          .eq('id', inventoryId)
          .select('''
            *,
            suppliers(name),
            locations(name)
          ''')
          .single();

      final supplierName = response['suppliers']?['name'] as String?;
      final locationName = response['locations']?['name'] as String?;
      
      return InventoryItem.fromJson({
        ...response,
        'supplier_name': supplierName,
        'location_name': locationName,
      });
    } catch (e) {
      throw Exception('Failed to update inventory stock: $e');
    }
  }

  /// Check if enough stock is available for an outgoing shipment
  Future<bool> hasEnoughStock(String inventoryId, int requestedQuantity) async {
    try {
      final item = await getInventoryItemById(inventoryId);
      if (item == null) return false;
      
      return item.quantity >= requestedQuantity;
    } catch (e) {
      throw Exception('Failed to check stock availability: $e');
    }
  }
}
