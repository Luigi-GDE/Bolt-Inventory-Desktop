import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/shipment.dart';
import '../models/shipment_item.dart';
import '../config/supabase_config.dart';
import 'notification_service.dart';

class ShipmentService {
  final SupabaseClient _client = SupabaseConfig.client;
  final NotificationService _notificationService = NotificationService();

  Future<List<Shipment>> getAllShipments() async {
    try {
      final response = await _client
          .from('shipments')
          .select('''
            *,
            suppliers(name),
            customers(name)
          ''')
          .order('created_at', ascending: false);
      
      return (response as List).map((shipment) {
        final supplierName = shipment['suppliers']?['name'] as String?;
        final customerName = shipment['customers']?['name'] as String?;
        
        return Shipment.fromJson({
          ...shipment,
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
            suppliers(name),
            customers(name)
          ''')
          .eq('id', id)
          .single();
      
      final supplierName = response['suppliers']?['name'] as String?;
      final customerName = response['customers']?['name'] as String?;
      
      return Shipment.fromJson({
        ...response,
        'supplier_name': supplierName,
        'customer_name': customerName,
      });
    } catch (e) {
      throw Exception('Failed to fetch shipment: $e');
    }
  }

  Future<Shipment> createShipment({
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
            suppliers(name),
            customers(name)
          ''')
          .single();
      
      final supplierName = response['suppliers']?['name'] as String?;
      final customerName = response['customers']?['name'] as String?;
      
      final createdShipment = Shipment.fromJson({
        ...response,
        'supplier_name': supplierName,
        'customer_name': customerName,
      });
      
      // Create notification for new shipment
      try {
        final message = 'New $type shipment created';
        
        await _notificationService.createNotification(message);
        print('Created shipment notification: $message');
      } catch (notificationError) {
        print('Warning: Failed to create shipment notification: $notificationError');
        // Don't fail the entire operation if notification creation fails
      }
      
      return createdShipment;
    } catch (e) {
      throw Exception('Failed to create shipment: $e');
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
            suppliers(name),
            customers(name)
          ''')
          .single();
      
      final supplierName = response['suppliers']?['name'] as String?;
      final customerName = response['customers']?['name'] as String?;
      
      return Shipment.fromJson({
        ...response,
        'supplier_name': supplierName,
        'customer_name': customerName,
      });
    } catch (e) {
      throw Exception('Failed to update shipment status: $e');
    }
  }

  Future<void> deleteShipment(String id) async {
    try {
      print('Starting deletion process for shipment ID: $id');
      
      // First, check if the shipment exists
      final existingShipment = await _client
          .from('shipments')
          .select('id')
          .eq('id', id)
          .maybeSingle();
      
      if (existingShipment == null) {
        throw Exception('Shipment not found');
      }
      
      print('Shipment exists, proceeding with deletion');
      
      // Delete all shipment_items associated with this shipment
      final deletedItems = await _client
          .from('shipment_items')
          .delete()
          .eq('shipment_id', id)
          .select();
      
      print('Deleted ${(deletedItems as List).length} shipment items');
      
      // Then, delete the shipment itself
      final deletedShipment = await _client
          .from('shipments')
          .delete()
          .eq('id', id)
          .select();
      
      if ((deletedShipment as List).isEmpty) {
        throw Exception('Shipment deletion failed - no rows affected');
      }
      
      print('Successfully deleted shipment: $id');
    } catch (e) {
      print('Error deleting shipment $id: $e');
      // Provide more specific error information
      if (e.toString().contains('foreign key')) {
        throw Exception('Cannot delete shipment: it has related records that must be removed first');
      } else if (e.toString().contains('not found')) {
        throw Exception('Shipment not found or already deleted');
      } else {
        throw Exception('Failed to delete shipment: ${e.toString()}');
      }
    }
  }

  // Legacy methods for backward compatibility
  Future<Shipment> createOutgoingShipment({
    required String inventoryId, // Will be ignored in new schema
    required String customerId,
    required int quantity,
    required String status,
    required DateTime shipmentDate,
  }) async {
    return createShipment(
      customerId: customerId,
      quantity: quantity,
      type: 'outgoing',
      status: status,
      shipmentDate: shipmentDate,
    );
  }

  Future<Shipment> createIncomingShipment({
    required String inventoryId, // Will be ignored in new schema
    required String supplierId,
    required int quantity,
    required String status,
    required DateTime shipmentDate,
  }) async {
    return createShipment(
      supplierId: supplierId,
      quantity: quantity,
      type: 'incoming',
      status: status,
      shipmentDate: shipmentDate,
    );
  }

  Future<Shipment> updateShipment({
    required String id,
    String? inventoryId, // Will be ignored in new schema
    String? supplierId,
    String? customerId,
    required int quantity,
    required String type,
    required String status,
    required DateTime shipmentDate,
  }) async {
    try {
      final updateData = <String, dynamic>{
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
            suppliers(name),
            customers(name)
          ''')
          .single();
      
      final supplierName = response['suppliers']?['name'] as String?;
      final customerName = response['customers']?['name'] as String?;
      
      return Shipment.fromJson({
        ...response,
        'supplier_name': supplierName,
        'customer_name': customerName,
      });
    } catch (e) {
      throw Exception('Failed to update shipment: $e');
    }
  }

  /// Creates a shipment with hybrid item tracking
  /// Handles both bulk/location items (single record) and individual items (multiple records)
  Future<Shipment> createShipmentWithItems({
    required String type,
    String? supplierId,
    String? customerId,
    required List<Map<String, dynamic>> selectedItems, // {inventory, quantity}
    required String status,
    required DateTime shipmentDate,
  }) async {
    try {
      // Calculate total quantity
      final totalQuantity = selectedItems.fold<int>(
        0, 
        (sum, item) => sum + (item['quantity'] as int)
      );
      
      // 1. Create the main shipment record
      final shipmentData = {
        'supplier_id': supplierId,
        'customer_id': customerId,
        'quantity': totalQuantity,
        'type': type,
        'status': status,
        'shipment_date': shipmentDate.toIso8601String(),
      };

      final shipmentResponse = await _client
          .from('shipments')
          .insert(shipmentData)
          .select('''
            *,
            suppliers(name),
            customers(name)
          ''')
          .single();

      final shipmentId = shipmentResponse['id'] as String;

      // 2. Process each selected item based on tracking type
      for (final item in selectedItems) {
        final inventory = item['inventory'];
        final quantity = item['quantity'] as int;

        if (inventory.trackingType == 'location') {
          // BULK/LOCATION ITEMS: Create single record with specified quantity
          await _client.from('shipment_items').insert({
            'shipment_id': shipmentId,
            'quantity': quantity,
            'item_name': inventory.itemName,
            'inventory_number': inventory.inventoryNumber,
            'original_inventory_id': inventory.id,
          });
        } else {
          // INDIVIDUAL ITEMS: Create separate records (one per item)
          // For now, we'll create individual records with quantity 1 each
          // In a full implementation, you'd query individual_items table
          for (int i = 0; i < quantity; i++) {
            await _client.from('shipment_items').insert({
              'shipment_id': shipmentId,
              'quantity': 1, // Always 1 for individual items
              'item_name': inventory.itemName,
              'inventory_number': inventory.inventoryNumber,
              'serial_number': null, // Would be populated from individual_items query
              'qr_code': null, // Would be populated from individual_items query
              'original_inventory_id': inventory.id,
            });
          }
        }

        // 3. Update inventory quantities
        // NOTE: Outgoing shipment inventory removal is disabled per user request
        if (type == 'outgoing') {
          // TODO: Re-enable when inventory reduction is needed
          // await _client
          //     .from('inventory')
          //     .update({'quantity': inventory.quantity - quantity})
          //     .eq('id', inventory.id);
        } else {
          // NOTE: Incoming shipments should NOT automatically update inventory
          // Items should remain in shipment_items until manually processed/received
          // This allows for proper tracking and verification of incoming items
        }
      }

      // Return the created shipment with names
      final supplierName = shipmentResponse['suppliers']?['name'] as String?;
      final customerName = shipmentResponse['customers']?['name'] as String?;
      
      final createdShipment = Shipment.fromJson({
        ...shipmentResponse,
        'supplier_name': supplierName,
        'customer_name': customerName,
      });
      
      // Create notification for new shipment with items
      try {
        final message = 'New $type shipment created';
        
        await _notificationService.createNotification(message);
        print('Created shipment with items notification: $message');
      } catch (notificationError) {
        print('Warning: Failed to create shipment notification: $notificationError');
        // Don't fail the entire operation if notification creation fails
      }
      
      return createdShipment;
    } catch (e) {
      throw Exception('Failed to create shipment with items: $e');
    }
  }

  /// Gets all shipment items for a specific shipment
  Future<List<ShipmentItem>> getShipmentItems(String shipmentId) async {
    try {
      debugPrint('Querying shipment_items for shipment_id: $shipmentId');
      final response = await _client
          .from('shipment_items')
          .select()
          .eq('shipment_id', shipmentId)
          .order('created_at', ascending: true);
      
      debugPrint('Raw response: $response');
      final items = (response as List).map((item) => ShipmentItem.fromJson(item)).toList();
      debugPrint('Parsed ${items.length} shipment items');
      return items;
    } catch (e) {
      debugPrint('Error fetching shipment items: $e');
      throw Exception('Failed to fetch shipment items: $e');
    }
  }

  /// Gets the most shipped items by analyzing shipment_items data
  Future<List<Map<String, dynamic>>> getMostShippedItems({int limit = 3}) async {
    try {
      final response = await _client
          .from('shipment_items')
          .select('item_name, inventory_number, quantity')
          .order('created_at', ascending: false);

      // Aggregate by item_name and inventory_number
      Map<String, Map<String, dynamic>> itemCounts = {};
      
      for (var item in response as List) {
        final itemKey = '${item['item_name']}_${item['inventory_number'] ?? 'unknown'}';
        final itemName = item['item_name'] as String? ?? 'Unknown Item';
        final inventoryNumber = item['inventory_number'] as String? ?? 'N/A';
        final quantity = item['quantity'] as int? ?? 1;
        
        if (itemCounts.containsKey(itemKey)) {
          itemCounts[itemKey]!['total_shipped'] += quantity;
          itemCounts[itemKey]!['shipment_count'] += 1;
        } else {
          itemCounts[itemKey] = {
            'item_name': itemName,
            'inventory_number': inventoryNumber,
            'total_shipped': quantity,
            'shipment_count': 1,
          };
        }
      }

      // Convert to list and sort by total shipped quantity
      List<Map<String, dynamic>> sortedItems = itemCounts.values.toList()
        ..sort((a, b) => (b['total_shipped'] as int).compareTo(a['total_shipped'] as int));

      // Return top items limited by the specified count
      return sortedItems.take(limit).toList();
    } catch (e) {
      debugPrint('Error fetching most shipped items: $e');
      throw Exception('Failed to fetch most shipped items: $e');
    }
  }
}
