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

class _ShipmentsPageState extends State<ShipmentsPage> with TickerProviderStateMixin {
  final ShipmentService _shipmentService = ShipmentService();
  final InventoryService _inventoryService = InventoryService();
  final SupplierService _supplierService = SupplierService();
  final CustomerService _customerService = CustomerService();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  late TabController _tabController;

  List<Shipment> _shipments = [];
  List<InventoryItem> _inventoryItems = [];
  List<Supplier> _suppliers = [];
  List<Customer> _customers = [];
  bool _isLoading = true;
  
  // Filter states
  String? _selectedTypeFilter; // 'incoming', 'outgoing', or null for all
  String? _selectedStatusFilter;
  DateTime? _startDateFilter;
  DateTime? _endDateFilter;
  String _sortOrder = 'newest'; // 'newest', 'oldest', 'name_asc', 'name_desc'

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this); // 3 tabs: Incoming, Outgoing, Completed
    _searchController.addListener(_onSearchChanged);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      if (mounted) {
        setState(() => _isLoading = true);
      }
      
      final results = await Future.wait([
        _shipmentService.getAllShipments(),
        _inventoryService.getAllInventoryItems(),
        _supplierService.getAllSuppliers(),
        _customerService.getAllCustomers(),
      ]);
      
      if (mounted) {
        setState(() {
          _shipments = results[0] as List<Shipment>;
          _inventoryItems = results[1] as List<InventoryItem>;
          _suppliers = results[2] as List<Supplier>;
          _customers = results[3] as List<Customer>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading data: $e')),
        );
      }
    }
  }

  void _onSearchChanged() {
    if (mounted) {
      setState(() {
        // Trigger rebuild for tab content to apply new search filters
      });
    }
  }

  // Get shipments by category for tabs
  List<Shipment> _getIncomingShipments() {
    return _shipments.where((shipment) => 
      shipment.type == 'incoming' && 
      shipment.status != 'completed' && 
      shipment.status != 'cancelled' &&
      shipment.status != 'delivered' &&
      shipment.status != 'complete'
    ).toList();
  }

  List<Shipment> _getOutgoingShipments() {
    return _shipments.where((shipment) => 
      shipment.type == 'outgoing' && 
      shipment.status != 'completed' && 
      shipment.status != 'cancelled' &&
      shipment.status != 'delivered' &&
      shipment.status != 'complete'
    ).toList();
  }

  List<Shipment> _getCompletedShipments() {
    return _shipments.where((shipment) => 
      shipment.status == 'completed' || 
      shipment.status == 'cancelled' ||
      shipment.status == 'delivered' ||
      shipment.status == 'complete'
    ).toList();
  }

  // Apply search and filters to a specific shipment list
  List<Shipment> _applyFiltersToList(List<Shipment> shipments) {
    List<Shipment> filtered = List.from(shipments);
    
    // Apply search filter
    if (_searchController.text.isNotEmpty) {
      final searchTerm = _searchController.text.toLowerCase();
      filtered = filtered.where((shipment) {
        // Get supplier name - try shipment's direct field first, then lookup
        String supplierName = 'Unknown Supplier';
        if (shipment.supplierName != null && shipment.supplierName!.isNotEmpty) {
          supplierName = shipment.supplierName!;
        } else {
          final supplier = _suppliers.firstWhere(
            (s) => s.id == shipment.supplierId,
            orElse: () => Supplier(
              id: '', 
              name: 'Unknown Supplier', 
              contactInfo: null, 
              createdAt: DateTime.now()
            ),
          );
          supplierName = supplier.name;
        }
        
        // Get customer name - try shipment's direct field first, then lookup
        String customerName = 'Unknown Customer';
        if (shipment.customerName != null && shipment.customerName!.isNotEmpty) {
          customerName = shipment.customerName!;
        } else {
          final customer = _customers.firstWhere(
            (c) => c.id == shipment.customerId,
            orElse: () => Customer(
              id: '', 
              name: 'Unknown Customer', 
              contactInfo: null, 
              createdAt: DateTime.now()
            ),
          );
          customerName = customer.name;
        }
        
        // Get item name from shipment items
        String itemName = shipment.itemsSummary;
        
        // Search across multiple fields
        return shipment.id.toLowerCase().contains(searchTerm) ||
               supplierName.toLowerCase().contains(searchTerm) ||
               customerName.toLowerCase().contains(searchTerm) ||
               itemName.toLowerCase().contains(searchTerm) ||
               _getStatusLabel(shipment.status).toLowerCase().contains(searchTerm) ||
               shipment.type.toLowerCase().contains(searchTerm) ||
               shipment.quantity.toString().contains(searchTerm);
      }).toList();
    }
    
    // Apply shipment type filter
    if (_selectedTypeFilter != null) {
      filtered = filtered.where((shipment) => shipment.type == _selectedTypeFilter).toList();
    }
    
    // Apply status filter
    if (_selectedStatusFilter != null) {
      filtered = filtered.where((shipment) => shipment.status == _selectedStatusFilter).toList();
    }
    
    // Apply date range filter
    if (_startDateFilter != null || _endDateFilter != null) {
      filtered = filtered.where((shipment) {
        // Use shipment date for filtering (more relevant than created date)
        final shipmentDate = shipment.shipmentDate;
        
        // Normalize dates to start of day for accurate comparison
        final shipmentDay = DateTime(shipmentDate.year, shipmentDate.month, shipmentDate.day);
        
        bool passesStartDate = true;
        bool passesEndDate = true;
        
        if (_startDateFilter != null) {
          final startDay = DateTime(_startDateFilter!.year, _startDateFilter!.month, _startDateFilter!.day);
          passesStartDate = shipmentDay.isAtSameMomentAs(startDay) || shipmentDay.isAfter(startDay);
        }
        
        if (_endDateFilter != null) {
          final endDay = DateTime(_endDateFilter!.year, _endDateFilter!.month, _endDateFilter!.day);
          passesEndDate = shipmentDay.isAtSameMomentAs(endDay) || shipmentDay.isBefore(endDay);
        }
        
        return passesStartDate && passesEndDate;
      }).toList();
    }
    
    // Apply sorting
    filtered.sort((a, b) {
      switch (_sortOrder) {
        case 'oldest':
          return a.createdAt.compareTo(b.createdAt);
        case 'name_asc':
          final aSupplier = _suppliers.firstWhere(
            (s) => s.id == a.supplierId,
            orElse: () => Supplier(id: '', name: '', contactInfo: null, createdAt: DateTime.now()),
          );
          final bSupplier = _suppliers.firstWhere(
            (s) => s.id == b.supplierId,
            orElse: () => Supplier(id: '', name: '', contactInfo: null, createdAt: DateTime.now()),
          );
          return aSupplier.name.toLowerCase().compareTo(bSupplier.name.toLowerCase());
        case 'name_desc':
          final aSupplier = _suppliers.firstWhere(
            (s) => s.id == a.supplierId,
            orElse: () => Supplier(id: '', name: '', contactInfo: null, createdAt: DateTime.now()),
          );
          final bSupplier = _suppliers.firstWhere(
            (s) => s.id == b.supplierId,
            orElse: () => Supplier(id: '', name: '', contactInfo: null, createdAt: DateTime.now()),
          );
          return bSupplier.name.toLowerCase().compareTo(aSupplier.name.toLowerCase());
        case 'newest':
        default:
          return b.createdAt.compareTo(a.createdAt);
      }
    });
    
    return filtered;
  }

  int _getActiveFilterCount() {
    int count = 0;
    if (_selectedTypeFilter != null) count++;
    if (_selectedStatusFilter != null) count++;
    if (_startDateFilter != null) count++;
    if (_endDateFilter != null) count++;
    if (_sortOrder != 'newest') count++;
    return count;
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 500,
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(20),
                    topRight: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.tune,
                      color: Theme.of(context).colorScheme.primary,
                      size: 24,
                    ),
                    const SizedBox(width: 12),
                    Text(
                      'Filter & Sort Shipments',
                      style: GoogleFonts.roboto(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        Icons.close,
                        color: Colors.grey.shade600,
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.white,
                        shape: const CircleBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              
              // Content
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Shipment Type Filter Section
                      _buildFilterSection(
                        'Shipment Type',
                        Icons.swap_horiz_outlined,
                        DropdownButtonFormField<String>(
                          value: _selectedTypeFilter,
                          decoration: InputDecoration(
                            hintText: 'Select type',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey.shade300),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey.shade300),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          items: const [
                            DropdownMenuItem(value: null, child: Text('All Types')),
                            DropdownMenuItem(value: 'incoming', child: Text('Incoming')),
                            DropdownMenuItem(value: 'outgoing', child: Text('Outgoing')),
                          ],
                          onChanged: (value) {
                            if (mounted) {
                              setState(() {
                                _selectedTypeFilter = value;
                              });
                            }
                          },
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Status Filter Section
                      _buildFilterSection(
                        'Status',
                        Icons.flag_outlined,
                        DropdownButtonFormField<String>(
                          value: _selectedStatusFilter,
                          decoration: InputDecoration(
                            hintText: 'Select status',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey.shade300),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey.shade300),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                            if (mounted) {
                              setState(() {
                                _selectedStatusFilter = value;
                              });
                            }
                          },
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Date Range Filter Section
                      _buildFilterSection(
                        'Date Range',
                        Icons.calendar_today_outlined,
                        Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () => _selectDate(context, true),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                      decoration: BoxDecoration(
                                        border: Border.all(color: Colors.grey.shade300),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.date_range, color: Colors.grey.shade600, size: 20),
                                          const SizedBox(width: 8),
                                          Text(
                                            _startDateFilter != null 
                                                ? _formatDate(_startDateFilter!)
                                                : 'Start Date',
                                            style: GoogleFonts.roboto(
                                              color: _startDateFilter != null ? Colors.black : Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: InkWell(
                                    onTap: () => _selectDate(context, false),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                      decoration: BoxDecoration(
                                        border: Border.all(color: Colors.grey.shade300),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.date_range, color: Colors.grey.shade600, size: 20),
                                          const SizedBox(width: 8),
                                          Text(
                                            _endDateFilter != null 
                                                ? _formatDate(_endDateFilter!)
                                                : 'End Date',
                                            style: GoogleFonts.roboto(
                                              color: _endDateFilter != null ? Colors.black : Colors.grey.shade600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (_startDateFilter != null || _endDateFilter != null) ...[
                              const SizedBox(height: 8),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  onPressed: () {
                                    if (mounted) {
                                      setState(() {
                                        _startDateFilter = null;
                                        _endDateFilter = null;
                                      });
                                    }
                                  },
                                  icon: const Icon(Icons.clear, size: 16),
                                  label: const Text('Clear dates'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: Colors.grey.shade600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      
                      const SizedBox(height: 24),
                      
                      // Sort Order Section
                      _buildFilterSection(
                        'Sort Order',
                        Icons.sort_outlined,
                        DropdownButtonFormField<String>(
                          value: _sortOrder,
                          decoration: InputDecoration(
                            hintText: 'Select sort order',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey.shade300),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Colors.grey.shade300),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
                            ),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                          items: const [
                            DropdownMenuItem(value: 'newest', child: Text('Newest First')),
                            DropdownMenuItem(value: 'oldest', child: Text('Oldest First')),
                            DropdownMenuItem(value: 'name_asc', child: Text('Name (A-Z)')),
                            DropdownMenuItem(value: 'name_desc', child: Text('Name (Z-A)')),
                          ],
                          onChanged: (value) {
                            if (mounted) {
                              setState(() {
                                _sortOrder = value!;
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              // Footer with actions
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(20),
                    bottomRight: Radius.circular(20),
                  ),
                ),
                child: Row(
                  children: [
                    // Clear all button
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          if (mounted) {
                            setState(() {
                              _selectedTypeFilter = null;
                              _selectedStatusFilter = null;
                              _startDateFilter = null;
                              _endDateFilter = null;
                              _sortOrder = 'newest';
                            });
                          }
                          Navigator.pop(context);
                        },
                        icon: const Icon(Icons.clear_all),
                        label: const Text('Clear All'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.grey.shade700,
                          side: BorderSide(color: Colors.grey.shade300),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    // Apply filters button
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          if (mounted) {
                            setState(() {
                              // Trigger rebuild with current filter selections
                            });
                          }
                          Navigator.pop(context);
                        },
                        icon: const Icon(Icons.check),
                        label: const Text('Apply Filters'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          elevation: 2,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterSection(String title, IconData icon, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              color: Theme.of(context).colorScheme.primary,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: GoogleFonts.roboto(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }

  Future<void> _selectDate(BuildContext context, bool isStartDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: isStartDate 
          ? (_startDateFilter ?? DateTime.now())
          : (_endDateFilter ?? DateTime.now()),
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: Theme.of(context).colorScheme.primary,
            ),
          ),
          child: child!,
        );
      },
    );
    
    if (picked != null && mounted) {
      setState(() {
        if (isStartDate) {
          _startDateFilter = picked;
          // Validate that start date is not after end date
          if (_endDateFilter != null && picked.isAfter(_endDateFilter!)) {
            _endDateFilter = null; // Clear end date if it's now invalid
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('End date cleared because start date was set after it'),
                duration: Duration(seconds: 2),
              ),
            );
          }
        } else {
          // Validate that end date is not before start date
          if (_startDateFilter != null && picked.isBefore(_startDateFilter!)) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('End date cannot be before start date'),
                backgroundColor: Colors.red,
                duration: Duration(seconds: 2),
              ),
            );
            return; // Don't set the end date
          }
          _endDateFilter = picked;
        }
      });
    }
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
                        hintText: "Search by item name, supplier, customer, shipment ID, status, or quantity...",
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
                    color: (_selectedStatusFilter != null || 
                           _startDateFilter != null ||
                           _endDateFilter != null ||
                           _sortOrder != 'newest')
                        ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: (_selectedStatusFilter != null || 
                             _startDateFilter != null ||
                             _endDateFilter != null ||
                             _sortOrder != 'newest')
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
                              color: (_selectedStatusFilter != null || 
                                     _startDateFilter != null ||
                                     _endDateFilter != null ||
                                     _sortOrder != 'newest')
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.grey.shade600,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              "Filters",
                              style: GoogleFonts.roboto(
                                color: (_selectedStatusFilter != null || 
                                       _startDateFilter != null ||
                                       _endDateFilter != null ||
                                       _sortOrder != 'newest')
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (_selectedStatusFilter != null || 
                                _startDateFilter != null ||
                                _endDateFilter != null ||
                                _sortOrder != 'newest')
                              Container(
                                margin: const EdgeInsets.only(left: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  _getActiveFilterCount().toString(),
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

          // Tab Bar
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: TabBar(
              controller: _tabController,
              tabs: const [
                Tab(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text('Incoming', style: TextStyle(fontSize: 16)),
                  ),
                ),
                Tab(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text('Outgoing', style: TextStyle(fontSize: 16)),
                  ),
                ),
                Tab(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text('Completed', style: TextStyle(fontSize: 16)),
                  ),
                ),
              ],
              labelColor: Theme.of(context).colorScheme.primary,
              unselectedLabelColor: Colors.grey.shade600,
              indicatorColor: Theme.of(context).colorScheme.primary,
              indicatorWeight: 3,
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.grey.shade200,
            ),
          ),

          // Tab Content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildShipmentTabContent(_getIncomingShipments()),
                _buildShipmentTabContent(_getOutgoingShipments()),
                _buildShipmentTabContent(_getCompletedShipments()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShipmentTabContent(List<Shipment> shipments) {
    final filteredShipments = _applyFiltersToList(shipments);
    
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    
    if (filteredShipments.isEmpty) {
      return Center(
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
              shipments.isEmpty ? 'No shipments found' : 'No shipments match your filters',
              style: GoogleFonts.roboto(
                fontSize: 18,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              shipments.isEmpty 
                  ? 'Create your first shipment to get started'
                  : 'Try adjusting your search or filter criteria',
              style: GoogleFonts.roboto(
                fontSize: 14,
                color: Colors.grey.shade500,
              ),
            ),
          ],
        ),
      );
    }
    
    return Scrollbar(
      controller: _scrollController,
      child: Padding(
        padding: const EdgeInsets.only(left: 24, top: 24, bottom: 24, right: 8),
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            scrollbars: false,
          ),
          child: ListView.builder(
            controller: _scrollController,
            itemCount: filteredShipments.length,
            itemBuilder: (context, index) {
              final shipment = filteredShipments[index];
              return Padding(
                padding: const EdgeInsets.only(right: 16),
                child: _buildShipmentCard(shipment),
              );
            },
          ),
        ),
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
                          Icon(Icons.delete, color: Color(0xFFFFA726)),
                          SizedBox(width: 8),
                          Text('Delete', style: TextStyle(color: Color(0xFFFFA726))),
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
                      if (shipment.items.isNotEmpty) ...[
                        Text(
                          'Items',
                          style: GoogleFonts.roboto(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        Text(
                          shipment.itemsSummary,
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
                                  ? Color(0xFFFFA726)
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
                                ? Color(0xFFFFA726)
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
                                ? Color(0xFFFFA726)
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
                                ? Color(0xFFFFA726)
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
                          ? Color(0xFFFFA726)
                          : (isCompleted || isCurrent)
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey.shade300,
                      border: Border.all(
                        color: isCancelled
                            ? Color(0xFFFFA726)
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
                            ? Color(0xFFFFA726)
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
                            if (value != null && mounted) {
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
            backgroundColor: Color(0xFFFFA726),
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
            style: ElevatedButton.styleFrom(backgroundColor: Color(0xFFFFA726)),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}