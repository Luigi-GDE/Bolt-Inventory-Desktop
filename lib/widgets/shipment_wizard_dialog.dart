import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/shipment.dart';
import '../models/inventory_item.dart';
import '../models/supplier.dart';
import '../models/customer.dart';
import '../services/shipment_service.dart';
import '../services/customer_service.dart';
import '../services/inventory_service.dart';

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
  String? _selectedInventoryId;
  String? _selectedSupplierId;
  String? _selectedCustomerId;
  String _selectedType = 'incoming';
  String _selectedStatus = 'pending';
  DateTime _shipmentDate = DateTime.now();
  bool _isLoading = false;
  
  // New customer form state
  bool _showNewCustomerForm = false;
  final TextEditingController _newCustomerNameController = TextEditingController();
  final TextEditingController _newCustomerContactController = TextEditingController();
  final GlobalKey<FormState> _newCustomerFormKey = GlobalKey<FormState>();
  bool _isCreatingCustomer = false;
  
  // New inventory item form state
  bool _showNewInventoryForm = false;
  final TextEditingController _newItemNameController = TextEditingController();
  final TextEditingController _newInventoryNumberController = TextEditingController();
  final TextEditingController _newQuantityController = TextEditingController();
  final TextEditingController _newLowStockController = TextEditingController();
  final GlobalKey<FormState> _newInventoryFormKey = GlobalKey<FormState>();
  bool _isCreatingInventory = false;
  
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
  
  // Dynamic lists (for newly created items)
  List<InventoryItem> _allInventoryItems = [];
  List<Supplier> _allSuppliers = [];
  List<Customer> _allCustomers = [];
  
  // Validation state
  bool _hasStockValidation = false;
  String? _stockValidationMessage;
  InventoryItem? _selectedInventoryItem;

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
    
    if (widget.shipment != null) {
      final shipment = widget.shipment!;
      _selectedInventoryId = shipment.inventoryId;
      _selectedSupplierId = shipment.supplierId;
      _selectedCustomerId = shipment.customerId;
      _selectedType = shipment.type;
      _selectedStatus = shipment.status;
      _shipmentDate = shipment.shipmentDate;
      _quantityController.text = shipment.quantity.toString();
      
      // Set selected inventory item
      if (_selectedInventoryId != null && _allInventoryItems.isNotEmpty) {
        try {
          _selectedInventoryItem = _allInventoryItems.firstWhere(
            (item) => item.id == _selectedInventoryId,
          );
        } catch (e) {
          // Item not found, reset selection
          _selectedInventoryId = null;
        }
      }
    }
    
    // Add listener to quantity controller for real-time validation
    _quantityController.addListener(_validateStock);
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _pageController.dispose();
    _newCustomerNameController.dispose();
    _newCustomerContactController.dispose();
    _newItemNameController.dispose();
    _newInventoryNumberController.dispose();
    _newQuantityController.dispose();
    _newLowStockController.dispose();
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
        return _selectedInventoryId != null && _selectedInventoryId!.isNotEmpty;
      case ShipmentWizardStep.details:
        final quantityText = _quantityController.text;
        if (quantityText.isEmpty) return false;
        
        final quantity = int.tryParse(quantityText);
        if (quantity == null || quantity <= 0) return false;
        
        // For outgoing shipments, check stock availability
        if (_selectedType == 'outgoing' && _selectedInventoryItem != null) {
          return quantity <= _selectedInventoryItem!.quantity;
        }
        
        return true;
      case ShipmentWizardStep.review:
        return true;
    }
  }

  void _validateStock() {
    if (_selectedInventoryItem == null || _selectedType != 'outgoing') {
      setState(() {
        _hasStockValidation = false;
        _stockValidationMessage = null;
      });
      return;
    }

    final quantity = int.tryParse(_quantityController.text);
    if (quantity == null) return;

    setState(() {
      _hasStockValidation = true;
      if (quantity > _selectedInventoryItem!.quantity) {
        _stockValidationMessage = 'Insufficient stock (${_selectedInventoryItem!.quantity} available)';
      } else if (quantity == _selectedInventoryItem!.quantity) {
        _stockValidationMessage = 'Warning: This will use all available stock';
      } else {
        _stockValidationMessage = 'Stock available (${_selectedInventoryItem!.quantity - quantity} remaining)';
      }
    });
  }

  void _onInventoryChanged(String? itemId) {
    setState(() {
      _selectedInventoryId = itemId;
      if (itemId != null) {
        _selectedInventoryItem = _allInventoryItems.firstWhere(
          (item) => item.id == itemId,
        );
      } else {
        _selectedInventoryItem = null;
      }
      _validateStock();
    });
  }

  Future<void> _save() async {
    // Validate that we have all required data
    if (_selectedInventoryId == null) {
      _showErrorSnackBar('Please select an inventory item');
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

    final quantity = int.tryParse(_quantityController.text);
    if (quantity == null || quantity <= 0) {
      _showErrorSnackBar('Please enter a valid quantity');
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (widget.shipment == null) {
        // Creating new shipment
        if (_selectedType == 'outgoing') {
          await widget.shipmentService.createOutgoingShipment(
            inventoryId: _selectedInventoryId!,
            customerId: _selectedCustomerId!,
            quantity: quantity,
            status: _selectedStatus,
            shipmentDate: _shipmentDate,
          );
        } else {
          await widget.shipmentService.createIncomingShipment(
            inventoryId: _selectedInventoryId!,
            supplierId: _selectedSupplierId!,
            quantity: quantity,
            status: _selectedStatus,
            shipmentDate: _shipmentDate,
          );
        }
      } else {
        // Updating existing shipment - use the original generic method
        await widget.shipmentService.updateShipment(
          id: widget.shipment!.id,
          inventoryId: _selectedInventoryId,
          supplierId: _selectedSupplierId,
          customerId: _selectedCustomerId,
          quantity: quantity,
          type: _selectedType,
          status: _selectedStatus,
          shipmentDate: _shipmentDate,
        );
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
          backgroundColor: Colors.red,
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
          backgroundColor: Colors.green,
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
                                  const SizedBox(height: 4),
                                  Text(
                                    'Supplier',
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
            'Select Inventory Item',
            style: GoogleFonts.roboto(
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Choose an inventory item for this shipment',
            style: GoogleFonts.roboto(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 20),
          
          // Search field for inventory items
          TextField(
            controller: _inventorySearchController,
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
              suffixIcon: _inventorySearchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _inventorySearchController.clear();
                    },
                  )
                : null,
            ),
          ),
          
          // Search results
          if (_showInventorySearchResults) ...[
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
                itemCount: _filteredInventoryItems.length,
                itemBuilder: (context, index) {
                  final item = _filteredInventoryItems[index];
                  final isSelected = _selectedInventoryId == item.id;
                  return ListTile(
                    title: Text(
                      item.itemName,
                      style: GoogleFonts.roboto(
                        fontSize: 14,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                        color: isSelected ? Theme.of(context).colorScheme.primary : null,
                      ),
                    ),
                    subtitle: Text(
                      'Inventory #: ${item.inventoryNumber}',
                      style: GoogleFonts.roboto(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    trailing: isSelected 
                      ? Icon(Icons.check, color: Theme.of(context).colorScheme.primary)
                      : null,
                    onTap: () {
                      _onInventoryChanged(item.id);
                      setState(() {
                        _inventorySearchController.clear();
                        _showInventorySearchResults = false;
                      });
                    },
                  );
                },
              ),
            ),
          ],
          
          const SizedBox(height: 16),
          
          // Add New Item Button or Form (only for incoming shipments)
          if (_selectedType == 'incoming') ...[
            if (!_showNewInventoryForm) ...[
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    setState(() {
                      _showNewInventoryForm = true;
                    });
                  },
                  icon: const Icon(Icons.add),
                  label: const Text('Add New Inventory Item'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    side: BorderSide(color: Theme.of(context).colorScheme.primary),
                    foregroundColor: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
            ] else ...[
            // New inventory item form
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(8),
                color: Colors.grey.shade50,
              ),
              child: Form(
                key: _newInventoryFormKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.inventory_2, 
                          color: Theme.of(context).colorScheme.primary),
                        const SizedBox(width: 8),
                        Text(
                          'Add New Inventory Item',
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
                              _showNewInventoryForm = false;
                              _newItemNameController.clear();
                              _newInventoryNumberController.clear();
                              _newQuantityController.clear();
                              _newLowStockController.clear();
                            });
                          },
                          icon: const Icon(Icons.close),
                          iconSize: 20,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    
                    // Item name field
                    TextFormField(
                      controller: _newItemNameController,
                      decoration: const InputDecoration(
                        labelText: 'Item Name *',
                        border: OutlineInputBorder(),
                        hintText: 'Enter item name',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Item name is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    
                    // Row for inventory number and quantity
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _newInventoryNumberController,
                            decoration: const InputDecoration(
                              labelText: 'Inventory Number *',
                              border: OutlineInputBorder(),
                              hintText: 'e.g., INV001',
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Inventory number is required';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextFormField(
                            controller: _newQuantityController,
                            decoration: const InputDecoration(
                              labelText: 'Initial Quantity *',
                              border: OutlineInputBorder(),
                              hintText: '0',
                            ),
                            keyboardType: TextInputType.number,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Quantity is required';
                              }
                              if (int.tryParse(value) == null || int.parse(value) < 0) {
                                return 'Enter a valid quantity';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    
                    // Low stock threshold
                    TextFormField(
                      controller: _newLowStockController,
                      decoration: const InputDecoration(
                        labelText: 'Low Stock Threshold *',
                        border: OutlineInputBorder(),
                        hintText: 'Alert when stock is below this number',
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Low stock threshold is required';
                        }
                        if (int.tryParse(value) == null || int.parse(value) < 0) {
                          return 'Enter a valid threshold';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    
                    // Action buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _showNewInventoryForm = false;
                              _newItemNameController.clear();
                              _newInventoryNumberController.clear();
                              _newQuantityController.clear();
                              _newLowStockController.clear();
                            });
                          },
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: _isCreatingInventory ? null : _createNewInventoryItem,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Theme.of(context).colorScheme.primary,
                            foregroundColor: Colors.white,
                          ),
                          child: _isCreatingInventory 
                            ? const SizedBox(
                                height: 16,
                                width: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Create Item'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            ],
          ],
          
          const SizedBox(height: 16),
          
          // Show selected item details (wider)
          if (_selectedInventoryItem != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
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
                    'Selected Item:',
                    style: GoogleFonts.roboto(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedInventoryItem!.itemName,
                              style: GoogleFonts.roboto(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Inventory #: ${_selectedInventoryItem!.inventoryNumber}',
                              style: GoogleFonts.roboto(
                                fontSize: 14,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Current Stock',
                              style: GoogleFonts.roboto(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            Text(
                              '${_selectedInventoryItem!.quantity} units',
                              style: GoogleFonts.roboto(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: _selectedInventoryItem!.quantity > _selectedInventoryItem!.lowStockThreshold
                                    ? Colors.green.shade700
                                    : Colors.orange.shade700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          
          // Stock validation message
          if (_stockValidationMessage != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning, color: Colors.orange.shade700, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _stockValidationMessage!,
                      style: GoogleFonts.roboto(
                        fontSize: 14,
                        color: Colors.orange.shade700,
                      ),
                    ),
                  ),
                ],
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
            
            // Quantity
            TextFormField(
              controller: _quantityController,
              decoration: InputDecoration(
                labelText: 'Quantity *',
                border: const OutlineInputBorder(),
                suffixIcon: _hasStockValidation && _selectedInventoryItem != null 
                    ? Icon(
                        _stockValidationMessage?.startsWith('Insufficient') == true 
                            ? Icons.error 
                            : (_stockValidationMessage?.startsWith('Warning') == true 
                                ? Icons.warning 
                                : Icons.check_circle),
                        color: _stockValidationMessage?.startsWith('Insufficient') == true 
                            ? Colors.red 
                            : (_stockValidationMessage?.startsWith('Warning') == true 
                                ? Colors.orange 
                                : Colors.green),
                        size: 20,
                      )
                    : null,
              ),
              keyboardType: TextInputType.number,
              onChanged: (value) {
                if (_selectedInventoryItem != null && _selectedType == 'outgoing') {
                  _validateStock();
                }
              },
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Quantity is required';
                }
                final quantity = int.tryParse(value);
                if (quantity == null || quantity <= 0) {
                  return 'Please enter a valid quantity';
                }
                return null;
              },
            ),
            
            // Stock validation message
            if (_stockValidationMessage != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: _stockValidationMessage!.startsWith('Insufficient') 
                      ? Colors.red.shade50 
                      : (_stockValidationMessage!.startsWith('Warning') 
                          ? Colors.orange.shade50 
                          : Colors.green.shade50),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: _stockValidationMessage!.startsWith('Insufficient') 
                        ? Colors.red.shade200 
                        : (_stockValidationMessage!.startsWith('Warning') 
                            ? Colors.orange.shade200 
                            : Colors.green.shade200),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _stockValidationMessage!.startsWith('Insufficient') 
                          ? Icons.error 
                          : (_stockValidationMessage!.startsWith('Warning') 
                              ? Icons.warning 
                              : Icons.info),
                      size: 16,
                      color: _stockValidationMessage!.startsWith('Insufficient') 
                          ? Colors.red.shade600 
                          : (_stockValidationMessage!.startsWith('Warning') 
                              ? Colors.orange.shade600 
                              : Colors.green.shade600),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _stockValidationMessage!,
                        style: GoogleFonts.roboto(
                          fontSize: 12,
                          color: _stockValidationMessage!.startsWith('Insufficient') 
                              ? Colors.red.shade700 
                              : (_stockValidationMessage!.startsWith('Warning') 
                                  ? Colors.orange.shade700 
                                  : Colors.green.shade700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            
            const SizedBox(height: 16),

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
          
          Column(
            children: [
              _buildReviewItem('Type', _selectedType == 'incoming' ? 'Incoming' : 'Outgoing'),
              _buildReviewItem('Party', _getPartyName()),
              _buildReviewItem('Inventory Item', _getInventoryName()),
              _buildReviewItem('Quantity', _quantityController.text),
              _buildReviewItem('Status', _selectedStatus),
              _buildReviewItem('Date', '${_shipmentDate.day}/${_shipmentDate.month}/${_shipmentDate.year}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReviewItem(String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 300;
          
          return isWide
            ? Row(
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
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: GoogleFonts.roboto(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    value,
                    style: GoogleFonts.roboto(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              );
        },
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

  String _getInventoryName() {
    if (_selectedInventoryId != null) {
      try {
        final item = _allInventoryItems.firstWhere((i) => i.id == _selectedInventoryId);
        return item.itemName;
      } catch (e) {
        return 'Item not found';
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
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('New supplier creation feature coming in next update!'),
        duration: Duration(seconds: 2),
      ),
    );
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
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create customer: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCreatingCustomer = false);
      }
    }
  }

  // Create new inventory item
  Future<void> _createNewInventoryItem() async {
    if (!_newInventoryFormKey.currentState!.validate()) return;
    
    setState(() => _isCreatingInventory = true);
    
    try {
      final inventoryService = InventoryService();
      final newItem = await inventoryService.createInventoryItem(
        itemName: _newItemNameController.text.trim(),
        inventoryNumber: _newInventoryNumberController.text.trim(),
        quantity: int.parse(_newQuantityController.text.trim()),
        lowStockThreshold: int.parse(_newLowStockController.text.trim()),
      );
      
      // Add to local list and select it
      setState(() {
        _allInventoryItems.add(newItem);
        _filteredInventoryItems.add(newItem); // Also add to filtered list
        _selectedInventoryId = newItem.id;
        _selectedInventoryItem = newItem;
        _showNewInventoryForm = false;
        _newItemNameController.clear();
        _newInventoryNumberController.clear();
        _newQuantityController.clear();
        _newLowStockController.clear();
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Item "${newItem.itemName}" created successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create inventory item: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isCreatingInventory = false);
      }
    }
  }
}