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
    String? barcode,
    String? qrCode,
    ItemStatus status = ItemStatus.inStock,
  }) async {
    try {
      final newItem = InventoryItemDetail(
        id: '',
        inventoryId: inventoryId,
        serialNumber: serialNumber,
        barcode: barcode,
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
    return 'BOLT_INV:${item.id}:${item.inventoryId}:${item.serialNumber ?? ''}';
  }

  Future<List<InventoryItemDetail>> bulkCreateItems({
    required String inventoryId,
    required int quantity,
    String? barcodePrefix,
    String? serialNumberPrefix,
    bool generateQrCodes = true,
  }) async {
    try {
      final items = <Map<String, dynamic>>[];
      
      for (int i = 1; i <= quantity; i++) {
        final serialNumber = serialNumberPrefix != null ? '$serialNumberPrefix-${i.toString().padLeft(4, '0')}' : null;
        final barcode = barcodePrefix != null ? '$barcodePrefix-${i.toString().padLeft(4, '0')}' : null;
        final qrCode = generateQrCodes ? 'BOLT_INV:$inventoryId:${serialNumber ?? i}' : null;
        
        items.add({
          'inventory_id': inventoryId,
          'serial_number': serialNumber,
          'barcode': barcode,
          'qr_code': qrCode,
          'status': ItemStatus.inStock.value,
          'created_at': DateTime.now().toIso8601String(),
        });
      }

      final response = await _client
          .from('inventory_items')
          .insert(items)
          .select('''
            *,
            inventory(item_name, inventory_number)
          ''');
      
      return (response as List).map((item) => InventoryItemDetail.fromJson(item)).toList();
    } catch (e) {
      throw Exception('Failed to bulk create inventory items: $e');
    }
  }
}
