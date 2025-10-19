import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/shipment.dart';
import '../models/shipment_item.dart';
import '../config/supabase_config.dart';

class ShipmentService {
  final SupabaseClient _client = SupabaseConfig.client;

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
      
      return Shipment.fromJson({
        ...response,
        'supplier_name': supplierName,
        'customer_name': customerName,
      });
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
      await _client
          .from('shipments')
          .delete()
          .eq('id', id);
    } catch (e) {
      throw Exception('Failed to delete shipment: $e');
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
          await _client
              .from('inventory')
              .update({'quantity': inventory.quantity + quantity})
              .eq('id', inventory.id);
        }
      }

      // Return the created shipment with names
      final supplierName = shipmentResponse['suppliers']?['name'] as String?;
      final customerName = shipmentResponse['customers']?['name'] as String?;
      
      return Shipment.fromJson({
        ...shipmentResponse,
        'supplier_name': supplierName,
        'customer_name': customerName,
      });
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
}
