import '../services/inventory_service.dart';
import '../services/supplier_service.dart';
import '../services/notification_service.dart';

class StatsService {
  final InventoryService _inventoryService = InventoryService();
  final SupplierService _supplierService = SupplierService();
  final NotificationService _notificationService = NotificationService();

  Future<Map<String, dynamic>> getQuickStats() async {
    try {
      final results = await Future.wait([
        _inventoryService.getInventoryItemsCount(),
        _supplierService.getAllSuppliers(),
        _inventoryService.getLowStockItems(),
        _notificationService.getUnreadCount(),
      ]);

      final totalItems = results[0] as int;
      final suppliers = results[1] as List;
      final lowStockItems = results[2] as List;
      final unreadNotifications = results[3] as int;

      return {
        'totalItems': totalItems,
        'totalSuppliers': suppliers.length,
        'lowStockCount': lowStockItems.length,
        'unreadNotifications': unreadNotifications,
      };
    } catch (e) {
      return {
        'totalItems': 0,
        'totalSuppliers': 0,
        'lowStockCount': 0,
        'unreadNotifications': 0,
        'error': e.toString(),
      };
    }
  }
}
