# Two-Tier Stock Counting System Implementation

## 📋 Overview
This document explains how the new two-tier stock counting system works in the inventory management application.

## 🏗️ Database Schema
```sql
-- Tier 1: Inventory Types (Categories/SKUs)
inventory: 
  - id (UUID)
  - item_name (text)
  - quantity (integer)           -- Used for location-based items
  - inventory_number (text)
  - low_stock_threshold (integer)
  - location_id (UUID)
  - supplier_id (UUID)

-- Tier 2: Individual Items (Physical tracking)
inventory_items:
  - id (UUID)
  - inventory_id (UUID)         -- Links to inventory table
  - serial_number (text)
  - barcode (text)
  - qr_code (text)
  - status (enum: in_stock, checked_out, maintenance, etc.)
```

## 💡 How Stock Counting Works

### Location-Based Items (Traditional)
- **Example**: Wooden planks, screws, cables
- **Storage**: Only in `inventory` table
- **Stock Count**: Uses `inventory.quantity` field
- **Low Stock**: Compares `quantity` vs `low_stock_threshold`

```dart
// Location-based example:
InventoryItem planks = {
  item_name: "Wooden Planks",
  quantity: 150,
  low_stock_threshold: 20
};

// Stock count = 150 (from quantity field)
// Low stock = false (150 > 20)
```

### QR-Based Items (Individual Tracking)
- **Example**: Laptops, phones, tools
- **Storage**: In both `inventory` AND `inventory_items` tables
- **Stock Count**: COUNT of `inventory_items` WHERE `status = 'in_stock'`
- **Low Stock**: Compares actual in-stock count vs `low_stock_threshold`

```dart
// QR-based example:
InventoryItem laptops = {
  item_name: "MacBook Pro",
  quantity: 10,                    // Becomes irrelevant
  low_stock_threshold: 3
};

// Individual items in inventory_items table:
List<InventoryItemDetail> individualLaptops = [
  {inventory_id: laptops.id, status: 'in_stock'},      // 1
  {inventory_id: laptops.id, status: 'in_stock'},      // 2
  {inventory_id: laptops.id, status: 'checked_out'},   // 3
  {inventory_id: laptops.id, status: 'maintenance'},   // 4
  {inventory_id: laptops.id, status: 'in_stock'},      // 5
];

// Actual stock count = 3 (only 'in_stock' items)
// Low stock = false (3 >= 3)
```

## 🔄 User Workflow

### Adding Location-Based Items
1. User clicks "Add Item"
2. Selects "By Location" in storage type dialog
3. Fills out item details
4. Item created in `inventory` table only
5. Stock count uses `quantity` field

### Adding QR-Based Items
1. User clicks "Add Item" 
2. Selects "Individual Tracking" in storage type dialog
3. Fills out item details
4. Item created in `inventory` table
5. User automatically switched to "Item Management" tab
6. User adds individual items to `inventory_items` table
7. Stock count uses count of 'in_stock' individual items

## 📊 UI Display Logic

### Stock Cards
```dart
Widget _buildStockCount(InventoryItem item) {
  final actualCount = item.getActualStockCount(_individualItems);
  final hasTracking = item.hasIndividualTracking(_individualItems);
  
  return Text(
    '$actualCount ${hasTracking ? 'items in stock' : 'units in stock'}'
  );
}
```

### Low Stock Indicators
```dart
bool isLowStock = item.isLowStockActual(_individualItems);
// Uses actual count vs threshold, regardless of tracking type
```

## ✅ Benefits

1. **Unified Interface**: Same UI handles both tracking types seamlessly
2. **Accurate Counts**: Stock levels reflect real availability
3. **Flexible**: Items can be upgraded from location to individual tracking
4. **Clean Data**: No redundant tracking type fields needed
5. **Real-time**: Status changes immediately affect stock counts

## 🎯 Example Scenarios

### Scenario 1: Cable Management
- **Item**: "Ethernet Cables"
- **Type**: Location-based
- **Initial**: 200 cables in warehouse
- **Stock Display**: "200 units in stock"
- **Update**: Technician uses 50 cables
- **Action**: Update `quantity` from 200 to 150
- **Result**: "150 units in stock"

### Scenario 2: Laptop Fleet
- **Item**: "MacBook Pro 2024"
- **Type**: Individual tracking
- **Initial**: 8 laptops purchased
- **Setup**: Create 8 individual items with QR codes
- **Stock Display**: "8 items in stock" 
- **Update**: 3 laptops checked out to employees
- **Action**: Update `status` of 3 items to 'checked_out'
- **Result**: "5 items in stock" (with status breakdown)

## 🔧 Technical Implementation

The system automatically detects tracking type:
```dart
bool hasIndividualTracking = individualItems
    .any((item) => item.inventoryId == inventoryItem.id);

if (hasIndividualTracking) {
    // Use individual item count
    stockCount = individualItems
        .where((item) => item.status == 'in_stock')
        .length;
} else {
    // Use bulk quantity
    stockCount = inventoryItem.quantity;
}
```

This creates a seamless experience where the same interface intelligently handles both tracking methods!
