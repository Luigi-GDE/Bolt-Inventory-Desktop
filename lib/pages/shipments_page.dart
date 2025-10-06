import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/shipment.dart';
import '../models/inventory_item.dart';
import '../models/supplier.dart';
import '../models/customer.dart';
import '../services/shipment_service.dart';
import '../services/inventory_service.dart';
import '../services/supplier_service.dart';
import '../services/customer_service.dart';
import '../widgets/shipment_wizard_dialog.dart';

class ShipmentsPage extends StatefulWidget {
  const ShipmentsPage({super.key});

  @override
  State<ShipmentsPage> createState() => _ShipmentsPageState();
}

class _ShipmentsPageState extends State<ShipmentsPage> {
  final ShipmentService _shipmentService = ShipmentService();
  final InventoryService _inventoryService = InventoryService();
  final SupplierService _supplierService = SupplierService();
  final CustomerService _customerService = CustomerService();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<Shipment> _shipments = [];
  List<Shipment> _filteredShipments = [];
  List<InventoryItem> _inventoryItems = [];
  List<Supplier> _suppliers = [];
  List<Customer> _customers = [];
  bool _isLoading = true;
  
  // Filter states
  String? _selectedTypeFilter; // 'incoming' or 'outgoing'
  String? _selectedStatusFilter;
  String? _selectedSupplierFilter;
  String? _selectedCustomerFilter;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      setState(() => _isLoading = true);
      
      final results = await Future.wait([
        _shipmentService.getAllShipments(),
        _inventoryService.getAllInventoryItems(),
        _supplierService.getAllSuppliers(),
        _customerService.getAllCustomers(),
      ]);
      
      setState(() {
        _shipments = results[0] as List<Shipment>;
        _inventoryItems = results[1] as List<InventoryItem>;
        _suppliers = results[2] as List<Supplier>;
        _customers = results[3] as List<Customer>;
        _isLoading = false;
      });
      
