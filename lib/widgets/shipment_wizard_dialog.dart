import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/shipment.dart';
import '../models/inventory_item.dart';
import '../models/supplier.dart';
import '../models/customer.dart';
import '../services/shipment_service.dart';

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

  bool _canProceedFromCurrentStep() {
    switch (_currentStep) {
      case ShipmentWizardStep.basic:
        return _selectedType.isNotEmpty;
      case ShipmentWizardStep.party:
        return (_selectedType == 'incoming' && _selectedSupplierId != null) ||
               (_selectedType == 'outgoing' && _selectedCustomerId != null);
      case ShipmentWizardStep.inventory:
        return true; // Optional step
      case ShipmentWizardStep.details:
        return _quantityController.text.isNotEmpty && 
               int.tryParse(_quantityController.text) != null &&
               int.parse(_quantityController.text) > 0;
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

    final inventoryItem = _selectedInventoryItem!;
    setState(() {
      _hasStockValidation = true;
      if (quantity > inventoryItem.quantity) {
        _stockValidationMessage = 'Insufficient stock (${inventoryItem.quantity} available)';
      } else if (quantity == inventoryItem.quantity) {
        _stockValidationMessage = 'Warning: This will use all available stock';
      } else {
        _stockValidationMessage = 'Stock available (${inventoryItem.quantity - quantity} remaining)';
      }
    });
  }

  void _onInventoryChanged(String? itemId) {
    setState(() {
      _selectedInventoryId = itemId;
      if (itemId != null) {
        try {
          _selectedInventoryItem = _allInventoryItems.firstWhere(
            (item) => item.id == itemId,
          );
        } catch (e) {
          _selectedInventoryItem = null;
        }
      } else {
        _selectedInventoryItem = null;
      }
      _validateStock();
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      if (widget.shipment == null) {
        await widget.shipmentService.createShipment(
          inventoryId: _selectedInventoryId,
          supplierId: _selectedSupplierId,
          customerId: _selectedCustomerId,
          quantity: int.parse(_quantityController.text),
          type: _selectedType,
          status: _selectedStatus,
          shipmentDate: _shipmentDate,
        );
      } else {
        await widget.shipmentService.updateShipment(
          id: widget.shipment!.id,
          inventoryId: _selectedInventoryId,
          supplierId: _selectedSupplierId,
          customerId: _selectedCustomerId,
          quantity: int.parse(_quantityController.text),
          type: _selectedType,
          status: _selectedStatus,
          shipmentDate: _shipmentDate,
        );
      }

      widget.onSave();
      if (mounted) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: Container(
        width: 600,
        height: 700,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: Colors.white,
        ),
        child: Column(
          children: [
            // Header with progress indicator
            Container(
              padding: const EdgeInsets.all(24),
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
                    children: [
                      Icon(
                        Icons.local_shipping,
                        color: Theme.of(context).colorScheme.primary,
                        size: 24,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        widget.shipment == null ? 'Create New Shipment' : 'Edit Shipment',
                        style: GoogleFonts.roboto(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Progress indicator
                  _buildProgressIndicator(),
                ],
              ),
            ),
            
            // Page content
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
  }

  // Build wizard progress indicator
  Widget _buildProgressIndicator() {
    final steps = ShipmentWizardStep.values;
    return Row(
      children: List.generate(steps.length, (index) {
        final isCompleted = index < _currentStep.index;
        final isCurrent = index == _currentStep.index;
        return Expanded(
          child: Row(
            children: [
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: isCompleted || isCurrent
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              if (index < steps.length - 1) const SizedBox(width: 8),
            ],
          ),
        );
      }),
    );
  }

  // Navigation buttons
  Widget _buildNavigationButtons() {
    return Container(
      padding: const EdgeInsets.all(24),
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
              icon: const Icon(Icons.arrow_back),
              label: const Text('Back'),
            )
          else
            const SizedBox.shrink(),
          
          Row(
            children: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              const SizedBox(width: 12),
              if (_currentStep != ShipmentWizardStep.review)
                ElevatedButton.icon(
                  onPressed: _canProceedFromCurrentStep() ? _nextStep : null,
                  icon: const Icon(Icons.arrow_forward),
                  label: const Text('Next'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                  ),
                )
              else
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _save,
                  icon: _isLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : const Icon(Icons.save),
                  label: Text(widget.shipment == null ? 'Create Shipment' : 'Update Shipment'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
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
    return Padding(
      padding: const EdgeInsets.all(24),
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
          
          Row(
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
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
          const SizedBox(height: 24),
          
          Expanded(
            child: Column(
              children: [
                if (_selectedType == 'incoming') 
                  ..._buildSupplierSelection()
                else 
                  ..._buildCustomerSelection(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildSupplierSelection() {
    return [
      ..._allSuppliers.map((supplier) => _buildPartyTile(
        supplier.name,
        supplier.contactInfo ?? 'No contact info',
        _selectedSupplierId == supplier.id,
        () => setState(() => _selectedSupplierId = supplier.id),
      )),
      const SizedBox(height: 16),
      _buildAddNewPartyTile('Add New Supplier', () {
        _showCreateSupplierDialog();
      }),
    ];
  }

  List<Widget> _buildCustomerSelection() {
    return [
      ..._allCustomers.map((customer) => _buildPartyTile(
        customer.name,
        customer.contactInfo ?? 'No contact info',
        _selectedCustomerId == customer.id,
        () => setState(() => _selectedCustomerId = customer.id),
      )),
      const SizedBox(height: 16),
      _buildAddNewPartyTile('Add New Customer', () {
        _showCreateCustomerDialog();
      }),
    ];
  }

  Widget _buildPartyTile(String name, String subtitle, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(
            color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(8),
          color: isSelected ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1) : null,
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey.shade400,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: GoogleFonts.roboto(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: isSelected ? Theme.of(context).colorScheme.primary : null,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.roboto(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddNewPartyTile(String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade300, style: BorderStyle.solid),
          borderRadius: BorderRadius.circular(8),
          color: Colors.grey.shade50,
        ),
        child: Row(
          children: [
            Icon(Icons.add, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 12),
            Text(
              label,
              style: GoogleFonts.roboto(
                fontSize: 16,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Step 3: Inventory Selection  
  Widget _buildInventoryStep() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
            'Choose an inventory item for this shipment (optional)',
            style: GoogleFonts.roboto(
              fontSize: 14,
              color: Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 24),
          
          // No specific item option
          _buildInventoryTile(
            'No specific item',
            'General shipment without specific inventory tracking',
            null,
            _selectedInventoryId == null,
            () => setState(() {
              _selectedInventoryId = null;
              _selectedInventoryItem = null;
              _stockValidationMessage = null;
            }),
          ),
          
          const SizedBox(height: 16),
          
          // Inventory items
          Expanded(
            child: ListView(
              children: [
                ..._allInventoryItems.map((item) => _buildInventoryTile(
                  '${item.itemName} (${item.inventoryNumber})',
                  'Stock: ${item.quantity} units',
                  item.quantity,
                  _selectedInventoryId == item.id,
                  () => _onInventoryChanged(item.id),
                )),
                const SizedBox(height: 16),
                _buildAddNewPartyTile('Add New Inventory Item', () {
                  _showCreateInventoryDialog();
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInventoryTile(String name, String subtitle, int? stock, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(
            color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(8),
          color: isSelected ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1) : null,
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
              color: isSelected ? Theme.of(context).colorScheme.primary : Colors.grey.shade400,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: GoogleFonts.roboto(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      color: isSelected ? Theme.of(context).colorScheme.primary : null,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.roboto(
                      fontSize: 14,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            if (stock != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: stock > 0 ? Colors.blue.shade50 : Colors.red.shade50,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  stock.toString(),
                  style: GoogleFonts.roboto(
                    fontSize: 12,
                    color: stock > 0 ? Colors.blue.shade700 : Colors.red.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // Step 4: Details
  Widget _buildDetailsStep() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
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
                DropdownMenuItem(value: 'in_transit', child: Text('In Transit')),
                DropdownMenuItem(value: 'delivered', child: Text('Delivered')),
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
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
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
          const SizedBox(height: 24),
          
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  _buildReviewItem('Type', _selectedType == 'incoming' ? 'Incoming' : 'Outgoing'),
                  _buildReviewItem('Party', _getPartyName()),
                  _buildReviewItem('Inventory Item', _getInventoryName()),
                  _buildReviewItem('Quantity', _quantityController.text),
                  _buildReviewItem('Status', _selectedStatus),
                  _buildReviewItem('Date', '${_shipmentDate.day}/${_shipmentDate.month}/${_shipmentDate.year}'),
                ],
              ),
            ),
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

  String _getInventoryName() {
    if (_selectedInventoryId != null) {
      try {
        final item = _allInventoryItems.firstWhere((i) => i.id == _selectedInventoryId);
        return '${item.itemName} (${item.inventoryNumber})';
      } catch (e) {
        return 'Unknown Item';
      }
    }
    return 'No specific item';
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

  // Future enhancement: Create new customer dialog
  void _showCreateCustomerDialog() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('New customer creation feature coming in next update!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  // Future enhancement: Create new inventory item dialog
  void _showCreateInventoryDialog() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('New inventory item creation feature coming in next update!'),
        duration: Duration(seconds: 2),
      ),
    );
  }
}