import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/shipment.dart';
import '../config/supabase_config.dart';
import 'inventory_service.dart';

class ShipmentService {
  final SupabaseClient _client = SupabaseConfig.client;
  final InventoryService _inventoryService = InventoryService();

  /// Create an outgoing shipment with proper stock management
  Future<Shipment> createOutgoingShipment({
    required String inventoryId,
    required String customerId,
    required int quantity,
    required String status,
    required DateTime shipmentDate,
  }) async {
    try {
      // Check if enough stock is available
      final hasStock = await _inventoryService.hasEnoughStock(inventoryId, quantity);
      if (!hasStock) {
        final item = await _inventoryService.getInventoryItemById(inventoryId);
        throw Exception('Insufficient stock. Available: ${item?.quantity ?? 0}, Requested: $quantity');
      }

      // Create the shipment first
      final newShipment = Shipment(
        id: '',
        inventoryId: inventoryId,
        supplierId: null,
        customerId: customerId,
        quantity: quantity,
        type: 'outgoing',
        status: status,
        shipmentDate: shipmentDate,
        createdAt: DateTime.now(),
      );

      final response = await _client
          .from('shipments')
          .insert(newShipment.toInsertJson())
          .select('''
            *,
            inventory(item_name),
            suppliers(name),
            customers(name)
          ''')
          .single();

      // If shipment creation successful, update inventory stock
      await _inventoryService.updateInventoryStock(
        inventoryId: inventoryId,
        quantityChange: quantity,
        operation: 'subtract',
      );

      final itemName = response['inventory']?['item_name'] as String?;
      final supplierName = response['suppliers']?['name'] as String?;
      final customerName = response['customers']?['name'] as String?;
      
      return Shipment.fromJson({
        ...response,
        'item_name': itemName,
        'supplier_name': supplierName,
        'customer_name': customerName,
      });
    } catch (e) {
      throw Exception('Failed to create outgoing shipment: $e');
    }
  }

  /// Create an incoming shipment with proper stock management
  Future<Shipment> createIncomingShipment({
    required String inventoryId,
    required String supplierId,
    required int quantity,
    required String status,
    required DateTime shipmentDate,
  }) async {
    try {
      // Create the shipment first
      final newShipment = Shipment(
        id: '',
        inventoryId: inventoryId,
        supplierId: supplierId,
        customerId: null,
        quantity: quantity,
        type: 'incoming',
        status: status,
        shipmentDate: shipmentDate,
        createdAt: DateTime.now(),
      );

      final response = await _client
          .from('shipments')
          .insert(newShipment.toInsertJson())
          .select('''
            *,
            inventory(item_name),
            suppliers(name),
            customers(name)
          ''')
          .single();

      // If shipment creation successful and status is 'arrived', update inventory stock
      if (status == 'arrived') {
        await _inventoryService.updateInventoryStock(
          inventoryId: inventoryId,
          quantityChange: quantity,
          operation: 'add',
        );
      }

      final itemName = response['inventory']?['item_name'] as String?;
      final supplierName = response['suppliers']?['name'] as String?;
      final customerName = response['customers']?['name'] as String?;
      
      return Shipment.fromJson({
        ...response,
        'item_name': itemName,
        'supplier_name': supplierName,
        'customer_name': customerName,
      });
    } catch (e) {
      throw Exception('Failed to create incoming shipment: $e');
    }
  }

