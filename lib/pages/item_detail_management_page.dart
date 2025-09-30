import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/inventory_item_detail.dart';
import '../models/inventory_item.dart';
import '../services/inventory_item_detail_service.dart';
import '../services/inventory_service.dart';

/// Page for managing individual inventory items with per-item tracking
/// Supports QR code management and detailed item status tracking
class ItemDetailManagementPage extends StatefulWidget {
  final InventoryItem? parentInventory;
  final VoidCallback? onInventoryChanged;
  
  const ItemDetailManagementPage({
    super.key,
    this.parentInventory,
    this.onInventoryChanged,
  });

  @override
  State<ItemDetailManagementPage> createState() => _ItemDetailManagementPageState();
}

class _ItemDetailManagementPageState extends State<ItemDetailManagementPage> {
  final InventoryItemDetailService _itemDetailService = InventoryItemDetailService();
  final InventoryService _inventoryService = InventoryService();
  
  List<InventoryItemDetail> _items = [];
  List<InventoryItem> _inventoryTypes = [];
  String? _selectedInventoryId;
  bool _isLoading = false;
  String? _errorMessage;
  ItemStatus? _filterStatus;

  @override
  void initState() {
    super.initState();
    _selectedInventoryId = widget.parentInventory?.id;
    _loadData();
  }

