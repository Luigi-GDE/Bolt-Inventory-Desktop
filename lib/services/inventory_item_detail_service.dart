import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/inventory_item_detail.dart';
import '../config/supabase_config.dart';

class InventoryItemDetailService {
  final SupabaseClient _client = SupabaseConfig.client;

  Future<List<InventoryItemDetail>> getItemsForInventory(String inventoryId) async {
    try {
      final response = await _client
          .from('inventory_items')
          .select('''
            *,
            inventory(item_name, inventory_number)
          ''')
          .eq('inventory_id', inventoryId);
      
      return (response as List).map((item) => InventoryItemDetail.fromJson(item)).toList();
    } catch (e) {
      throw Exception('Failed to fetch inventory items: $e');
    }
  }

  Future<List<InventoryItemDetail>> getAllItems() async {
    try {
      final response = await _client
          .from('inventory_items')
          .select('''
            *,
            inventory(item_name, inventory_number)
          ''');
      
      return (response as List).map((item) => InventoryItemDetail.fromJson(item)).toList();
    } catch (e) {
      throw Exception('Failed to fetch all inventory items: $e');
    }
  }

  Future<InventoryItemDetail?> getItemByQrCode(String qrCode) async {
    try {
      final response = await _client
          .from('inventory_items')
          .select('''
            *,
            inventory(item_name, inventory_number)
          ''')
          .eq('qr_code', qrCode)
          .maybeSingle();
      
      return response != null ? InventoryItemDetail.fromJson(response) : null;
    } catch (e) {
      throw Exception('Failed to fetch item by QR code: $e');
    }
  }

  Future<InventoryItemDetail> createItem({
    required String inventoryId,
    String? serialNumber,
    String? qrCode,
    ItemStatus status = ItemStatus.inStock,
  }) async {
    try {
      final newItem = InventoryItemDetail(
        id: '',
        inventoryId: inventoryId,
        serialNumber: serialNumber,
        qrCode: qrCode,
        status: status,
        createdAt: DateTime.now(),
      );

      final response = await _client
          .from('inventory_items')
          .insert(newItem.toInsertJson())
          .select('''
            *,
            inventory(item_name, inventory_number)
          ''')
          .single();
      
      return InventoryItemDetail.fromJson(response);
    } catch (e) {
      throw Exception('Failed to create inventory item: $e');
    }
  }

  Future<InventoryItemDetail> updateItem(InventoryItemDetail item) async {
    try {
      final response = await _client
          .from('inventory_items')
          .update(item.toJson())
          .eq('id', item.id)
          .select('''
            *,
            inventory(item_name, inventory_number)
          ''')
          .single();
      
      return InventoryItemDetail.fromJson(response);
    } catch (e) {
      throw Exception('Failed to update inventory item: $e');
    }
  }

  Future<InventoryItemDetail> updateItemStatus(String id, ItemStatus newStatus) async {
    try {
      final response = await _client
          .from('inventory_items')
          .update({'status': newStatus.value})
          .eq('id', id)
          .select('''
            *,
            inventory(item_name, inventory_number)
          ''')
          .single();
      
      return InventoryItemDetail.fromJson(response);
    } catch (e) {
      throw Exception('Failed to update item status: $e');
    }
  }

  Future<void> deleteItem(String id) async {
    try {
      await _client
          .from('inventory_items')
          .delete()
          .eq('id', id);
    } catch (e) {
      throw Exception('Failed to delete inventory item: $e');
    }
  }

  String generateQrCodeContent(InventoryItemDetail item) {
    // Generate simple QR code format: inventory_id:item_id
    return '${item.inventoryId}:${item.id}';
  }

  Future<List<InventoryItemDetail>> bulkCreateItems({
    required String inventoryId,
    required int quantity,
    String? serialNumberPrefix,
    bool generateQrCodes = true,
    ItemStatus status = ItemStatus.inStock,
  }) async {
    try {
      final items = <Map<String, dynamic>>[];
      
      for (int i = 1; i <= quantity; i++) {
        final serialNumber = serialNumberPrefix != null && serialNumberPrefix.isNotEmpty 
            ? '$serialNumberPrefix-${i.toString().padLeft(4, '0')}' 
            : 'ITEM-${DateTime.now().millisecondsSinceEpoch}-${i.toString().padLeft(4, '0')}';
        
        items.add({
          'inventory_id': inventoryId,
          'serial_number': serialNumber,
          'qr_code': null, // Will be updated after insertion with actual ID
          'status': status.value,
          'created_at': DateTime.now().toIso8601String(),
        });
      }

      // Insert items first to get actual IDs
      final response = await _client
          .from('inventory_items')
          .insert(items)
          .select('''
            *,
            inventory(item_name, inventory_number)
          ''');
      
      final createdItems = (response as List).map((item) => InventoryItemDetail.fromJson(item)).toList();
      
      // Update QR codes with actual IDs if QR generation is enabled
      if (generateQrCodes) {
        final updates = <Future<void>>[];
        for (final item in createdItems) {
          final qrCode = '$inventoryId:${item.id}'; // Format: inventory_id:item_id
          updates.add(
            _client
                .from('inventory_items')
                .update({'qr_code': qrCode})
                .eq('id', item.id)
          );
        }
        await Future.wait(updates);
        
        // Return updated items with QR codes
        return createdItems.map((item) => InventoryItemDetail(
          id: item.id,
          inventoryId: item.inventoryId,
          serialNumber: item.serialNumber,
          qrCode: '$inventoryId:${item.id}',
          status: item.status,
          createdAt: item.createdAt,
          itemName: item.itemName,
          inventoryNumber: item.inventoryNumber,
        )).toList();
      }
      
      return createdItems;
    } catch (e) {
      throw Exception('Failed to bulk create inventory items: $e');
    }
  }
}