  Future<List<Shipment>> getAllShipments() async {
    try {
      final response = await _client
          .from('shipments')
          .select('''
            *,
            inventory(item_name),
            suppliers(name),
            customers(name)
          ''')
          .order('created_at', ascending: false);
      
      return (response as List).map((shipment) {
        final itemName = shipment['inventory']?['item_name'] as String?;
        final supplierName = shipment['suppliers']?['name'] as String?;
        final customerName = shipment['customers']?['name'] as String?;
        
        return Shipment.fromJson({
          ...shipment,
          'item_name': itemName,
          'supplier_name': supplierName,
          'customer_name': customerName,
        });
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch shipments: $e');
    }
  }

  Future<Shipment?> getShipmentById(String id) async {
    try {
      final response = await _client
          .from('shipments')
          .select('''
            *,
            inventory(item_name),
            suppliers(name),
            customers(name)
          ''')
          .eq('id', id)
          .single();
      
      final itemName = response['inventory']?['item_name'] as String?;
      final supplierName = response['suppliers']?['name'] as String?;
      final customerName = response['customers']?['name'] as String?;
      
      return Shipment.fromJson({
        ...response,
        'item_name': itemName,
        'supplier_name': supplierName,
        'customer_name': customerName,
      });
    } catch (e) {
      throw Exception('Failed to fetch shipment: $e');
    }
  }

  Future<Shipment> createShipment({
    String? inventoryId,
    String? supplierId,
    String? customerId,
    required int quantity,
    required String type,
    required String status,
    required DateTime shipmentDate,
  }) async {
    try {
      final newShipment = Shipment(
        id: '',
        inventoryId: inventoryId,
        supplierId: supplierId,
        customerId: customerId,
        quantity: quantity,
        type: type,
        status: status,
        shipmentDate: shipmentDate,
        createdAt: DateTime.now(),
      );

      final response = await _client
          .from('shipments')
          .insert(newShipment.toInsertJson())
          .select('''
            *,
            inventory(item_name),
            suppliers(name),
            customers(name)
          ''')
          .single();
      
      final itemName = response['inventory']?['item_name'] as String?;
      final supplierName = response['suppliers']?['name'] as String?;
      final customerName = response['customers']?['name'] as String?;
      
      return Shipment.fromJson({
        ...response,
        'item_name': itemName,
        'supplier_name': supplierName,
        'customer_name': customerName,
      });
    } catch (e) {
      throw Exception('Failed to create shipment: $e');
    }
  }

  Future<Shipment> updateShipment({
    required String id,
    String? inventoryId,
    String? supplierId,
    String? customerId,
    required int quantity,
    required String type,
    required String status,
    required DateTime shipmentDate,
  }) async {
    try {
      final updateData = <String, dynamic>{
        'inventory_id': inventoryId,
        'supplier_id': supplierId,
        'customer_id': customerId,
        'quantity': quantity,
        'type': type,
        'status': status,
        'shipment_date': shipmentDate.toIso8601String(),
      };

      final response = await _client
          .from('shipments')
          .update(updateData)
          .eq('id', id)
          .select('''
            *,
            inventory(item_name),
            suppliers(name),
            customers(name)
          ''')
          .single();
      
      final itemName = response['inventory']?['item_name'] as String?;
      final supplierName = response['suppliers']?['name'] as String?;
      final customerName = response['customers']?['name'] as String?;
      
      return Shipment.fromJson({
        ...response,
        'item_name': itemName,
        'supplier_name': supplierName,
        'customer_name': customerName,
      });
    } catch (e) {
      throw Exception('Failed to update shipment: $e');
    }
  }

  Future<Shipment> updateShipmentStatus(String id, String status) async {
    try {
      final response = await _client
          .from('shipments')
          .update({'status': status})
          .eq('id', id)
          .select('''
            *,
            inventory(item_name),
            suppliers(name),
            customers(name)
          ''')
          .single();
      
      final itemName = response['inventory']?['item_name'] as String?;
      final supplierName = response['suppliers']?['name'] as String?;
      final customerName = response['customers']?['name'] as String?;
      
      return Shipment.fromJson({
        ...response,
        'item_name': itemName,
        'supplier_name': supplierName,
        'customer_name': customerName,
      });
    } catch (e) {
      throw Exception('Failed to update shipment status: $e');
    }
  }

  Future<void> deleteShipment(String id) async {
    try {
      await _client
          .from('shipments')
          .delete()
          .eq('id', id);
    } catch (e) {
      throw Exception('Failed to delete shipment: $e');
    }
  }

  Future<List<Shipment>> searchShipments(String searchTerm) async {
    try {
      final response = await _client
          .from('shipments')
          .select('''
            *,
            inventory(item_name),
            suppliers(name),
            customers(name)
          ''')
          .or('type.ilike.%$searchTerm%,status.ilike.%$searchTerm%')
          .order('created_at', ascending: false);
      
      return (response as List).map((shipment) {
        final itemName = shipment['inventory']?['item_name'] as String?;
        final supplierName = shipment['suppliers']?['name'] as String?;
        final customerName = shipment['customers']?['name'] as String?;
        
        return Shipment.fromJson({
          ...shipment,
          'item_name': itemName,
          'supplier_name': supplierName,
          'customer_name': customerName,
        });
      }).toList();
    } catch (e) {
      throw Exception('Failed to search shipments: $e');
    }
  }

  Future<List<Shipment>> getShipmentsByType(String type) async {
    try {
      final response = await _client
          .from('shipments')
          .select('''
            *,
            inventory(item_name),
            suppliers(name),
            customers(name)
          ''')
          .eq('type', type)
          .order('created_at', ascending: false);
      
      return (response as List).map((shipment) {
        final itemName = shipment['inventory']?['item_name'] as String?;
        final supplierName = shipment['suppliers']?['name'] as String?;
        final customerName = shipment['customers']?['name'] as String?;
        
        return Shipment.fromJson({
          ...shipment,
          'item_name': itemName,
          'supplier_name': supplierName,
          'customer_name': customerName,
        });
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch shipments by type: $e');
    }
  }

  Future<List<Shipment>> getShipmentsByStatus(String status) async {
    try {
      final response = await _client
          .from('shipments')
          .select('''
            *,
            inventory(item_name),
            suppliers(name),
            customers(name)
          ''')
          .eq('status', status)
          .order('created_at', ascending: false);
      
      return (response as List).map((shipment) {
        final itemName = shipment['inventory']?['item_name'] as String?;
        final supplierName = shipment['suppliers']?['name'] as String?;
        final customerName = shipment['customers']?['name'] as String?;
        
        return Shipment.fromJson({
          ...shipment,
          'item_name': itemName,
          'supplier_name': supplierName,
          'customer_name': customerName,
        });
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch shipments by status: $e');
    }
  }
}