  @override
  void didUpdateWidget(ItemDetailManagementPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Check if the parentInventory has changed
    if (widget.parentInventory?.id != oldWidget.parentInventory?.id) {
      _selectedInventoryId = widget.parentInventory?.id;
      _loadData();
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Load only QR-based (per_item) inventory types for dropdown
      _inventoryTypes = await _inventoryService.getQRTrackingInventoryItems();
      
      // Load items for selected inventory or clear if none selected
      if (_selectedInventoryId != null) {
        _items = await _itemDetailService.getItemsForInventory(_selectedInventoryId!);
      } else {
        _items = []; // Clear items when no inventory is selected
      }
      
      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _loadItemsForInventory(String inventoryId) async {
    setState(() => _isLoading = true);
    
    try {
      _items = await _itemDetailService.getItemsForInventory(inventoryId);
      setState(() => _isLoading = false);
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  void _showAddItemDialog() {
    if (_selectedInventoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an inventory type first')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AddItemDialog(
        inventoryId: _selectedInventoryId!,
        onSave: (item) async {
          final messenger = ScaffoldMessenger.of(context);
          try {
            await _itemDetailService.createItem(
              inventoryId: item['inventoryId'],
              serialNumber: item['serialNumber'],
              barcode: item['barcode'],
              qrCode: item['qrCode'],
              status: item['status'],
            );
            _loadItemsForInventory(_selectedInventoryId!);
            
            // Notify parent to refresh inventory data
            if (widget.onInventoryChanged != null) {
              widget.onInventoryChanged!();
            }
            
            if (mounted) {
              messenger.showSnackBar(
                const SnackBar(content: Text('Item created successfully')),
              );
            }
          } catch (e) {
            if (mounted) {
              messenger.showSnackBar(
                SnackBar(content: Text('Error creating item: $e')),
              );
            }
          }
        },
      ),
    );
  }

  void _showBulkAddDialog() {
    if (_selectedInventoryId == null) return;

    showDialog(
      context: context,
      builder: (context) => BulkAddItemsDialog(
        inventoryId: _selectedInventoryId!,
        onSave: (data) async {
          final messenger = ScaffoldMessenger.of(context);
          try {
            await _itemDetailService.bulkCreateItems(
              inventoryId: data['inventoryId'],
              quantity: data['quantity'],
              serialNumberPrefix: data['serialPrefix'],
              barcodePrefix: data['barcodePrefix'],
              generateQrCodes: data['generateQrCodes'],
            );
            _loadItemsForInventory(_selectedInventoryId!);
            
            // Notify parent to refresh inventory data
            if (widget.onInventoryChanged != null) {
              widget.onInventoryChanged!();
            }
            
            if (mounted) {
              messenger.showSnackBar(
                SnackBar(content: Text('${data['quantity']} items created successfully')),
              );
            }
          } catch (e) {
            if (mounted) {
              messenger.showSnackBar(
                SnackBar(content: Text('Error creating items: $e')),
              );
            }
          }
        },
      ),
    );
  }

  List<InventoryItemDetail> get _filteredItems {
    if (_filterStatus == null) return _items;
    return _items.where((item) => item.status == _filterStatus).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withValues(alpha: 0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              children: [
                // Inventory selector
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _selectedInventoryId,
                        decoration: const InputDecoration(
                          labelText: 'Select QR-Based Inventory Type',
                          border: OutlineInputBorder(),
                        ),
                        items: _inventoryTypes.map((inventory) {
                          return DropdownMenuItem(
                            value: inventory.id,
                            child: Text('${inventory.itemName} (${inventory.inventoryNumber})'),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedInventoryId = value;
                          });
                          if (value != null) {
                            _loadItemsForInventory(value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 16),
                    ElevatedButton.icon(
                      onPressed: _showAddItemDialog,
                      icon: const Icon(Icons.add),
                      label: const Text('Add Item'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: _showBulkAddDialog,
                      icon: const Icon(Icons.add_box),
                      label: const Text('Bulk Add'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Status filter
                Row(
                  children: [
                    const Text('Filter by Status:'),
                    const SizedBox(width: 16),
                    ...ItemStatus.values.map((status) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(status.displayName),
                          selected: _filterStatus == status,
                          onSelected: (selected) {
                            setState(() {
                              _filterStatus = selected ? status : null;
                            });
                          },
                        ),
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),
          
          // Items list
          Expanded(
            child: _buildItemsList(),
          ),
        ],
      ),
    );
  }

  Widget _buildItemsList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text('Error: $_errorMessage'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadData,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_filteredItems.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              _selectedInventoryId == null 
                  ? 'Select a QR-based inventory type to view individual items'
                  : 'No items found',
              style: TextStyle(color: Colors.grey[600]),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _filteredItems.length,
      itemBuilder: (context, index) {
        final item = _filteredItems[index];
        return _buildItemCard(item);
      },
    );
  }

  Widget _buildItemCard(InventoryItemDetail item) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: Color(int.parse('0xFF${item.status.colorHex.substring(1)}')),
          child: Text(
            item.status.displayName[0],
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(
          item.displayName,
          style: GoogleFonts.roboto(fontWeight: FontWeight.w500),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (item.serialNumber != null) Text('Serial: ${item.serialNumber}'),
            if (item.qrCode != null) Text('QR: ${item.qrCode}'),
            if (item.barcode != null) Text('Barcode: ${item.barcode}'),
            Text('Status: ${item.status.displayName}'),
          ],
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) async {
            switch (value) {
              case 'edit_status':
                _showStatusEditDialog(item);
                break;
              case 'view_qr':
                _showQrCodeDialog(item);
                break;
              case 'delete':
                _deleteItem(item);
                break;
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'edit_status',
              child: ListTile(
                leading: Icon(Icons.edit),
                title: Text('Edit Status'),
              ),
            ),
            if (item.qrCode != null)
              const PopupMenuItem(
                value: 'view_qr',
                child: ListTile(
                  leading: Icon(Icons.qr_code),
                  title: Text('View QR Code'),
                ),
              ),
            const PopupMenuItem(
              value: 'delete',
              child: ListTile(
                leading: Icon(Icons.delete, color: Colors.red),
                title: Text('Delete'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showStatusEditDialog(InventoryItemDetail item) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Update Item Status'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: ItemStatus.values.map((status) {
            return RadioListTile<ItemStatus>(
              title: Text(status.displayName),
              value: status,
              groupValue: item.status,
              onChanged: (value) async {
                if (value != null) {
                  final navigator = Navigator.of(context);
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    await _itemDetailService.updateItemStatus(item.id, value);
                    _loadItemsForInventory(_selectedInventoryId!);
                    if (mounted) {
                      navigator.pop();
                      messenger.showSnackBar(
                        const SnackBar(content: Text('Status updated successfully')),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      messenger.showSnackBar(
                        SnackBar(content: Text('Error updating status: $e')),
                      );
                    }
                  }
                }
              },
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }

  void _showQrCodeDialog(InventoryItemDetail item) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('QR Code'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Center(
                child: Text('QR Code Placeholder\n(Use qr_flutter package)'),
              ),
            ),
            const SizedBox(height: 16),
            Text('QR Code: ${item.qrCode}'),
            Text('Generated Content: ${_itemDetailService.generateQrCodeContent(item)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _deleteItem(InventoryItemDetail item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Item'),
        content: Text('Are you sure you want to delete this item?\n\n${item.displayName}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _itemDetailService.deleteItem(item.id);
        _loadItemsForInventory(_selectedInventoryId!);
        
        // Notify parent to refresh inventory data
        if (widget.onInventoryChanged != null) {
          widget.onInventoryChanged!();
        }
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Item deleted successfully')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error deleting item: $e')),
          );
        }
      }
    }
  }
}

// Dialog widgets would go here (AddItemDialog, BulkAddItemsDialog)
// Simplified versions for now:

class AddItemDialog extends StatefulWidget {
  final String inventoryId;
  final Function(Map<String, dynamic>) onSave;

  const AddItemDialog({super.key, required this.inventoryId, required this.onSave});

  @override
  State<AddItemDialog> createState() => _AddItemDialogState();
}

class _AddItemDialogState extends State<AddItemDialog> {
  final _formKey = GlobalKey<FormState>();
  final _serialController = TextEditingController();
  final _barcodeController = TextEditingController();
  final _qrController = TextEditingController();
  ItemStatus _status = ItemStatus.inStock;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add New Item'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _serialController,
              decoration: const InputDecoration(labelText: 'Serial Number'),
            ),
            TextFormField(
              controller: _barcodeController,
              decoration: const InputDecoration(labelText: 'Barcode'),
            ),
            TextFormField(
              controller: _qrController,
              decoration: const InputDecoration(labelText: 'QR Code'),
            ),
            DropdownButtonFormField<ItemStatus>(
              value: _status,
              decoration: const InputDecoration(labelText: 'Status'),
              items: ItemStatus.values.map((status) {
                return DropdownMenuItem(
                  value: status,
                  child: Text(status.displayName),
                );
              }).toList(),
              onChanged: (value) => setState(() => _status = value!),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            widget.onSave({
              'inventoryId': widget.inventoryId,
              'serialNumber': _serialController.text.isEmpty ? null : _serialController.text,
              'barcode': _barcodeController.text.isEmpty ? null : _barcodeController.text,
              'qrCode': _qrController.text.isEmpty ? null : _qrController.text,
              'status': _status,
            });
            Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class BulkAddItemsDialog extends StatefulWidget {
  final String inventoryId;
  final Function(Map<String, dynamic>) onSave;

  const BulkAddItemsDialog({super.key, required this.inventoryId, required this.onSave});

  @override
  State<BulkAddItemsDialog> createState() => _BulkAddItemsDialogState();
}

class _BulkAddItemsDialogState extends State<BulkAddItemsDialog> {
  final _quantityController = TextEditingController();
  final _serialPrefixController = TextEditingController();
  final _barcodePrefixController = TextEditingController();
  bool _generateQrCodes = true;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Bulk Add Items'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextFormField(
            controller: _quantityController,
            decoration: const InputDecoration(labelText: 'Quantity'),
            keyboardType: TextInputType.number,
          ),
          TextFormField(
            controller: _serialPrefixController,
            decoration: const InputDecoration(labelText: 'Serial Number Prefix'),
          ),
          TextFormField(
            controller: _barcodePrefixController,
            decoration: const InputDecoration(labelText: 'Barcode Prefix'),
          ),
          CheckboxListTile(
            title: const Text('Generate QR Codes'),
            value: _generateQrCodes,
            onChanged: (value) => setState(() => _generateQrCodes = value!),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            final quantity = int.tryParse(_quantityController.text) ?? 0;
            if (quantity > 0) {
              widget.onSave({
                'inventoryId': widget.inventoryId,
                'quantity': quantity,
                'serialPrefix': _serialPrefixController.text.isEmpty ? null : _serialPrefixController.text,
                'barcodePrefix': _barcodePrefixController.text.isEmpty ? null : _barcodePrefixController.text,
                'generateQrCodes': _generateQrCodes,
              });
              Navigator.pop(context);
            }
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}
