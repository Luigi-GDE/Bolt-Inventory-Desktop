import 'package:flutter/foundation.dart';
import 'inventory_service.dart';
import 'supplier_service.dart';
import 'notification_service.dart';
import '../models/inventory_item.dart';
import '../models/supplier.dart';
import '../models/notification.dart';

/// Singleton service for preloading and caching application data
/// Provides efficient data management with background loading and real-time cache updates
class DataPreloaderService extends ChangeNotifier {
  static final DataPreloaderService _instance = DataPreloaderService._internal();
  factory DataPreloaderService() => _instance;
  DataPreloaderService._internal();

  // Service instances - using final for immutability
  final InventoryService _inventoryService = InventoryService();
  final SupplierService _supplierService = SupplierService();
  final NotificationService _notificationService = NotificationService();

  // Cached data - private to ensure controlled access
  List<InventoryItem>? _inventoryItems;
  List<Supplier>? _suppliers;
  List<AppNotification>? _notifications;
  List<InventoryItem>? _lowStockItems;

  // State management - atomic operations for thread safety
  bool _isLoadingInventory = false;
  bool _isLoadingSuppliers = false;
  bool _isLoadingNotifications = false;

  // Error tracking for better debugging and user feedback
  String? _inventoryError;
  String? _suppliersError;
  String? _notificationsError;

  // Immutable getters for cached data
  List<InventoryItem>? get inventoryItems => _inventoryItems?.toList(); // Return copy for immutability
  List<Supplier>? get suppliers => _suppliers?.toList();
  List<AppNotification>? get notifications => _notifications?.toList();
  List<InventoryItem>? get lowStockItems => _lowStockItems?.toList();

  // Computed properties for loading states
  bool get isLoadingInventory => _isLoadingInventory;
  bool get isLoadingSuppliers => _isLoadingSuppliers;
  bool get isLoadingNotifications => _isLoadingNotifications;
  bool get isLoadingAny => _isLoadingInventory || _isLoadingSuppliers || _isLoadingNotifications;

  // Error state getters
  String? get inventoryError => _inventoryError;
  String? get suppliersError => _suppliersError;
  String? get notificationsError => _notificationsError;
  bool get hasErrors => _inventoryError != null || _suppliersError != null || _notificationsError != null;

  /// Preload all data on app startup with comprehensive error handling
  /// Returns true if all data loaded successfully, false if any errors occurred
  Future<bool> preloadAllData() async {
    debugPrint('🚀 Starting comprehensive data preload...');
    
    try {
      // Load all data in parallel for optimal performance
      final results = await Future.wait([
        _preloadInventoryData(),
        _preloadSupplierData(),
        _preloadNotificationData(),
      ], eagerError: false); // Continue even if some fail
      
      final allSuccessful = results.every((success) => success);
      debugPrint(allSuccessful 
          ? '✅ Data preload completed successfully' 
          : '⚠️ Data preload completed with some errors');
      
      return allSuccessful;
    } catch (e) {
      debugPrint('❌ Critical error during data preload: $e');
      return false;
    }
  }

  /// Preload inventory data with improved error handling
  /// Returns true if successful, false if error occurred
  Future<bool> _preloadInventoryData() async {
    _isLoadingInventory = true;
    _inventoryError = null;
    notifyListeners();
    
    try {
      debugPrint('📦 Loading inventory data...');
      final results = await Future.wait([
        _inventoryService.getAllInventoryItems(),
        _inventoryService.getLowStockItems(),
      ]);
      
      _inventoryItems = results[0];
      _lowStockItems = results[1];
      debugPrint('✅ Inventory data loaded: ${_inventoryItems?.length} items');
      return true;
    } catch (e) {
      _inventoryError = e.toString();
      debugPrint('❌ Error loading inventory: $e');
      return false;
    } finally {
      _isLoadingInventory = false;
      notifyListeners();
    }
  }

  /// Preload supplier data with improved error handling
  /// Returns true if successful, false if error occurred
  Future<bool> _preloadSupplierData() async {
    _isLoadingSuppliers = true;
    _suppliersError = null;
    notifyListeners();
    
    try {
      debugPrint('🏢 Loading supplier data...');
      _suppliers = await _supplierService.getAllSuppliers();
      debugPrint('✅ Supplier data loaded: ${_suppliers?.length} suppliers');
      return true;
    } catch (e) {
      _suppliersError = e.toString();
      debugPrint('❌ Error loading suppliers: $e');
      return false;
    } finally {
      _isLoadingSuppliers = false;
      notifyListeners();
    }
  }

  /// Preload notification data with improved error handling
  /// Returns true if successful, false if error occurred
  Future<bool> _preloadNotificationData() async {
    _isLoadingNotifications = true;
    _notificationsError = null;
    notifyListeners();
    
    try {
      debugPrint('🔔 Loading notification data...');
      _notifications = await _notificationService.getAllNotifications();
      debugPrint('✅ Notification data loaded: ${_notifications?.length} notifications');
      return true;
    } catch (e) {
      _notificationsError = e.toString();
      debugPrint('❌ Error loading notifications: $e');
      return false;
    } finally {
      _isLoadingNotifications = false;
      notifyListeners();
    }
  }

  /// Refresh specific data type
  Future<void> refreshInventoryData() async {
    await _preloadInventoryData();
  }

