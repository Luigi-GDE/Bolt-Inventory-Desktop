import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/shipment.dart';
import '../models/shipment_item.dart';
import '../models/inventory_item.dart';
import '../services/shipment_service.dart';
import '../services/inventory_service.dart';

class ShipmentDetailsPage extends StatefulWidget {
  final Shipment shipment;
  final bool showAppBar;
  final VoidCallback? onShipmentDeleted;

  const ShipmentDetailsPage({
    super.key,
    required this.shipment,
    this.showAppBar = true,
    this.onShipmentDeleted,
  });

  @override
  State<ShipmentDetailsPage> createState() => _ShipmentDetailsPageState();
}

class _ShipmentDetailsPageState extends State<ShipmentDetailsPage> 
    with SingleTickerProviderStateMixin {
  final ShipmentService _shipmentService = ShipmentService();
  final InventoryService _inventoryService = InventoryService();
  List<ShipmentItem> _shipmentItems = [];
  List<ShipmentItem> _bulkItems = [];
  List<ShipmentItem> _individualItems = [];
  bool _isLoading = true;
  bool _isUpdatingStatus = false;
  late TabController _tabController;
  late Shipment _currentShipment;
  String? _selectedStatus;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _currentShipment = widget.shipment;
    _selectedStatus = _currentShipment.status;
    _loadShipmentItems();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadShipmentItems() async {
    try {
      debugPrint('Loading shipment items for shipment ID: ${widget.shipment.id}');
      final items = await _shipmentService.getShipmentItems(widget.shipment.id);
      debugPrint('Loaded ${items.length} shipment items');
      
      if (items.isEmpty) {
        setState(() {
          _shipmentItems = items;
          _bulkItems = [];
          _individualItems = [];
          _isLoading = false;
        });
        return;
      }
      
      // Get unique item names from shipment items
      final itemNames = items.map((item) => item.itemName).toSet().toList();
      debugPrint('Unique item names: $itemNames');
      
      // Fetch inventory items to get their tracking types
      final List<InventoryItem> inventoryItems = await _inventoryService.getInventoryItemsByNames(itemNames);
      debugPrint('Found ${inventoryItems.length} matching inventory items');
      
      // Create a map of item name to tracking type
      final trackingTypeMap = <String, String>{};
      for (final InventoryItem inventoryItem in inventoryItems) {
        trackingTypeMap[inventoryItem.itemName] = inventoryItem.trackingType;
        debugPrint('${inventoryItem.itemName} -> tracking type: ${inventoryItem.trackingType}');
      }
      
      // Categorize shipment items based on inventory tracking types
      final bulkItems = <ShipmentItem>[];
      final individualItems = <ShipmentItem>[];
      
      for (final item in items) {
        final trackingType = trackingTypeMap[item.itemName] ?? 'location'; // Default to location/bulk
        debugPrint('Item "${item.itemName}" has tracking type: $trackingType');
        
        if (trackingType == 'per_item') {
          individualItems.add(item);
          debugPrint('  -> Added to QR TRACKED items');
        } else {
          bulkItems.add(item);
          debugPrint('  -> Added to BULK items');
        }
      }
      
      debugPrint('Final categorization:');
      debugPrint('  - Bulk items: ${bulkItems.length}');
      debugPrint('  - QR tracked items: ${individualItems.length}');
      
      setState(() {
        _shipmentItems = items;
        _bulkItems = bulkItems;
        _individualItems = individualItems;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('Error loading shipment items: $e');
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading shipment items: $e')),
        );
      }
    }
  }

  Future<void> _updateShipmentStatus(String newStatus) async {
    setState(() {
      _isUpdatingStatus = true;
    });

    try {
      final updatedShipment = await _shipmentService.updateShipmentStatus(_currentShipment.id, newStatus);
      setState(() {
        _currentShipment = updatedShipment;
        _selectedStatus = newStatus;
        _isUpdatingStatus = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Shipment status updated to ${_getStatusLabel(newStatus)}'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isUpdatingStatus = false;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update status: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteShipment() async {
    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Delete Shipment',
            style: GoogleFonts.roboto(
              fontWeight: FontWeight.w600,
            ),
          ),
          content: Text(
            'Are you sure you want to delete this shipment? This action cannot be undone and will remove all associated shipment items.',
            style: GoogleFonts.roboto(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Cancel',
                style: GoogleFonts.roboto(
                  color: Colors.grey[600],
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: Text(
                'Delete',
                style: GoogleFonts.roboto(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    // Show loading dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          content: Row(
            children: [
              const CircularProgressIndicator(),
              const SizedBox(width: 16),
              Text(
                'Deleting shipment...',
                style: GoogleFonts.roboto(),
              ),
            ],
          ),
        );
      },
    );

    try {
      await _shipmentService.deleteShipment(_currentShipment.id);
      
      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        
        // Notify parent if callback is provided
        if (widget.onShipmentDeleted != null) {
          widget.onShipmentDeleted!();
        }
        
        // Only navigate back if we have an app bar (meaning we're in a separate route)
        if (widget.showAppBar) {
          Navigator.of(context).pop(); // Go back to previous screen
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Shipment deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // Close loading dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete shipment: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _onStatusChanged(String? newStatus) {
    if (newStatus != null) {
      setState(() {
        _selectedStatus = newStatus;
      });
    }
  }

  bool _hasStatusChanged() {
    return _selectedStatus != _currentShipment.status;
  }

  List<String> _getAvailableStatuses() {
    if (_currentShipment.type == 'incoming') {
      return ['pending', 'arrived', 'processing', 'complete', 'cancelled'];
    } else {
      return ['pending', 'preparing', 'in_transit', 'delivered', 'cancelled'];
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: widget.showAppBar ? AppBar(
        title: Text(
          'Shipment Details',
          style: GoogleFonts.roboto(
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF4DB6AC),
        foregroundColor: Colors.white,
        elevation: 0,
      ) : null,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Shipment Overview Card
                  _buildShipmentOverviewCard(),
                  const SizedBox(height: 20),
                  
                  // Shipment Items Card
                  _buildShipmentItemsCard(),
                ],
              ),
            ),
    );
  }

  Widget _buildShipmentOverviewCard() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status Update Dropdown and Delete Button
            Row(
              children: [
                Text(
                  'Update Status:',
                  style: GoogleFonts.roboto(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedStatus,
                        isExpanded: true,
                        onChanged: _isUpdatingStatus ? null : _onStatusChanged,
                        items: _getAvailableStatuses().map<DropdownMenuItem<String>>((String status) {
                          return DropdownMenuItem<String>(
                            value: status,
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(status),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  _getStatusLabel(status),
                                  style: GoogleFonts.roboto(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                
                // Confirm Button - only visible when status has changed
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: _hasStatusChanged() ? 100 : 0,
                  child: _hasStatusChanged() 
                    ? ElevatedButton(
                        onPressed: _isUpdatingStatus 
                          ? null 
                          : () => _updateShipmentStatus(_selectedStatus!),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF4DB6AC),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        child: _isUpdatingStatus
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Text(
                              'Confirm',
                              style: GoogleFonts.roboto(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                      )
                    : null,
                ),
                
                const SizedBox(width: 12),
                
                // Delete Button
                ElevatedButton.icon(
                  onPressed: _deleteShipment,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  icon: const Icon(Icons.delete, size: 16),
                  label: Text(
                    'Delete',
                    style: GoogleFonts.roboto(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            
            // Header with type and status
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: _currentShipment.type == 'incoming' 
                        ? Colors.blue.shade100 
                        : Colors.orange.shade100,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _currentShipment.type == 'incoming' 
                            ? Icons.arrow_downward 
                            : Icons.arrow_upward,
                        size: 18,
                        color: _currentShipment.type == 'incoming' 
                            ? Colors.blue.shade700 
                            : Colors.orange.shade700,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _currentShipment.type == 'incoming' ? 'Incoming Shipment' : 'Outgoing Shipment',
                        style: GoogleFonts.roboto(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: _currentShipment.type == 'incoming' 
                              ? Colors.blue.shade700 
                              : Colors.orange.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _getStatusColor(_currentShipment.status).withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _getStatusColor(_currentShipment.status).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    _getStatusLabel(_currentShipment.status),
                    style: GoogleFonts.roboto(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _getStatusColor(_currentShipment.status),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            
            // Shipment details
            _buildDetailRow('Shipment ID', _currentShipment.id),
            _buildDetailRow(
              _currentShipment.type == 'incoming' ? 'Supplier' : 'Customer',
              _currentShipment.type == 'incoming' 
                  ? (_currentShipment.supplierName ?? 'Unknown Supplier')
                  : (_currentShipment.customerName ?? 'Unknown Customer'),
            ),
            _buildDetailRow('Total Quantity', _currentShipment.quantity.toString()),
            _buildDetailRow('Status', _getStatusLabel(_currentShipment.status)),
            _buildDetailRow(
              'Shipment Date',
              '${_currentShipment.shipmentDate.day}/${_currentShipment.shipmentDate.month}/${_currentShipment.shipmentDate.year}',
            ),
            _buildDetailRow(
              'Created',
              '${_currentShipment.createdAt.day}/${_currentShipment.createdAt.month}/${_currentShipment.createdAt.year}',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildShipmentItemsCard() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.inventory_2,
                  color: const Color(0xFF4DB6AC),
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Shipment Items',
                  style: GoogleFonts.roboto(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF4DB6AC),
                  ),
                ),
                const Spacer(),
                if (_isLoading) ...[
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4DB6AC).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${_shipmentItems.length} items',
                      style: GoogleFonts.roboto(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF4DB6AC),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            
            if (_shipmentItems.isEmpty && !_isLoading) ...[
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Column(
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 64,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No items found',
                        style: GoogleFonts.roboto(
                          fontSize: 16,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'This shipment may have been created with the legacy system or no items were added',
                        style: GoogleFonts.roboto(
                          fontSize: 14,
                          color: Colors.grey.shade500,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ] else if (_shipmentItems.isNotEmpty) ...[
              // Tab bar for separating bulk and individual items
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE0E0E0)),
                ),
                child: TabBar(
                  controller: _tabController,
                  indicator: BoxDecoration(
                    color: const Color(0xFF4DB6AC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  indicatorSize: TabBarIndicatorSize.tab,
                  labelColor: Colors.white,
                  unselectedLabelColor: const Color(0xFF0D47A1),
                  dividerColor: Colors.transparent,
                  labelStyle: GoogleFonts.roboto(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  unselectedLabelStyle: GoogleFonts.roboto(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                  tabs: [
                    Tab(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.inventory_2, size: 18),
                            const SizedBox(width: 8),
                            Text('Bulk (${_bulkItems.length})'),
                          ],
                        ),
                      ),
                    ),
                    Tab(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.qr_code_scanner, size: 18),
                            const SizedBox(width: 8),
                            Text('QR Tracked (${_individualItems.length})'),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              
              // Tab view content
              SizedBox(
                height: 400, // Fixed height to prevent overflow in scrollable parent
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    // Bulk items tab
                    _buildItemsList(_bulkItems, isBulk: true),
                    // Individual items tab
                    _buildItemsList(_individualItems, isBulk: false),
                  ],
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildItemsList(List<ShipmentItem> items, {required bool isBulk}) {
    if (items.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE0E0E0)),
        ),
        child: Center(
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isBulk 
                      ? const Color(0xFFFFA726).withValues(alpha: 0.1)
                      : const Color(0xFF4DB6AC).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(50),
                ),
                child: Icon(
                  isBulk ? Icons.inventory_2 : Icons.qr_code_scanner,
                  size: 32,
                  color: isBulk ? const Color(0xFFFFA726) : const Color(0xFF4DB6AC),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'No ${isBulk ? 'bulk' : 'QR tracked'} items',
                style: GoogleFonts.roboto(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF0D47A1),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isBulk 
                    ? 'No location-tracked bulk items in this shipment'
                    : 'No individually tracked items with QR codes or serial numbers',
                style: GoogleFonts.roboto(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 20),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return _buildShipmentItemTile(item, isBulk: isBulk);
      },
    );
  }

  Widget _buildShipmentItemTile(ShipmentItem item, {required bool isBulk}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE0E0E0)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isBulk 
                  ? const Color(0xFFFFA726).withValues(alpha: 0.1)
                  : const Color(0xFF4DB6AC).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isBulk 
                    ? const Color(0xFFFFA726).withValues(alpha: 0.3)
                    : const Color(0xFF4DB6AC).withValues(alpha: 0.3),
              ),
            ),
            child: Icon(
              isBulk ? Icons.inventory_2 : Icons.qr_code_scanner,
              color: isBulk ? const Color(0xFFFFA726) : const Color(0xFF4DB6AC),
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.itemName,
                  style: GoogleFonts.roboto(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF0D47A1),
                  ),
                ),
                if (item.inventoryNumber != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Inventory #: ${item.inventoryNumber}',
                    style: GoogleFonts.roboto(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
                if (!isBulk) ...[
                  // Show serial/QR info for individual items
                  if (item.serialNumber != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.badge, size: 16, color: Colors.grey.shade600),
                        const SizedBox(width: 4),
                        Text(
                          'Serial: ${item.serialNumber}',
                          style: GoogleFonts.roboto(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (item.qrCode != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.qr_code, size: 16, color: Colors.grey.shade600),
                        const SizedBox(width: 4),
                        Text(
                          'QR: ${item.qrCode}',
                          style: GoogleFonts.roboto(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                  // Show placeholder message if no serial or QR code
                  if (item.serialNumber == null && item.qrCode == null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.info_outline, size: 16, color: Colors.orange.shade600),
                        const SizedBox(width: 4),
                        Text(
                          'No item selected for this placeholder',
                          style: GoogleFonts.roboto(
                            fontSize: 13,
                            color: Colors.orange.shade600,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ],
                ] else ...[
                  // Show bulk information
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.widgets, size: 16, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(
                        'Location tracked bulk item',
                        style: GoogleFonts.roboto(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isBulk ? const Color(0xFFFFA726) : const Color(0xFF4DB6AC),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              isBulk ? 'Qty: ${item.quantity}' : 'Tracked',
              style: GoogleFonts.roboto(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: GoogleFonts.roboto(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: Colors.grey.shade600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.roboto(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getStatusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'preparing':
        return 'Preparing';
      case 'in_transit':
        return 'In Transit';
      case 'arrived':
        return 'Arrived';
      case 'processing':
        return 'Processing';
      case 'delivered':
        return 'Delivered';
      case 'complete':
        return 'Complete';
      case 'cancelled':
        return 'Cancelled';
      default:
        return status.toUpperCase();
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'preparing':
        return Colors.blue;
      case 'in_transit':
        return Colors.purple;
      case 'arrived':
        return Colors.green;
      case 'processing':
        return Colors.indigo;
      case 'delivered':
      case 'complete':
        return Colors.green;
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}