      _applyFilters();
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading data: $e')),
        );
      }
    }
  }

  void _onSearchChanged() {
    _applyFilters();
  }

  void _applyFilters() {
    List<Shipment> filtered = List.from(_shipments);
    
    // Apply search filter
    final searchTerm = _searchController.text.trim().toLowerCase();
    if (searchTerm.isNotEmpty) {
      filtered = filtered.where((shipment) {
        return (shipment.itemName?.toLowerCase().contains(searchTerm) ?? false) ||
               (shipment.supplierName?.toLowerCase().contains(searchTerm) ?? false) ||
               (shipment.customerName?.toLowerCase().contains(searchTerm) ?? false) ||
               shipment.type.toLowerCase().contains(searchTerm) ||
               _getStatusLabel(shipment.status).toLowerCase().contains(searchTerm);
      }).toList();
    }
    
    // Apply type filter
    if (_selectedTypeFilter != null) {
      filtered = filtered.where((shipment) => shipment.type == _selectedTypeFilter).toList();
    }
    
    // Apply status filter
    if (_selectedStatusFilter != null) {
      filtered = filtered.where((shipment) => shipment.status == _selectedStatusFilter).toList();
    }
    
    // Apply supplier filter
    if (_selectedSupplierFilter != null) {
      filtered = filtered.where((shipment) => shipment.supplierId == _selectedSupplierFilter).toList();
    }
    
    // Apply customer filter
    if (_selectedCustomerFilter != null) {
      filtered = filtered.where((shipment) => shipment.customerId == _selectedCustomerFilter).toList();
    }
    
    setState(() {
      _filteredShipments = filtered;
    });
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Filter Shipments'),
        content: SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Type filter
              DropdownButtonFormField<String>(
                value: _selectedTypeFilter,
                decoration: const InputDecoration(
                  labelText: 'Shipment Type',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('All Types')),
                  const DropdownMenuItem(value: 'incoming', child: Text('Incoming')),
                  const DropdownMenuItem(value: 'outgoing', child: Text('Outgoing')),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedTypeFilter = value;
                  });
                },
              ),
              const SizedBox(height: 16),
              
              // Status filter
              DropdownButtonFormField<String>(
                value: _selectedStatusFilter,
                decoration: const InputDecoration(
                  labelText: 'Status',
                  border: OutlineInputBorder(),
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('All Statuses')),
                  const DropdownMenuItem(value: 'pending', child: Text('Pending')),
                  const DropdownMenuItem(value: 'preparing', child: Text('Preparing')),
                  const DropdownMenuItem(value: 'in_transit', child: Text('In Transit')),
                  const DropdownMenuItem(value: 'arrived', child: Text('Arrived')),
                  const DropdownMenuItem(value: 'processing', child: Text('Processing')),
                  const DropdownMenuItem(value: 'delivered', child: Text('Delivered')),
                  const DropdownMenuItem(value: 'complete', child: Text('Complete')),
                  const DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedStatusFilter = value;
                  });
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _selectedTypeFilter = null;
                _selectedStatusFilter = null;
                _selectedSupplierFilter = null;
                _selectedCustomerFilter = null;
              });
              _applyFilters();
              Navigator.pop(context);
            },
            child: const Text('Clear'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              _applyFilters();
              Navigator.pop(context);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteShipment(String id) async {
    try {
      await _shipmentService.deleteShipment(id);
      _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Shipment deleted successfully'),
            backgroundColor: Theme.of(context).colorScheme.onSurface,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error deleting shipment: $e')),
        );
      }
    }
  }

  Future<void> _showAddShipmentDialog() async {
    final sidebarWidth = MediaQuery.of(context).size.width < 1000 ? 200.0 : 220.0;
    
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Stack(
        children: [
          // Position dialog in the content area only (to the right of navigation)
          Positioned(
            left: sidebarWidth, // Start after the navigation sidebar
            top: 0,
            right: 0,
            bottom: 0,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: (MediaQuery.of(context).size.width - sidebarWidth) * 0.9, // 90% of content area
                  maxHeight: MediaQuery.of(context).size.height * 0.9, // 90% of screen height
                ),
                child: ShipmentWizardDialog(
                  inventoryItems: _inventoryItems,
                  suppliers: _suppliers,
                  customers: _customers,
                  shipmentService: _shipmentService,
                  onSave: () {
                    _loadData();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Shipment created successfully'),
                          backgroundColor: Theme.of(context).colorScheme.onSurface,
                        ),
                      );
                    }
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditShipmentDialog(Shipment shipment) async {
    final sidebarWidth = MediaQuery.of(context).size.width < 1000 ? 200.0 : 220.0;
    
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Stack(
        children: [
          // Position dialog in the content area only (to the right of navigation)
          Positioned(
            left: sidebarWidth, // Start after the navigation sidebar
            top: 0,
            right: 0,
            bottom: 0,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: (MediaQuery.of(context).size.width - sidebarWidth) * 0.9, // 90% of content area
                  maxHeight: MediaQuery.of(context).size.height * 0.9, // 90% of screen height
                ),
                child: ShipmentWizardDialog(
                  shipment: shipment,
                  inventoryItems: _inventoryItems,
                  suppliers: _suppliers,
                  customers: _customers,
                  shipmentService: _shipmentService,
                  onSave: () {
                    _loadData();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text('Shipment updated successfully'),
                          backgroundColor: Theme.of(context).colorScheme.onSurface,
                        ),
                      );
                    }
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: Column(
        children: [
          // Header with search and filters
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                // Search bar
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: "Search shipments by item, supplier, customer, type, or status...",
                        hintStyle: GoogleFonts.roboto(color: Colors.grey.shade500),
                        prefixIcon: Icon(Icons.search, color: Colors.grey.shade400),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        fillColor: Colors.white,
                        filled: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                
                // Filter button
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  decoration: BoxDecoration(
                    color: (_selectedTypeFilter != null || _selectedStatusFilter != null || 
                           _selectedSupplierFilter != null || _selectedCustomerFilter != null)
                        ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: (_selectedTypeFilter != null || _selectedStatusFilter != null || 
                             _selectedSupplierFilter != null || _selectedCustomerFilter != null)
                          ? Theme.of(context).colorScheme.primary
                          : Colors.grey.shade300,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 10,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _showFilterDialog,
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.tune,
                              color: (_selectedTypeFilter != null || _selectedStatusFilter != null || 
                                     _selectedSupplierFilter != null || _selectedCustomerFilter != null)
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.grey.shade600,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              "Filters",
                              style: GoogleFonts.roboto(
                                color: (_selectedTypeFilter != null || _selectedStatusFilter != null || 
                                       _selectedSupplierFilter != null || _selectedCustomerFilter != null)
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (_selectedTypeFilter != null || _selectedStatusFilter != null || 
                                _selectedSupplierFilter != null || _selectedCustomerFilter != null)
                              Container(
                                margin: const EdgeInsets.only(left: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  ((_selectedTypeFilter != null ? 1 : 0) + 
                                   (_selectedStatusFilter != null ? 1 : 0) + 
                                   (_selectedSupplierFilter != null ? 1 : 0) + 
                                   (_selectedCustomerFilter != null ? 1 : 0)).toString(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                
                // Add button
                ElevatedButton.icon(
                  onPressed: _showAddShipmentDialog,
                  icon: const Icon(Icons.add),
                  label: const Text('New Shipment'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    minimumSize: const Size(0, 56), // Match the search field height
                  ),
                ),
              ],
            ),
          ),

          // Content
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredShipments.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.local_shipping_outlined,
                              size: 64,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _shipments.isEmpty ? 'No shipments found' : 'No shipments match your filters',
                              style: GoogleFonts.roboto(
                                fontSize: 18,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _shipments.isEmpty 
                                  ? 'Create your first shipment to get started'
                                  : 'Try adjusting your search or filter criteria',
                              style: GoogleFonts.roboto(
                                fontSize: 14,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Scrollbar(
                        controller: _scrollController,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 24, top: 24, bottom: 24, right: 8),
                          child: ScrollConfiguration(
                            behavior: ScrollConfiguration.of(context).copyWith(
                              scrollbars: false,
                            ),
                            child: ListView.builder(
                              controller: _scrollController,
                              itemCount: _filteredShipments.length,
                              itemBuilder: (context, index) {
                                final shipment = _filteredShipments[index];
                                return Padding(
                                  padding: const EdgeInsets.only(right: 16),
                                  child: _buildShipmentCard(shipment),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildShipmentCard(Shipment shipment) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: shipment.type == 'incoming' 
                        ? Colors.blue.shade100 
                        : Colors.orange.shade100,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        shipment.type == 'incoming' 
                            ? Icons.arrow_downward 
                            : Icons.arrow_upward,
                        size: 16,
                        color: shipment.type == 'incoming' 
                            ? Colors.blue.shade700 
                            : Colors.orange.shade700,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        shipment.type == 'incoming' ? 'Incoming' : 'Outgoing',
                        style: GoogleFonts.roboto(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: shipment.type == 'incoming' 
                              ? Colors.blue.shade700 
                              : Colors.orange.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    switch (value) {
                      case 'edit':
                        _showEditShipmentDialog(shipment);
                        break;
                      case 'update_status':
                        _showUpdateStatusDialog(shipment);
                        break;
                      case 'delete':
                        _showDeleteConfirmation(shipment);
                        break;
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit),
                          SizedBox(width: 8),
                          Text('Edit'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'update_status',
                      child: Row(
                        children: [
                          Icon(Icons.track_changes),
                          SizedBox(width: 8),
                          Text('Update Status'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Delete', style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Details
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (shipment.itemName != null) ...[
                        Text(
                          'Item',
                          style: GoogleFonts.roboto(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        Text(
                          shipment.itemName!,
                          style: GoogleFonts.roboto(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Text(
                        shipment.type == 'incoming' ? 'Supplier' : 'Customer',
                        style: GoogleFonts.roboto(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      Text(
                        shipment.type == 'incoming' 
                            ? (shipment.supplierName ?? 'Unknown Supplier')
                            : (shipment.customerName ?? 'Unknown Customer'),
                        style: GoogleFonts.roboto(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Quantity',
                        style: GoogleFonts.roboto(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      Text(
                        shipment.quantity.toString(),
                        style: GoogleFonts.roboto(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Status',
                        style: GoogleFonts.roboto(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      Text(
                        _getStatusLabel(shipment.status),
                        style: GoogleFonts.roboto(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // Progress dots
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Progress',
                  style: GoogleFonts.roboto(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey.shade600,
                  ),
                ),
                const SizedBox(height: 8),
                _buildShipmentProgressDots(shipment.status, shipment.type),
              ],
            ),

            const SizedBox(height: 16),

            // Date
            Row(
              children: [
                Icon(Icons.calendar_today, size: 16, color: Colors.grey.shade600),
                const SizedBox(width: 8),
                Text(
                  'Shipment Date: ${shipment.shipmentDate.day}/${shipment.shipmentDate.month}/${shipment.shipmentDate.year}',
                  style: GoogleFonts.roboto(
                    fontSize: 12,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ],
        ),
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
        return status;
    }
  }

  // Build dot-based progress indicator for shipment cards
  Widget _buildShipmentProgressDots(String status, String type) {
    List<String> stages;
    List<String> stageLabels;
    
    if (type == 'incoming') {
      stages = ['pending', 'in_transit', 'arrived', 'processing', 'complete'];
      stageLabels = ['Pending', 'In Transit', 'Arrived', 'Processing', 'Complete'];
    } else {
      stages = ['pending', 'preparing', 'in_transit', 'delivered'];
      stageLabels = ['Pending', 'Preparing', 'In Transit', 'Delivered'];
    }
    
    int currentStageIndex = stages.indexOf(status);
    if (currentStageIndex == -1) {
      // Handle cancelled or unknown status
      currentStageIndex = status == 'cancelled' ? -1 : 0;
    }
    
    return Stack(
      children: [
        // Connecting lines behind the dots
        Positioned(
          top: 8, // Center vertically with the dots (16px dot height / 2)
          left: 0,
          right: 0,
          child: Row(
            children: List.generate(stages.length, (stageIndex) {
              if (stageIndex == 0) {
                // First stage: half spacer + dot center
                return Expanded(
                  child: Row(
                    children: [
                      Expanded(child: Container()), // Half spacer
                      Container(width: 16), // Dot space
                      if (stages.length > 1)
                        Expanded(
                          child: Container(
                            height: 2,
                            decoration: BoxDecoration(
                              color: status == 'cancelled'
                                  ? Colors.red.shade300
                                  : (1 <= currentStageIndex)
                                      ? Theme.of(context).colorScheme.primary
                                      : Colors.grey.shade300,
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              } else if (stageIndex == stages.length - 1) {
                // Last stage: line + dot center + half spacer
                return Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 2,
                          decoration: BoxDecoration(
                            color: status == 'cancelled'
                                ? Colors.red.shade300
                                : (stageIndex <= currentStageIndex)
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.grey.shade300,
                          ),
                        ),
                      ),
                      Container(width: 16), // Dot space
                      Expanded(child: Container()), // Half spacer
                    ],
                  ),
                );
              } else {
                // Middle stages: line + dot + line
                return Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 2,
                          decoration: BoxDecoration(
                            color: status == 'cancelled'
                                ? Colors.red.shade300
                                : (stageIndex <= currentStageIndex)
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.grey.shade300,
                          ),
                        ),
                      ),
                      Container(width: 16), // Dot space
                      Expanded(
                        child: Container(
                          height: 2,
                          decoration: BoxDecoration(
                            color: status == 'cancelled'
                                ? Colors.red.shade300
                                : ((stageIndex + 1) <= currentStageIndex)
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.grey.shade300,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }
            }),
          ),
        ),
        
        // Dots and labels in perfectly aligned columns
        Row(
          children: List.generate(stages.length, (stageIndex) {
            final isCompleted = stageIndex < currentStageIndex;
            final isCurrent = stageIndex == currentStageIndex;
            final isCancelled = status == 'cancelled';
            
            return Expanded(
              child: Column(
                children: [
                  // Stage dot - centered in the column
                  Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isCancelled 
                          ? Colors.red.shade400
                          : (isCompleted || isCurrent)
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey.shade300,
                      border: Border.all(
                        color: isCancelled
                            ? Colors.red.shade600
                            : (isCompleted || isCurrent)
                                ? Theme.of(context).colorScheme.primary
                                : Colors.grey.shade400,
                        width: 1,
                      ),
                    ),
                    child: Center(
                      child: isCompleted 
                          ? Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 10,
                            )
                          : isCancelled
                              ? Icon(
                                  Icons.close,
                                  color: Colors.white,
                                  size: 10,
                                )
                              : Container(),
                    ),
                  ),
                  
                  const SizedBox(height: 6),
                  
                  // Stage label - centered beneath the dot
                  Container(
                    alignment: Alignment.center,
                    child: Text(
                      stageLabels[stageIndex],
                      textAlign: TextAlign.center,
                      style: GoogleFonts.roboto(
                        fontSize: 9,
                        fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
                        color: isCancelled
                            ? Colors.red.shade600
                            : (isCompleted || isCurrent)
                                ? Theme.of(context).colorScheme.primary
                                : Colors.grey.shade600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
      ],
    );
  }

  void _showUpdateStatusDialog(Shipment shipment) {
    String selectedStatus = shipment.status;
    
    // Get appropriate status options based on shipment type
    List<String> statusOptions;
    if (shipment.type == 'incoming') {
      statusOptions = ['pending', 'in_transit', 'arrived', 'processing', 'complete', 'cancelled'];
    } else {
      statusOptions = ['pending', 'preparing', 'in_transit', 'delivered', 'cancelled'];
    }
    
    // Ensure current status is always included in options (in case of legacy data)
    if (!statusOptions.contains(shipment.status)) {
      statusOptions.add(shipment.status);
    }

    final sidebarWidth = MediaQuery.of(context).size.width < 1000 ? 200.0 : 220.0;

    showDialog(
      context: context,
      builder: (context) => Stack(
        children: [
          // Position dialog in the content area only (to the right of navigation)
          Positioned(
            left: sidebarWidth, // Start after the navigation sidebar
            top: 0,
            right: 0,
            bottom: 0,
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: (MediaQuery.of(context).size.width - sidebarWidth) * 0.8, // 80% of content area
                  maxHeight: MediaQuery.of(context).size.height * 0.7, // 70% of screen height
                ),
                child: StatefulBuilder(
                  builder: (context, setState) => AlertDialog(
                    title: const Text('Update Shipment Status'),
                    content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Current Status: ${_getStatusLabel(shipment.status)}'),
                        const SizedBox(height: 16),
                        const Text('Select New Status:'),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: selectedStatus,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                          items: statusOptions.map((status) {
                            return DropdownMenuItem(
                              value: status,
                              child: Text(_getStatusLabel(status)),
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
                      ],
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('Cancel'),
                      ),
                      ElevatedButton(
                        onPressed: selectedStatus == shipment.status 
                            ? null 
                            : () {
                                Navigator.pop(context);
                                _updateShipmentStatus(shipment, selectedStatus);
                              },
                        child: const Text('Update'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _updateShipmentStatus(Shipment shipment, String newStatus) async {
    try {
      await _shipmentService.updateShipmentStatus(shipment.id, newStatus);
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Shipment status updated to ${_getStatusLabel(newStatus)}'),
            backgroundColor: Theme.of(context).colorScheme.onSurface,
          ),
        );
        
        // Refresh the shipments list
        _loadData();
      }
    } catch (e) {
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

  void _showDeleteConfirmation(Shipment shipment) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Shipment'),
        content: const Text('Are you sure you want to delete this shipment? This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _deleteShipment(shipment.id);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}