  Future<void> refreshSupplierData() async {
    await _preloadSupplierData();
  }

  Future<void> refreshNotificationData() async {
    await _preloadNotificationData();
  }

  /// Force refresh all data
  Future<void> refreshAllData() async {
    debugPrint('🔄 Refreshing all data...');
    await preloadAllData();
  }

  /// Clear all cached data
  void clearCache() {
    _inventoryItems = null;
    _suppliers = null;
    _notifications = null;
    _lowStockItems = null;
    _inventoryError = null;
    _suppliersError = null;
    _notificationsError = null;
    notifyListeners();
    debugPrint('🗑️ Cache cleared');
  }

  /// Check if data is fresh (you can implement timestamp checking here)
  bool get isDataFresh {
    return _inventoryItems != null && _suppliers != null && _notifications != null;
  }

  /// Update cache when inventory item is added
  /// Validates item and maintains cache consistency
  void addInventoryItemToCache(InventoryItem item) {
    if (_inventoryItems == null) {
      debugPrint('⚠️ Cannot add to cache: inventory cache not initialized');
      return;
    }
    
    // Prevent duplicates
    if (_inventoryItems!.any((existing) => existing.id == item.id)) {
      debugPrint('⚠️ Inventory item already exists in cache: ${item.itemName}');
      return;
    }
    
    _inventoryItems!.insert(0, item); // Add to beginning for newest first
    
    // Update low stock cache if applicable
    if (_lowStockItems != null && item.isLowStock) {
      _lowStockItems!.insert(0, item);
    }
    
    notifyListeners();
    debugPrint('➕ Added inventory item to cache: ${item.itemName}');
  }

  /// Update cache when inventory item is updated
  /// Maintains consistency across all related caches
  void updateInventoryItemInCache(InventoryItem updatedItem) {
    if (_inventoryItems == null) {
      debugPrint('⚠️ Cannot update cache: inventory cache not initialized');
      return;
    }
    
    final index = _inventoryItems!.indexWhere((item) => item.id == updatedItem.id);
    if (index == -1) {
      debugPrint('⚠️ Item not found in cache for update: ${updatedItem.itemName}');
      return;
    }
    
    _inventoryItems![index] = updatedItem;
    
    // Synchronize low stock cache
    if (_lowStockItems != null) {
      final lowStockIndex = _lowStockItems!.indexWhere((item) => item.id == updatedItem.id);
      
      if (updatedItem.isLowStock) {
        if (lowStockIndex != -1) {
          _lowStockItems![lowStockIndex] = updatedItem;
        } else {
          _lowStockItems!.add(updatedItem);
        }
      } else if (lowStockIndex != -1) {
        _lowStockItems!.removeAt(lowStockIndex);
      }
    }
    
    notifyListeners();
    debugPrint('✏️ Updated inventory item in cache: ${updatedItem.itemName}');
  }

  /// Update cache when inventory item is deleted
  void removeInventoryItemFromCache(String itemId) {
    if (_inventoryItems != null) {
      _inventoryItems!.removeWhere((item) => item.id == itemId);
      _lowStockItems?.removeWhere((item) => item.id == itemId);
      notifyListeners();
      debugPrint('🗑️ Removed inventory item from cache: $itemId');
    }
  }

  /// Update cache when supplier is added
  void addSupplierToCache(Supplier supplier) {
    if (_suppliers != null) {
      _suppliers!.insert(0, supplier); // Add to beginning for newest first
      notifyListeners();
      debugPrint('➕ Added supplier to cache: ${supplier.name}');
    }
  }

  /// Update cache when supplier is updated
  void updateSupplierInCache(Supplier updatedSupplier) {
    if (_suppliers != null) {
      final index = _suppliers!.indexWhere((supplier) => supplier.id == updatedSupplier.id);
      if (index != -1) {
        _suppliers![index] = updatedSupplier;
        notifyListeners();
        debugPrint('✏️ Updated supplier in cache: ${updatedSupplier.name}');
      }
    }
  }

  /// Update cache when supplier is deleted
  void removeSupplierFromCache(String supplierId) {
    if (_suppliers != null) {
      _suppliers!.removeWhere((supplier) => supplier.id == supplierId);
      notifyListeners();
      debugPrint('🗑️ Removed supplier from cache: $supplierId');
    }
  }

  /// Update cache when notification is added
  void addNotificationToCache(AppNotification notification) {
    if (_notifications != null) {
      _notifications!.insert(0, notification); // Add to beginning for newest first
      notifyListeners();
      debugPrint('➕ Added notification to cache');
    }
  }

  /// Update cache when notification is marked as read
  void updateNotificationInCache(AppNotification updatedNotification) {
    if (_notifications != null) {
      final index = _notifications!.indexWhere((notif) => notif.id == updatedNotification.id);
      if (index != -1) {
        _notifications![index] = updatedNotification;
        notifyListeners();
        debugPrint('✏️ Updated notification in cache');
      }
    }
  }

  /// Update cache when notification is deleted
  void removeNotificationFromCache(String notificationId) {
    if (_notifications != null) {
      _notifications!.removeWhere((notif) => notif.id == notificationId);
      notifyListeners();
      debugPrint('🗑️ Removed notification from cache: $notificationId');
    }
  }
}
