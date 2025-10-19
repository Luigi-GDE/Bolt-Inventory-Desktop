import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/inventory_item_detail.dart';
import '../models/inventory_item.dart';
import '../services/inventory_item_detail_service.dart';

/// Page for managing individual inventory items with per-item tracking
/// Supports QR code management and detailed item status tracking
class ItemDetailManagementPage extends StatefulWidget {
  final InventoryItem? parentInventory;
  final VoidCallback? onInventoryChanged;
  final VoidCallback? onBack;
  
  const ItemDetailManagementPage({
    super.key,
    this.parentInventory,
    this.onInventoryChanged,
    this.onBack,
  });

  @override
  State<ItemDetailManagementPage> createState() => _ItemDetailManagementPageState();
}

class _ItemDetailManagementPageState extends State<ItemDetailManagementPage> {
  final InventoryItemDetailService _itemDetailService = InventoryItemDetailService();
  final TextEditingController _searchController = TextEditingController();
  
  List<InventoryItemDetail> _items = [];
  String? _selectedInventoryId;
  bool _isLoading = false;
  String? _errorMessage;
  ItemStatus? _filterStatus;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _selectedInventoryId = widget.parentInventory?.id;
    _searchController.addListener(_onSearchChanged);
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    if (mounted) {
      setState(() {
        _searchQuery = _searchController.text.toLowerCase();
      });
    }
  }

  void _showFilterMenu() {
    final RenderBox button = context.findRenderObject() as RenderBox;
    final RenderBox overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final RelativeRect position = RelativeRect.fromRect(
      Rect.fromPoints(
        button.localToGlobal(Offset.zero, ancestor: overlay),
        button.localToGlobal(button.size.bottomRight(Offset.zero), ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    );

    showMenu<ItemStatus?>(
      context: context,
      position: position,
      color: Colors.white,
      elevation: 8,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      items: [
        PopupMenuItem<ItemStatus?>(
          value: null,
          child: Row(
            children: [
              Icon(
                _filterStatus == null ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: const Color(0xFF4DB6AC),
                size: 20,
              ),
              const SizedBox(width: 12),
              const Text('All Items'),
            ],
          ),
        ),
        const PopupMenuDivider(),
        ...ItemStatus.values.map((status) => PopupMenuItem<ItemStatus?>(
          value: status,
          child: Row(
            children: [
              Icon(
                _filterStatus == status ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: const Color(0xFF4DB6AC),
                size: 20,
              ),
              const SizedBox(width: 12),
              Text(status.displayName),
            ],
          ),
        )),
      ],
    ).then((value) {
      if ((value != null || value != _filterStatus) && mounted) {
        setState(() {
          _filterStatus = value;
        });
      }
    });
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
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Load items for selected inventory or clear if none selected
      if (_selectedInventoryId != null) {
        _items = await _itemDetailService.getItemsForInventory(_selectedInventoryId!);
      } else {
        _items = []; // Clear items when no inventory is selected
      }
      
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadItemsForInventory(String inventoryId) async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    
    try {
      _items = await _itemDetailService.getItemsForInventory(inventoryId);
      if (mounted) {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  void _showAddItemsDialog() {
    if (_selectedInventoryId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an inventory type first')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AddItemsDialog(
        inventoryId: _selectedInventoryId!,
        onSave: (data) async {
          final messenger = ScaffoldMessenger.of(context);
          try {
            final quantity = data['quantity'] as int;
            // Always use bulk creation logic since we're auto-generating everything
            await _itemDetailService.bulkCreateItems(
              inventoryId: data['inventoryId'],
              quantity: quantity,
              serialNumberPrefix: data['serialPrefix'],
              generateQrCodes: data['generateQrCodes'],
              status: data['status'],
            );
            _loadItemsForInventory(_selectedInventoryId!);
            
            // Notify parent to refresh inventory data
            if (widget.onInventoryChanged != null) {
              widget.onInventoryChanged!();
            }
            
            if (mounted) {
              final message = quantity == 1 
                  ? 'Item created successfully'
                  : '$quantity items created successfully';
              messenger.showSnackBar(
                SnackBar(content: Text(message)),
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
    List<InventoryItemDetail> filtered = _items;
    
    // Apply status filter
    if (_filterStatus != null) {
      filtered = filtered.where((item) => item.status == _filterStatus).toList();
    }
    
    // Apply search filter
    if (_searchQuery.isNotEmpty) {
      filtered = filtered.where((item) => 
        (item.itemName?.toLowerCase().contains(_searchQuery) ?? false) ||
        (item.qrCode?.toLowerCase().contains(_searchQuery) ?? false) ||
        (item.serialNumber?.toLowerCase().contains(_searchQuery) ?? false) ||
        (item.inventoryNumber?.toLowerCase().contains(_searchQuery) ?? false)
      ).toList();
    }
    
    return filtered;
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
                // Main header row with back button, title, search, and actions
                Row(
                  children: [
                    // Back button (only show if onBack is provided)
                    if (widget.onBack != null) ...[
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.black87),
                        onPressed: widget.onBack,
                        tooltip: 'Back to Inventory',
                      ),
                      const SizedBox(width: 8),
                    ],
                    // Title
                    Expanded(
                      flex: 2,
                      child: Text(
                        'Individual Items - ${widget.parentInventory?.itemName ?? 'Unknown'}',
                        style: GoogleFonts.roboto(
                          color: Colors.black87,
                          fontWeight: FontWeight.w600,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    // Search bar
                    Expanded(
                      flex: 2,
                      child: Container(
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF4DB6AC), width: 1.5),
                        ),
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Search items...',
                            hintStyle: TextStyle(color: Colors.grey[600]),
                            prefixIcon: Icon(Icons.search, color: const Color(0xFF4DB6AC), size: 20),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            errorBorder: InputBorder.none,
                            focusedErrorBorder: InputBorder.none,
                            disabledBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: Icon(Icons.clear, color: Colors.grey[600], size: 18),
                                    onPressed: () => _searchController.clear(),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                  )
                                : null,
                          ),
                          style: const TextStyle(fontSize: 14),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // Filter button
                    Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: _filterStatus != null ? const Color(0xFF4DB6AC) : Colors.white,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: const Color(0xFF4DB6AC)),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: _showFilterMenu,
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.filter_list,
                                  color: _filterStatus != null ? Colors.white : const Color(0xFF4DB6AC),
                                  size: 18,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Filter',
                                  style: TextStyle(
                                    color: _filterStatus != null ? Colors.white : const Color(0xFF4DB6AC),
                                    fontWeight: FontWeight.w500,
                                    fontSize: 14,
                                  ),
                                ),
                                if (_filterStatus != null) ...[
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '1',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Add Items button
                    ElevatedButton.icon(
                      onPressed: _showAddItemsDialog,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Add Items'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4DB6AC),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        minimumSize: const Size(0, 40),
                        textStyle: const TextStyle(fontSize: 14),
                      ),
                    ),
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
      child: InkWell(
        onTap: () => _showItemDetailsDialog(item),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Item details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.displayName,
                      style: GoogleFonts.roboto(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        color: const Color(0xFF0D47A1),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.serialNumber?.isNotEmpty == true 
                          ? 'Serial: ${item.serialNumber}' 
                          : 'Serial: Not assigned',
                      style: GoogleFonts.roboto(
                        fontSize: 14,
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Color(int.parse('0xFF${item.status.colorHex.substring(1)}')).withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        item.status.displayName,
                        style: GoogleFonts.roboto(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(int.parse('0xFF${item.status.colorHex.substring(1)}')),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              // Action menu
              PopupMenuButton<String>(
                onSelected: (value) async {
                  switch (value) {
                    case 'edit':
                      _showItemDetailsDialog(item);
                      break;
                    case 'delete':
                      _deleteItem(item);
                      break;
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Row(
                      children: [
                        Icon(Icons.edit, size: 16),
                        SizedBox(width: 8),
                        Text('Edit Details'),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete, size: 16, color: Colors.red),
                        SizedBox(width: 8),
                        Text('Delete Item', style: TextStyle(color: Colors.red)),
                      ],
                    ),
                  ),
                ],
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.more_vert,
                    size: 16,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showItemDetailsDialog(InventoryItemDetail item) {
    final TextEditingController serialController = TextEditingController(text: item.serialNumber ?? '');
    final TextEditingController qrCodeController = TextEditingController(text: item.qrCode ?? '');
    ItemStatus selectedStatus = item.status;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              child: Container(
                padding: const EdgeInsets.all(20),
                constraints: const BoxConstraints(maxWidth: 500, maxHeight: 700),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF4DB6AC).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(
                            Icons.inventory_2,
                            color: Color(0xFF4DB6AC),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Edit Item Details',
                            style: GoogleFonts.roboto(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF0D47A1),
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 20),
                    
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Item name and basic info (read-only)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.grey[50],
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: Colors.grey[200]!),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.displayName,
                                    style: GoogleFonts.roboto(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF0D47A1),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  _buildReadOnlyDetailRow('Inventory #', item.inventoryNumber ?? 'N/A'),
                                  _buildReadOnlyDetailRow('Created', _formatDate(item.createdAt)),
                                ],
                              ),
                            ),
                            
                            const SizedBox(height: 20),
                            
                            // Editable fields
                            Text(
                              'Editable Information',
                              style: GoogleFonts.roboto(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFF0D47A1),
                              ),
                            ),
                            const SizedBox(height: 12),
                            
                            // Serial Number
                            TextFormField(
                              controller: serialController,
                              decoration: InputDecoration(
                                labelText: 'Serial Number',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                prefixIcon: const Icon(Icons.numbers),
                              ),
                            ),
                            const SizedBox(height: 16),
                            
                            // QR Code
                            TextFormField(
                              controller: qrCodeController,
                              decoration: InputDecoration(
                                labelText: 'QR Code',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                prefixIcon: const Icon(Icons.qr_code),
                              ),
                            ),
                            const SizedBox(height: 16),
                            
                            // Status
                            DropdownButtonFormField<ItemStatus>(
                              value: selectedStatus,
                              decoration: InputDecoration(
                                labelText: 'Status',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                prefixIcon: const Icon(Icons.flag),
                              ),
                              items: ItemStatus.values.map((status) {
                                return DropdownMenuItem(
                                  value: status,
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 12,
                                        height: 12,
                                        decoration: BoxDecoration(
                                          color: Color(int.parse('0xFF${status.colorHex.substring(1)}')),
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(status.displayName),
                                    ],
                                  ),
                                );
                              }).toList(),
                              onChanged: (value) {
                                if (value != null) {
                                  setState(() {
                                    selectedStatus = value;
                                  });
                                }
                              },
                            ),
                            
                            // QR Code Preview
                            if (qrCodeController.text.isNotEmpty) ...[
                              const SizedBox(height: 20),
                              Text(
                                'QR Code Preview',
                                style: GoogleFonts.roboto(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF0D47A1),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Center(
                                child: Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: Colors.grey[300]!),
                                  ),
                                  child: Image.network(
                                    'https://api.qrserver.com/v1/create-qr-code/?size=150x150&data=${Uri.encodeComponent(qrCodeController.text)}',
                                    width: 150,
                                    height: 150,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Container(
                                        width: 150,
                                        height: 150,
                                        decoration: BoxDecoration(
                                          color: Colors.grey[200],
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Center(
                                          child: Text('QR Preview\nNot Available'),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 20),
                    
                    // Action buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              'Cancel',
                              style: GoogleFonts.roboto(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: () async {
                              // Save changes
                              final navigator = Navigator.of(context);
                              await _updateItem(
                                item,
                                serialController.text.trim(),
                                qrCodeController.text.trim(),
                                selectedStatus,
                              );
                              if (mounted) navigator.pop();
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF4DB6AC),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            child: Text(
                              'Save Changes',
                              style: GoogleFonts.roboto(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildReadOnlyDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: GoogleFonts.roboto(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.grey[600],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.roboto(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: const Color(0xFF0D47A1),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _updateItem(
    InventoryItemDetail item,
    String serialNumber,
    String qrCode,
    ItemStatus status,
  ) async {
    try {
      // Create updated item
      final updatedItem = InventoryItemDetail(
        id: item.id,
        inventoryId: item.inventoryId,
        inventoryNumber: item.inventoryNumber,
        itemName: item.itemName,
        serialNumber: serialNumber.isEmpty ? null : serialNumber,
        qrCode: qrCode.isEmpty ? null : qrCode,
        status: status,
        createdAt: item.createdAt,
      );
      
      await _itemDetailService.updateItem(updatedItem);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Item updated successfully'),
            backgroundColor: Color(0xFF4DB6AC),
          ),
        );
        // Refresh the list
        if (_selectedInventoryId != null) {
          _loadItemsForInventory(_selectedInventoryId!);
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating item: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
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

class AddItemsDialog extends StatefulWidget {
  final String inventoryId;
  final Function(Map<String, dynamic>) onSave;

  const AddItemsDialog({super.key, required this.inventoryId, required this.onSave});

  @override
  State<AddItemsDialog> createState() => _AddItemsDialogState();
}

class _AddItemsDialogState extends State<AddItemsDialog> {
  final _formKey = GlobalKey<FormState>();
  ItemStatus _status = ItemStatus.inStock;
  int _quantity = 1;

  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Items'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Quantity selector with spinbox-like functionality
              Row(
                children: [
                  Text(
                    'Quantity:',
                    style: GoogleFonts.roboto(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade400),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                          icon: const Icon(Icons.remove),
                          padding: const EdgeInsets.all(8),
                          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          constraints: const BoxConstraints(minWidth: 60),
                          child: Text(
                            _quantity.toString(),
                            textAlign: TextAlign.center,
                            style: GoogleFonts.roboto(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: _quantity < 100 ? () => setState(() => _quantity++) : null,
                          icon: const Icon(Icons.add),
                          padding: const EdgeInsets.all(8),
                          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              
              // Status selector for all items
              DropdownButtonFormField<ItemStatus>(
                value: _status,
                decoration: const InputDecoration(
                  labelText: 'Status',
                  border: OutlineInputBorder(),
                ),
                items: ItemStatus.values.map((status) {
                  return DropdownMenuItem(
                    value: status,
                    child: Text(status.displayName),
                  );
                }).toList(),
                onChanged: (value) => setState(() => _status = value!),
              ),
              const SizedBox(height: 20),
              
              // Auto-generation info
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF4DB6AC).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: const Color(0xFF4DB6AC).withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.auto_awesome,
                          color: const Color(0xFF4DB6AC),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Auto-Generated Items',
                          style: GoogleFonts.roboto(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF4DB6AC),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'The following will be automatically generated for each item:',
                      style: GoogleFonts.roboto(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.qr_code, size: 16, color: Colors.grey.shade600),
                        const SizedBox(width: 8),
                        Text(
                          'Unique QR codes',
                          style: GoogleFonts.roboto(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.numbers, size: 16, color: Colors.grey.shade600),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Serial numbers: ITEM-[timestamp]-0001, ITEM-[timestamp]-0002, etc.',
                            style: GoogleFonts.roboto(
                              fontSize: 11,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            // Always use bulk creation logic since we're auto-generating everything
            widget.onSave({
              'inventoryId': widget.inventoryId,
              'quantity': _quantity,
              'serialPrefix': null, // Always use default auto-generated format
              'generateQrCodes': true, // Always generate QR codes
              'status': _status,
            });
            Navigator.pop(context);
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF4DB6AC),
            foregroundColor: Colors.white,
          ),
          child: Text(_quantity == 1 ? 'Add Item' : 'Add $_quantity Items'),
        ),
      ],
    );
  }
}
