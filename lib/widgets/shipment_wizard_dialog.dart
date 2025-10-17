import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/shipment.dart';
import '../models/inventory_item.dart';
import '../models/supplier.dart';
import '../models/customer.dart';
import '../services/shipment_service.dart';
import '../services/customer_service.dart';
// inventory creation moved to main Inventory page; no inline wizard here
import '../main.dart';

enum ShipmentWizardStep {
  basic,       // Type, basic info
  party,       // Supplier/Customer (with option to create new)
  inventory,   // Item selection (with option to create new)
  details,     // Quantity, status, notes
  review       // Final review
}

class ShipmentWizardDialog extends StatefulWidget {
  final Shipment? shipment;
  final List<InventoryItem> inventoryItems;
  final List<Supplier> suppliers;
  final List<Customer> customers;
  final ShipmentService shipmentService;
  final VoidCallback onSave;

  const ShipmentWizardDialog({
    super.key,
    this.shipment,
    required this.inventoryItems,
    required this.suppliers,
    required this.customers,
    required this.shipmentService,
    required this.onSave,
  });

  @override
  State<ShipmentWizardDialog> createState() => _ShipmentWizardDialogState();
}

class _ShipmentWizardDialogState extends State<ShipmentWizardDialog> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  
  // Wizard navigation
  ShipmentWizardStep _currentStep = ShipmentWizardStep.basic;
  final PageController _pageController = PageController();
  
  // Form data
  String? _selectedSupplierId;
  String? _selectedCustomerId;
  String _selectedType = 'incoming';
  String _selectedStatus = 'pending';
  DateTime _shipmentDate = DateTime.now();
  bool _isLoading = false;
  
  // Multiple items selection for new schema
  final List<InventoryItem> _selectedItems = [];
  bool _showItemSearch = false;
  final Map<String, int> _itemQuantities = {}; // Track quantities for each item
  
  // New customer form state
  bool _showNewCustomerForm = false;
  final TextEditingController _newCustomerNameController = TextEditingController();
  final TextEditingController _newCustomerContactController = TextEditingController();
  final GlobalKey<FormState> _newCustomerFormKey = GlobalKey<FormState>();
  bool _isCreatingCustomer = false;
  
  // Search functionality
  final TextEditingController _inventorySearchController = TextEditingController();
  final TextEditingController _customerSearchController = TextEditingController();
  final TextEditingController _supplierSearchController = TextEditingController();
  List<InventoryItem> _filteredInventoryItems = [];
  List<Customer> _filteredCustomers = [];
  List<Supplier> _filteredSuppliers = [];
  
  // Search results display
  bool _showInventorySearchResults = false;
  bool _showCustomerSearchResults = false;
  bool _showSupplierSearchResults = false;
  
  // Services for creating new items (none needed here when navigating to Inventory page)
  
  // Dynamic lists (for newly created items)
  List<InventoryItem> _allInventoryItems = [];
  List<Supplier> _allSuppliers = [];
  List<Customer> _allCustomers = [];

  @override
  void initState() {
    super.initState();
    
    // Initialize dynamic lists with existing data
    _allInventoryItems = List.from(widget.inventoryItems);
    _allSuppliers = List.from(widget.suppliers);
    _allCustomers = List.from(widget.customers);
    
    // Initialize filtered lists
    _filteredInventoryItems = List.from(_allInventoryItems);
    _filteredSuppliers = List.from(_allSuppliers);
    _filteredCustomers = List.from(_allCustomers);
    
    // Add search listeners
    _inventorySearchController.addListener(_filterInventoryItems);
    _customerSearchController.addListener(_filterCustomers);
    _supplierSearchController.addListener(_filterSuppliers);
    
  // Note: inline inventory creation removed; navigation to Inventory page is used instead.
    
    if (widget.shipment != null) {
      final shipment = widget.shipment!;
      _selectedSupplierId = shipment.supplierId;
      _selectedCustomerId = shipment.customerId;
      _selectedType = shipment.type;
      _selectedStatus = shipment.status;
      _shipmentDate = shipment.shipmentDate;
      _quantityController.text = shipment.quantity.toString();
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _pageController.dispose();
    _newCustomerNameController.dispose();
    _newCustomerContactController.dispose();
    _inventorySearchController.dispose();
    _customerSearchController.dispose();
    _supplierSearchController.dispose();
    super.dispose();
  }

  // Wizard navigation methods
  void _nextStep() {
    if (_currentStep.index < ShipmentWizardStep.values.length - 1) {
      setState(() {
        _currentStep = ShipmentWizardStep.values[_currentStep.index + 1];
      });
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _previousStep() {
    if (_currentStep.index > 0) {
      setState(() {
        _currentStep = ShipmentWizardStep.values[_currentStep.index - 1];
      });
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  // Search filter methods
  void _filterInventoryItems() {
    final query = _inventorySearchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredInventoryItems = [];
        _showInventorySearchResults = false;
      } else {
        _filteredInventoryItems = _allInventoryItems.where((item) {
          return item.itemName.toLowerCase().contains(query) ||
                 item.inventoryNumber.toLowerCase().contains(query);
        }).take(5).toList(); // Limit to top 5 results
        _showInventorySearchResults = _filteredInventoryItems.isNotEmpty;
      }
    });
  }

  void _filterCustomers() {
    final query = _customerSearchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredCustomers = [];
        _showCustomerSearchResults = false;
      } else {
        _filteredCustomers = _allCustomers.where((customer) {
          return customer.name.toLowerCase().contains(query) ||
                 (customer.contactInfo?.toLowerCase().contains(query) ?? false);
        }).take(5).toList(); // Limit to top 5 results
        _showCustomerSearchResults = _filteredCustomers.isNotEmpty;
      }
    });
  }

  void _filterSuppliers() {
    final query = _supplierSearchController.text.toLowerCase();
    setState(() {
      if (query.isEmpty) {
        _filteredSuppliers = [];
        _showSupplierSearchResults = false;
      } else {
        _filteredSuppliers = _allSuppliers.where((supplier) {
          return supplier.name.toLowerCase().contains(query) ||
                 (supplier.contactInfo?.toLowerCase().contains(query) ?? false);
        }).take(5).toList(); // Limit to top 5 results
        _showSupplierSearchResults = _filteredSuppliers.isNotEmpty;
      }
    });
  }

  bool _canProceedFromCurrentStep() {
    switch (_currentStep) {
      case ShipmentWizardStep.basic:
        return _selectedType.isNotEmpty;
      case ShipmentWizardStep.party:
        return (_selectedType == 'incoming' && _selectedSupplierId != null) ||
               (_selectedType == 'outgoing' && _selectedCustomerId != null);
      case ShipmentWizardStep.inventory:
        return _selectedItems.isNotEmpty;
      case ShipmentWizardStep.details:
        // Since quantity field was removed, just check if we have required details
        // In this case, status is required
        return _selectedStatus.isNotEmpty;
      case ShipmentWizardStep.review:
        return true;
    }
  }

  Future<void> _save() async {
    // Validate that we have all required data
    if (_selectedItems.isEmpty) {
      _showErrorSnackBar('Please select at least one inventory item');
      return;
    }

    if (_selectedType == 'outgoing' && _selectedCustomerId == null) {
      _showErrorSnackBar('Please select a customer for outgoing shipment');
      return;
    }

    if (_selectedType == 'incoming' && _selectedSupplierId == null) {
      _showErrorSnackBar('Please select a supplier for incoming shipment');
      return;
    }

    // Calculate total quantity from all selected items
    final totalQuantity = _itemQuantities.values.fold<int>(0, (sum, quantity) => sum + quantity);
    
    if (totalQuantity <= 0) {
      _showErrorSnackBar('Please set valid quantities for all items');
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (widget.shipment == null) {
        // Prepare items data for hybrid creation
        final itemsData = _selectedItems.map((inventory) {
          return {
            'inventory': inventory,
            'quantity': _itemQuantities[inventory.id] ?? 1,
          };
        }).toList();

        // Creating new shipment with hybrid item tracking
        await widget.shipmentService.createShipmentWithItems(
          type: _selectedType,
          supplierId: _selectedSupplierId,
          customerId: _selectedCustomerId,
          selectedItems: itemsData,
          status: _selectedStatus,
          shipmentDate: _shipmentDate,
        );
      } else {
        // Updating existing shipment - this would need to be implemented
        // for multi-item support, but for now we'll show an error
        _showErrorSnackBar('Editing multi-item shipments is not yet supported');
        setState(() => _isLoading = false);
        return;
      }

      widget.onSave();
      if (mounted) {
        Navigator.pop(context);
        _showSuccessSnackBar(
          widget.shipment == null 
            ? '${_selectedType == 'outgoing' ? 'Outgoing' : 'Incoming'} shipment created successfully'
            : 'Shipment updated successfully'
        );
      }
    } catch (e) {
      if (mounted) {
        _showErrorSnackBar('Error: $e');
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showErrorSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Color(0xFFFFA726),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  void _showSuccessSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Color(0xFF4DB6AC),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Calculate responsive dimensions for content area positioning
        final availableWidth = constraints.maxWidth;
        final availableHeight = constraints.maxHeight;
        
        // Use most of the available space but ensure it's not too wide
        final dialogWidth = (availableWidth * 0.85).clamp(400.0, 600.0); // Use available space efficiently
        final dialogHeight = (availableHeight * 0.9).clamp(600.0, 750.0);
        
        return Dialog(
          child: Container(
            width: dialogWidth,
            height: dialogHeight,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: Colors.white,
            ),
            child: Column(
              children: [
                // Header with progress indicator
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(12),
                      topRight: Radius.circular(12),
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(Icons.close),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                          ),
                        ],
                      ),
                      // Progress indicator
                      _buildProgressIndicator(),
                    ],
                  ),
                ),
                
                // Page content with scroll protection
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _buildBasicInfoStep(),
                      _buildPartyStep(),
                      _buildInventoryStep(),
                      _buildDetailsStep(),
                      _buildReviewStep(),
                    ],
                  ),
                ),
                
                // Navigation buttons
                _buildNavigationButtons(),
              ],
            ),
          ),
        );
      },
    );
  }

  // Build wizard progress indicator with dots and stage labels
  Widget _buildProgressIndicator() {
    final steps = ShipmentWizardStep.values;
    final stepLabels = [
      'Basic Info',
      'Party',
      'Inventory', 
      'Details',
      'Review'
    ];
    
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Stack(
        children: [
          // Connecting lines behind the dots
          Positioned(
            top: 15, // Center vertically with the dots
            left: 52, // Start after first dot
            right: 52, // End before last dot
            child: Row(
              children: List.generate(steps.length - 1, (index) {
                final isCompleted = index < _currentStep.index;
                
                return Expanded(
                  child: Container(
                    height: 2,
                    decoration: BoxDecoration(
                      color: isCompleted
                          ? Theme.of(context).colorScheme.primary
                          : Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(1),
                    ),
                  ),
                );
              }),
            ),
          ),
          
          // Dots and labels in perfectly aligned columns
          Row(
            children: List.generate(steps.length, (stepIndex) {
              final isCompleted = stepIndex < _currentStep.index;
              final isCurrent = stepIndex == _currentStep.index;
              
              return Expanded(
                child: Column(
                  children: [
                    // Step dot
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isCompleted 
                            ? Theme.of(context).colorScheme.primary
                            : isCurrent 
                                ? Theme.of(context).colorScheme.primary
                                : Colors.grey.shade300,
                        border: Border.all(
                          color: isCompleted || isCurrent
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey.shade400,
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: isCompleted 
                            ? Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 18,
                              )
                            : Text(
                                '${stepIndex + 1}',
                                style: TextStyle(
                                  color: isCurrent 
                                      ? Colors.white 
                                      : Colors.grey.shade600,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 14,
                                ),
                              ),
                      ),
                    ),
                    
                    const SizedBox(height: 6),
                    
                    // Step label
                    Text(
                      stepLabels[stepIndex],
                      textAlign: TextAlign.center,
                      style: GoogleFonts.roboto(
                        fontSize: 10,
                        fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w400,
                        color: isCompleted || isCurrent
                            ? Theme.of(context).colorScheme.primary
                            : Colors.grey.shade600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // Navigation buttons
  Widget _buildNavigationButtons() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(12),
          bottomRight: Radius.circular(12),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (_currentStep != ShipmentWizardStep.basic)
            TextButton.icon(
              onPressed: _previousStep,
              icon: const Icon(Icons.arrow_back, size: 18),
              label: const Text('Back'),
              style: TextButton.styleFrom(
                minimumSize: const Size(80, 36),
              ),
            )
          else
            const SizedBox(width: 80),
          
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  minimumSize: const Size(70, 36),
                ),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 12),
              if (_currentStep != ShipmentWizardStep.review)
                ElevatedButton.icon(
                  onPressed: _canProceedFromCurrentStep() ? _nextStep : null,
                  icon: const Icon(Icons.arrow_forward, size: 18),
                  label: const Text('Next'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(90, 36),
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _save,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Icon(Icons.save, size: 18),
                  label: Text(
                    widget.shipment == null ? 'Create' : 'Update',
                    overflow: TextOverflow.ellipsis,
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(100, 36),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // Step 1: Basic Info
  Widget _buildBasicInfoStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Shipment Type',
            style: GoogleFonts.roboto(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Choose whether this is an incoming or outgoing shipment',
            style: GoogleFonts.roboto(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 24),
          
          LayoutBuilder(
            builder: (context, constraints) {
              // Use column layout for smaller screens
              if (constraints.maxWidth < 500) {
                return Column(
                  children: [
                    _buildTypeCard('incoming', 'Incoming', Icons.arrow_downward, 
                        'Receiving items from suppliers'),
                    const SizedBox(height: 16),
                    _buildTypeCard('outgoing', 'Outgoing', Icons.arrow_upward, 
                        'Sending items to customers'),
                  ],
                );
              }
              // Use row layout for larger screens
              return Row(
                children: [
                  Expanded(
                    child: _buildTypeCard('incoming', 'Incoming', Icons.arrow_downward, 
                        'Receiving items from suppliers'),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildTypeCard('outgoing', 'Outgoing', Icons.arrow_upward, 
                        'Sending items to customers'),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildTypeCard(String type, String title, IconData icon, String description) {
    final isSelected = _selectedType == type;
    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedType = type;
          // Clear party selections when type changes
          _selectedSupplierId = null;
          _selectedCustomerId = null;
        });
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          border: Border.all(
            color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
          color: isSelected ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1) : null,
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 32,
              color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey.shade600,
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: GoogleFonts.roboto(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: isSelected ? Theme.of(context).colorScheme.primary : null,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              textAlign: TextAlign.center,
              style: GoogleFonts.roboto(
                fontSize: 12,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Step 2: Party Selection
  Widget _buildPartyStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _selectedType == 'incoming' ? 'Select Supplier' : 'Select Customer',
            style: GoogleFonts.roboto(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _selectedType == 'incoming' 
                ? 'Choose the supplier for this incoming shipment'
                : 'Choose the customer for this outgoing shipment',
            style: GoogleFonts.roboto(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 20),
          
          if (_selectedType == 'incoming') 
            _buildSupplierSelection()
          else 
            _buildCustomerSelection(),
        ],
      ),
    );
  }

  Widget _buildSupplierSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Search field for suppliers
        TextField(
          controller: _supplierSearchController,
          decoration: InputDecoration(
            labelText: 'Search Suppliers',
            hintText: 'Search by name or contact info...',
            prefixIcon: const Icon(Icons.search),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
            ),
            suffixIcon: _supplierSearchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _supplierSearchController.clear();
                  },
                )
              : null,
          ),
        ),
        
        // Search results
        if (_showSupplierSearchResults) ...[
          const SizedBox(height: 8),
          Container(
            constraints: const BoxConstraints(maxHeight: 200),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
              color: Colors.white,
            ),
            child: ListView.builder(
              shrinkWrap: true,
              physics: const BouncingScrollPhysics(),
              itemCount: _filteredSuppliers.length,
              itemBuilder: (context, index) {
                final supplier = _filteredSuppliers[index];
                final isSelected = _selectedSupplierId == supplier.id;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  title: Text(
                    supplier.name,
                    style: GoogleFonts.roboto(
                      fontSize: 14,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                      color: isSelected ? Theme.of(context).colorScheme.primary : null,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: supplier.contactInfo != null 
                    ? Text(
                        supplier.contactInfo!,
                        style: GoogleFonts.roboto(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      )
                    : null,
                  trailing: isSelected 
                    ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
                    : null,
                  onTap: () {
                    setState(() {
                      _selectedSupplierId = supplier.id;
                      _supplierSearchController.clear();
                      _showSupplierSearchResults = false;
                    });
                  },
                );
              },
            ),
          ),
        ],
        
        const SizedBox(height: 16),
        
        // Add new supplier button
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _showCreateSupplierDialog,
            icon: const Icon(Icons.add),
            label: const Text('Add New Supplier'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
              side: BorderSide(color: Theme.of(context).colorScheme.primary),
              foregroundColor: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
        
        const SizedBox(height: 16),
        
        // Show selected supplier details (responsive layout)
        if (_selectedSupplierId != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Selected Supplier:',
                  style: GoogleFonts.roboto(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth > 300;
                    
                    return isWide
                      ? Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _getSupplierName(),
                                    style: GoogleFonts.roboto(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (_getSupplierContactInfo().isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      _getSupplierContactInfo(),
                                      style: GoogleFonts.roboto(
                                        fontSize: 14,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Icon(
                                    Icons.business,
                                    size: 32,
                                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.7),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _getSupplierName(),
                                    style: GoogleFonts.roboto(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.business,
                                  size: 24,
                                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.7),
                                ),
                              ],
                            ),
                            if (_getSupplierContactInfo().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                _getSupplierContactInfo(),
                                style: GoogleFonts.roboto(
                                  fontSize: 14,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ],
                        );
                  },
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCustomerSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Search field for customers
        TextField(
          controller: _customerSearchController,
          decoration: InputDecoration(
            labelText: 'Search Customers',
            hintText: 'Search by name or contact info...',
            prefixIcon: const Icon(Icons.search),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
            ),
            suffixIcon: _customerSearchController.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _customerSearchController.clear();
                  },
                )
              : null,
          ),
        ),
        
        // Search results
        if (_showCustomerSearchResults) ...[
          const SizedBox(height: 8),
          Container(
            constraints: const BoxConstraints(maxHeight: 200),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
              color: Colors.white,
            ),
            child: ListView.builder(
              shrinkWrap: true,
              physics: const BouncingScrollPhysics(),
              itemCount: _filteredCustomers.length,
              itemBuilder: (context, index) {
                final customer = _filteredCustomers[index];
                final isSelected = _selectedCustomerId == customer.id;
                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  title: Text(
                    customer.name,
                    style: GoogleFonts.roboto(
                      fontSize: 14,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                      color: isSelected ? Theme.of(context).colorScheme.primary : null,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: customer.contactInfo != null 
                    ? Text(
                        customer.contactInfo!,
                        style: GoogleFonts.roboto(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      )
                    : null,
                  trailing: isSelected 
                    ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
                    : null,
                  onTap: () {
                    setState(() {
                      _selectedCustomerId = customer.id;
                      _customerSearchController.clear();
                      _showCustomerSearchResults = false;
                    });
                  },
                );
              },
            ),
          ),
        ],
        
        const SizedBox(height: 16),
        
        // Add new customer button or form
        if (!_showNewCustomerForm) ...[
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _showNewCustomerForm = true;
                });
              },
              icon: const Icon(Icons.add),
              label: const Text('Add New Customer'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                side: BorderSide(color: Theme.of(context).colorScheme.primary),
                foregroundColor: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
        ] else ...[
          // New customer form
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.shade300),
              borderRadius: BorderRadius.circular(8),
              color: Colors.grey.shade50,
            ),
            child: Form(
              key: _newCustomerFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(Icons.person_add, 
                        color: Theme.of(context).colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        'Add New Customer',
                        style: GoogleFonts.roboto(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () {
                          setState(() {
                            _showNewCustomerForm = false;
                            _newCustomerNameController.clear();
                            _newCustomerContactController.clear();
                          });
                        },
                        icon: const Icon(Icons.close),
                        iconSize: 20,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  
                  // Customer name field
                  TextFormField(
                    controller: _newCustomerNameController,
                    decoration: const InputDecoration(
                      labelText: 'Customer Name *',
                      border: OutlineInputBorder(),
                      hintText: 'Enter customer name',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Customer name is required';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  
                  // Contact info field
                  TextFormField(
                    controller: _newCustomerContactController,
                    decoration: const InputDecoration(
                      labelText: 'Contact Info',
                      border: OutlineInputBorder(),
                      hintText: 'Email, phone, or address (optional)',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),
                  
                  // Action buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _showNewCustomerForm = false;
                            _newCustomerNameController.clear();
                            _newCustomerContactController.clear();
                          });
                        },
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: _isCreatingCustomer ? null : _createNewCustomer,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Theme.of(context).colorScheme.primary,
                          foregroundColor: Colors.white,
                        ),
                        child: _isCreatingCustomer 
                          ? const SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Create Customer'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
        
        const SizedBox(height: 16),
        
        // Show selected customer details (responsive layout)
        if (_selectedCustomerId != null) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Selected Customer:',
                  style: GoogleFonts.roboto(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth > 300;
                    
                    return isWide
                      ? Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _getCustomerName(),
                                    style: GoogleFonts.roboto(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (_getCustomerContactInfo().isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      _getCustomerContactInfo(),
                                      style: GoogleFonts.roboto(
                                        fontSize: 14,
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Icon(
                                    Icons.person,
                                    size: 32,
                                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.7),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Customer',
                                    style: GoogleFonts.roboto(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _getCustomerName(),
                                    style: GoogleFonts.roboto(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.person,
                                  size: 24,
                                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.7),
                                ),
                              ],
                            ),
                            if (_getCustomerContactInfo().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                _getCustomerContactInfo(),
                                style: GoogleFonts.roboto(
                                  fontSize: 14,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ],
                        );
                  },
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // Step 3: Inventory Selection  
  Widget _buildInventoryStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Select Inventory Items',
            style: GoogleFonts.roboto(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Add items to this shipment',
            style: GoogleFonts.roboto(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 20),
          
          // Selected Items List
          if (_selectedItems.isNotEmpty) ...[
            Text(
              'Selected Items (${_selectedItems.length})',
              style: GoogleFonts.roboto(
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _selectedItems.length,
                separatorBuilder: (context, index) => Divider(height: 1, color: Colors.grey.shade200),
                itemBuilder: (context, index) {
                  final item = _selectedItems[index];
                  final quantity = _itemQuantities[item.id] ?? 1;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    title: Text(
                      item.itemName,
                      style: GoogleFonts.roboto(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    subtitle: Text(
                      'Inventory #: ${item.inventoryNumber}',
                      style: GoogleFonts.roboto(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Quantity controls
                        IconButton(
                          onPressed: quantity > 1 ? () {
                            setState(() {
                              final newQuantity = quantity - 1;
                              _itemQuantities[item.id] = newQuantity < 1 ? 1 : newQuantity;
                            });
                          } : null,
                          icon: const Icon(Icons.remove_circle_outline),
                          iconSize: 20,
                          color: quantity > 1 ? const Color(0xFF4DB6AC) : Colors.grey.shade400,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 60,
                          child: TextFormField(
                            key: ValueKey('quantity_field_${item.id}_$quantity'),
                            initialValue: quantity.toString(),
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.roboto(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: InputDecoration(
                              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(4),
                                borderSide: BorderSide(color: Colors.grey.shade300),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(4),
                                borderSide: BorderSide(color: Colors.grey.shade300),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(4),
                                borderSide: const BorderSide(color: Color(0xFF4DB6AC)),
                              ),
                            ),
                            onChanged: (value) {
                              final newQuantity = int.tryParse(value);
                              if (newQuantity != null && newQuantity >= 0) {
                                setState(() {
                                  _itemQuantities[item.id] = newQuantity < 1 ? 1 : newQuantity;
                                });
                              }
                            },
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Required';
                              }
                              final quantity = int.tryParse(value);
                              if (quantity == null || quantity < 1) {
                                return 'Min 1';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: () {
                            setState(() {
                              _itemQuantities[item.id] = quantity + 1;
                            });
                          },
                          icon: const Icon(Icons.add_circle_outline),
                          iconSize: 20,
                          color: const Color(0xFF4DB6AC),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                        const SizedBox(width: 8),
                        // Remove item button
                        IconButton(
                          onPressed: () {
                            setState(() {
                              _selectedItems.removeAt(index);
                              _itemQuantities.remove(item.id);
                            });
                          },
                          icon: const Icon(Icons.delete_outline),
                          iconSize: 20,
                          color: const Color(0xFFFFA726),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 20),
          ],
          
          // Add Item Button or Search Field
          if (!_showItemSearch) ...[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _showItemSearch = true;
                    _inventorySearchController.clear();
                    _showInventorySearchResults = false;
                  });
                },
                icon: const Icon(Icons.add),
                label: const Text('Add Item'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ] else ...[
            // Search field for inventory items
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Search for an item to add',
                  style: GoogleFonts.roboto(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _inventorySearchController,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Search Inventory Items',
                    hintText: 'Search by name or inventory number...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: Theme.of(context).colorScheme.primary),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: Theme.of(context).colorScheme.primary, width: 2),
                    ),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_inventorySearchController.text.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _inventorySearchController.clear();
                              setState(() {
                                _showInventorySearchResults = false;
                              });
                            },
                          ),
                        IconButton(
                          icon: const Icon(Icons.cancel),
                          onPressed: () {
                            setState(() {
                              _showItemSearch = false;
                              _inventorySearchController.clear();
                              _showInventorySearchResults = false;
                            });
                          },
                          tooltip: 'Cancel',
                        ),
                      ],
                    ),
                  ),
                  onChanged: (value) {
                    _filterInventoryItems();
                  },
                ),
                
                // Search results
                if (_showInventorySearchResults && _filteredInventoryItems.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    constraints: const BoxConstraints(maxHeight: 250),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                      color: Colors.white,
                    ),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: _filteredInventoryItems.length,
                      itemBuilder: (context, index) {
                        final item = _filteredInventoryItems[index];
                        final isAlreadySelected = _selectedItems.any((selected) => selected.id == item.id);
                        return ListTile(
                          title: Text(
                            item.itemName,
                            style: GoogleFonts.roboto(
                              fontSize: 14,
                              fontWeight: FontWeight.normal,
                              color: isAlreadySelected ? Colors.grey.shade600 : null,
                            ),
                          ),
                          subtitle: Text(
                            'Inventory #: ${item.inventoryNumber}${isAlreadySelected ? ' (Already added)' : ''}',
                            style: GoogleFonts.roboto(
                              fontSize: 12,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          trailing: isAlreadySelected 
                            ? Icon(Icons.check, color: Colors.green.shade600)
                            : const Icon(Icons.add),
                          enabled: !isAlreadySelected,
                          onTap: isAlreadySelected ? null : () {
                            setState(() {
                              _selectedItems.add(item);
                              _itemQuantities[item.id] = 1; // Default quantity
                              _inventorySearchController.clear();
                              _showInventorySearchResults = false;
                              _showItemSearch = false; // Hide search after adding
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],
                
                if (_showInventorySearchResults && _filteredInventoryItems.isEmpty && _inventorySearchController.text.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                      color: Colors.grey.shade50,
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search_off, color: Colors.grey.shade600),
                        const SizedBox(width: 12),
                        Text(
                          'No items found matching "${_inventorySearchController.text}"',
                          style: GoogleFonts.roboto(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ],
          
          const SizedBox(height: 16),
          
          // Add New Item Button (only for incoming shipments)
          if (_selectedType == 'incoming' && !_showItemSearch) ...[
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _showCreateInventoryDialog,
                icon: const Icon(Icons.add),
                label: const Text('Create New Inventory Item'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                  side: BorderSide(color: Theme.of(context).colorScheme.primary),
                  foregroundColor: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // Step 4: Details
  Widget _buildDetailsStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Shipment Details',
              style: GoogleFonts.roboto(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Enter the quantity, status, and other details',
              style: GoogleFonts.roboto(
                fontSize: 14,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 24),
            
            // Status
            DropdownButtonFormField<String>(
              value: _selectedStatus,
              decoration: const InputDecoration(
                labelText: 'Status',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'pending', child: Text('Pending')),
                DropdownMenuItem(value: 'preparing', child: Text('Preparing')),
                DropdownMenuItem(value: 'in_transit', child: Text('In Transit')),
                DropdownMenuItem(value: 'arrived', child: Text('Arrived')),
                DropdownMenuItem(value: 'processing', child: Text('Processing')),
                DropdownMenuItem(value: 'delivered', child: Text('Delivered')),
                DropdownMenuItem(value: 'complete', child: Text('Complete')),
                DropdownMenuItem(value: 'cancelled', child: Text('Cancelled')),
              ],
              onChanged: (value) => setState(() => _selectedStatus = value!),
            ),
            const SizedBox(height: 16),

            // Date
            InkWell(
              onTap: () async {
                final date = await showDatePicker(
                  context: context,
                  initialDate: _shipmentDate,
                  firstDate: DateTime.now().subtract(const Duration(days: 365)),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (date != null) {
                  setState(() => _shipmentDate = date);
                }
              },
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade400),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today),
                    const SizedBox(width: 12),
                    Text(
                      'Shipment Date: ${_shipmentDate.day}/${_shipmentDate.month}/${_shipmentDate.year}',
                      style: const TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Step 5: Review
  Widget _buildReviewStep() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Review Shipment',
            style: GoogleFonts.roboto(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Please review all the details before creating the shipment',
            style: GoogleFonts.roboto(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 20),
          
          // Main review card
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Shipment header
                  Row(
                    children: [
                      Icon(
                        _selectedType == 'incoming' ? Icons.input : Icons.output,
                        color: const Color(0xFF4DB6AC),
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '${_selectedType == 'incoming' ? 'Incoming' : 'Outgoing'} Shipment',
                        style: GoogleFonts.roboto(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF4DB6AC),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  
                  // Shipment details
                  _buildDetailRow('Party', _getPartyName()),
                  _buildDetailRow('Status', _selectedStatus),
                  _buildDetailRow('Date', '${_shipmentDate.day}/${_shipmentDate.month}/${_shipmentDate.year}'),
                  _buildDetailRow('Total Items', '${_selectedItems.length}'),
                  _buildDetailRow('Total Quantity', '${_itemQuantities.values.fold<int>(0, (sum, quantity) => sum + quantity)}'),
                  
                  const SizedBox(height: 20),
                  const Divider(),
                  const SizedBox(height: 16),
                  
                  // Selected items section
                  Text(
                    'Selected Items',
                    style: GoogleFonts.roboto(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  
                  // Items list
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _selectedItems.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final item = _selectedItems[index];
                      final quantity = _itemQuantities[item.id] ?? 1;
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.inventory_2_outlined,
                              color: Colors.grey.shade600,
                              size: 20,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.itemName,
                                    style: GoogleFonts.roboto(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    'Inventory #: ${item.inventoryNumber}',
                                    style: GoogleFonts.roboto(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                  Text(
                                    'Tracking: ${item.trackingType}',
                                    style: GoogleFonts.roboto(
                                      fontSize: 12,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF4DB6AC),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                'Qty: $quantity',
                                style: GoogleFonts.roboto(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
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
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getPartyName() {
    if (_selectedType == 'incoming' && _selectedSupplierId != null) {
      try {
        final supplier = _allSuppliers.firstWhere((s) => s.id == _selectedSupplierId);
        return supplier.name;
      } catch (e) {
        return 'Unknown Supplier';
      }
    } else if (_selectedType == 'outgoing' && _selectedCustomerId != null) {
      try {
        final customer = _allCustomers.firstWhere((c) => c.id == _selectedCustomerId);
        return customer.name;
      } catch (e) {
        return 'Unknown Customer';
      }
    }
    return 'Not selected';
  }

  String _getSupplierName() {
    if (_selectedSupplierId != null) {
      try {
        final supplier = _allSuppliers.firstWhere((s) => s.id == _selectedSupplierId);
        return supplier.name;
      } catch (e) {
        return 'Unknown Supplier';
      }
    }
    return 'Not selected';
  }

  String _getSupplierContactInfo() {
    if (_selectedSupplierId != null) {
      try {
        final supplier = _allSuppliers.firstWhere((s) => s.id == _selectedSupplierId);
        return supplier.contactInfo ?? '';
      } catch (e) {
        return '';
      }
    }
    return '';
  }

  String _getCustomerName() {
    if (_selectedCustomerId != null) {
      try {
        final customer = _allCustomers.firstWhere((c) => c.id == _selectedCustomerId);
        return customer.name;
      } catch (e) {
        return 'Unknown Customer';
      }
    }
    return 'Not selected';
  }

  String _getCustomerContactInfo() {
    if (_selectedCustomerId != null) {
      try {
        final customer = _allCustomers.firstWhere((c) => c.id == _selectedCustomerId);
        return customer.contactInfo ?? '';
      } catch (e) {
        return '';
      }
    }
    return '';
  }

  // Future enhancement: Create new supplier dialog
  void _showCreateSupplierDialog() {
    if (!mounted) return;
    
    // Close the dialog and show message to user
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('To create a new supplier, please go to the Contacts page and click "Add Supplier"'),
        duration: Duration(seconds: 4),
        backgroundColor: Colors.orange,
      ),
    );
  }

  // Close the shipment wizard and navigate to the Inventory page
  void _showCreateInventoryDialog() {
    if (!mounted) return;

    Navigator.of(context).pop(); // Close the dialog
    
    // Switch to the inventory tab in the main app (index 2 = Stock Overview)
    try {
      final homeState = boltDesktopHomeKey.currentState as dynamic;
      if (homeState != null) {
        homeState.setSelectedIndex(2); // Switch to inventory page
        
        // Wait a brief moment for the page to load, then trigger the add item dialog
        Future.delayed(const Duration(milliseconds: 500), () {
          try {
            // Trigger the add item dialog through the main app
            homeState.showInventoryAddDialog();
          } catch (e) {
            debugPrint('Could not trigger add item dialog: $e');
          }
        });
      }
    } catch (e) {
      debugPrint('Could not switch to inventory tab: $e');
    }
  }

  // Create new customer
  Future<void> _createNewCustomer() async {
    if (!_newCustomerFormKey.currentState!.validate()) return;
    
    setState(() => _isCreatingCustomer = true);
    
    try {
      final customerService = CustomerService();
      final newCustomer = await customerService.createCustomer(
        _newCustomerNameController.text.trim(),
        _newCustomerContactController.text.trim().isEmpty 
          ? null 
          : _newCustomerContactController.text.trim(),
      );
      
      // Add to local list and select it
      setState(() {
        _allCustomers.add(newCustomer);
        _filteredCustomers.add(newCustomer); // Also add to filtered list
        _selectedCustomerId = newCustomer.id;
        _showNewCustomerForm = false;
        _newCustomerNameController.clear();
        _newCustomerContactController.clear();
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Customer "${newCustomer.name}" created successfully!'),
            backgroundColor: Color(0xFF4DB6AC),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create customer: $e'),
            backgroundColor: Color(0xFFFFA726),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCreatingCustomer = false);
      }
    }
  }

  // Locations and inventory service removed — user is navigated to main Inventory page

  // Create new inventory item
  // NOTE: This wizard used to open an inline inventory creation dialog. Per product
  // decision, creating an item from the shipment wizard should instead navigate
  // the user to the Stock Overview (Inventory) page. The navigation-only
  // _showCreateInventoryDialog above handles that behavior.
}