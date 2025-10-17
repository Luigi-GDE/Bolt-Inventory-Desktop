import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/inventory_item.dart';

import '../models/location.dart';
import '../services/inventory_service.dart';
import '../services/inventory_item_detail_service.dart';

enum InventoryWizardStep {
  trackingType, // Select tracking method first
  basic,        // Item name, inventory number
  details,      // Quantity, low stock threshold
  location,     // Location selection (with option to create new)
  review        // Final review
}

class InventoryWizardDialog extends StatefulWidget {
  final InventoryItem? item;
  final List<Location> locations;
  final InventoryService inventoryService;
  final VoidCallback onSave;

  const InventoryWizardDialog({
    super.key,
    this.item,
    required this.locations,
    required this.inventoryService,
    required this.onSave,
  });

  @override
  State<InventoryWizardDialog> createState() => _InventoryWizardDialogState();
}

class _InventoryWizardDialogState extends State<InventoryWizardDialog> {
  final _formKey = GlobalKey<FormState>();
  
  // Wizard navigation
  InventoryWizardStep _currentStep = InventoryWizardStep.trackingType;
  final PageController _pageController = PageController();
  
  // Form controllers
  final TextEditingController _itemNameController = TextEditingController();
  final TextEditingController _inventoryNumberController = TextEditingController();
  final TextEditingController _quantityController = TextEditingController(text: '0');
  final TextEditingController _lowStockController = TextEditingController(text: '5');
  final TextEditingController _serialPrefixController = TextEditingController();
  
  // Form data

  String? _selectedLocationId;
  String _trackingType = 'location';
  bool _isLoading = false;
  bool _noLocationSelected = false;
  
  // Services
  final _itemDetailService = InventoryItemDetailService();
  
  // Dynamic lists (for newly created items)

  List<Location> _allLocations = [];

  @override
  void initState() {
    super.initState();
    
    // Initialize dynamic lists with existing data

    _allLocations = List.from(widget.locations);
    
    // Pre-populate if editing
    if (widget.item != null) {
      final item = widget.item!;
      _itemNameController.text = item.itemName;
      _inventoryNumberController.text = item.inventoryNumber;
      _quantityController.text = item.quantity.toString();
      _lowStockController.text = item.lowStockThreshold.toString();

      _selectedLocationId = item.locationId;
      _trackingType = item.trackingType;
      
      // If editing, skip tracking type selection and start from basic step
      _currentStep = InventoryWizardStep.basic;
      
      // Navigate to the basic step after the widget is built
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _pageController.animateToPage(
          1, // Basic step (index 1, tracking type is index 0)
          duration: const Duration(milliseconds: 1),
          curve: Curves.linear,
        );
      });
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _itemNameController.dispose();
    _inventoryNumberController.dispose();
    _quantityController.dispose();
    _lowStockController.dispose();
    _serialPrefixController.dispose();
    super.dispose();
  }

  void _nextStep() {
    if (_currentStep.index < InventoryWizardStep.values.length - 1) {
      setState(() {
        _currentStep = InventoryWizardStep.values[_currentStep.index + 1];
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
        _currentStep = InventoryWizardStep.values[_currentStep.index - 1];
      });
      _pageController.previousPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  bool _canGoNext() {
    switch (_currentStep) {
      case InventoryWizardStep.trackingType:
        return true;
      case InventoryWizardStep.basic:
        return _itemNameController.text.isNotEmpty && 
               _inventoryNumberController.text.isNotEmpty;
      case InventoryWizardStep.details:
        return _quantityController.text.isNotEmpty && 
               _lowStockController.text.isNotEmpty &&
               int.tryParse(_quantityController.text) != null &&
               int.tryParse(_lowStockController.text) != null;
      case InventoryWizardStep.location:
        return _selectedLocationId != null || _noLocationSelected;
      case InventoryWizardStep.review:
        return true;
    }
  }

  String _getStepTitle(InventoryWizardStep step) {
    switch (step) {
      case InventoryWizardStep.trackingType:
        return 'Tracking Method';
      case InventoryWizardStep.basic:
        return 'Basic Information';
      case InventoryWizardStep.details:
        return 'Item Details';
      case InventoryWizardStep.location:
        return 'Location';
      case InventoryWizardStep.review:
        return 'Review';
    }
  }

  Future<void> _saveInventoryItem() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      
      try {
        if (widget.item == null) {
          // Create new item
          final createdItem = await widget.inventoryService.createInventoryItem(
            itemName: _itemNameController.text.trim(),
            inventoryNumber: _inventoryNumberController.text.trim(),
            quantity: _trackingType == 'per_item' ? 0 : int.parse(_quantityController.text), // Individual items start with 0 quantity
            lowStockThreshold: int.parse(_lowStockController.text),
            locationId: _selectedLocationId,
            trackingType: _trackingType,
          );
          
          // For individual items, create the individual item records with QR codes
          if (_trackingType == 'per_item') {
            final quantity = int.parse(_quantityController.text);
            final serialPrefix = _serialPrefixController.text.trim().isEmpty 
                ? null 
                : _serialPrefixController.text.trim().toUpperCase();
            
            // Create individual items with QR codes and serial numbers
            await _itemDetailService.bulkCreateItems(
              inventoryId: createdItem.id,
              quantity: quantity,
              serialNumberPrefix: serialPrefix,
              generateQrCodes: true,
            );
            
            // Update the inventory quantity to match the number of individual items created
            await widget.inventoryService.updateInventoryQuantity(createdItem.id, quantity);
          }
        } else {
          // Update existing item
          await widget.inventoryService.updateInventoryItem(
            id: widget.item!.id,
            itemName: _itemNameController.text.trim(),
            inventoryNumber: _inventoryNumberController.text.trim(),
            quantity: int.parse(_quantityController.text),
            lowStockThreshold: int.parse(_lowStockController.text),
            locationId: _selectedLocationId,
          );
        }
        
        widget.onSave();
        if (mounted) Navigator.of(context).pop();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')),
          );
        }
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 600;
    final isMediumScreen = screenSize.width < 900;
    
    // Calculate responsive dimensions
    final dialogWidth = isSmallScreen 
        ? screenSize.width * 0.95
        : isMediumScreen 
            ? screenSize.width * 0.85 
            : 800.0;
    
    final dialogHeight = isSmallScreen 
        ? screenSize.height * 0.95
        : isMediumScreen 
            ? screenSize.height * 0.9 
            : 700.0;
    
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
            // Header
            Container(
              padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(12),
                  topRight: Radius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.inventory_2,
                    size: isSmallScreen ? 24 : 32,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  SizedBox(width: isSmallScreen ? 12 : 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.item == null ? 'Add New Inventory Item' : 'Edit Inventory Item',
                          style: GoogleFonts.roboto(
                            fontSize: isSmallScreen ? 18 : 24,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _getStepTitle(_currentStep),
                          style: GoogleFonts.roboto(
                            fontSize: isSmallScreen ? 12 : 14,
                            color: Colors.grey.shade600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                    iconSize: isSmallScreen ? 20 : 24,
                    color: Colors.grey.shade600,
                  ),
                ],
              ),
            ),
            
            // Progress indicator
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: isSmallScreen ? 16 : 24, 
                vertical: isSmallScreen ? 12 : 16
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: InventoryWizardStep.values.map((step) {
                    final isActive = step.index <= _currentStep.index;
                    final isCurrent = step == _currentStep;
                    final stepSize = isSmallScreen ? 24.0 : 32.0;
                    
                    return Row(
                      children: [
                        Container(
                          width: stepSize,
                          height: stepSize,
                          decoration: BoxDecoration(
                            color: isActive 
                                ? Theme.of(context).colorScheme.primary 
                                : Colors.grey.shade300,
                            shape: BoxShape.circle,
                            border: isCurrent 
                                ? Border.all(color: Theme.of(context).colorScheme.primary, width: 2)
                                : null,
                          ),
                          child: Center(
                            child: isActive
                                ? Icon(Icons.check, color: Colors.white, size: isSmallScreen ? 14 : 18)
                                : Text(
                                    '${step.index + 1}',
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontWeight: FontWeight.bold,
                                      fontSize: isSmallScreen ? 10 : 12,
                                    ),
                                  ),
                          ),
                        ),
                        if (step.index < InventoryWizardStep.values.length - 1)
                          Container(
                            width: isSmallScreen ? 30 : 50,
                            height: 2,
                            margin: EdgeInsets.symmetric(horizontal: isSmallScreen ? 4 : 8),
                            color: step.index < _currentStep.index 
                                ? Theme.of(context).colorScheme.primary 
                                : Colors.grey.shade300,
                          ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
            
            // Content
            Expanded(
              child: Form(
                key: _formKey,
                child: PageView(
                  controller: _pageController,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _buildTrackingTypeStep(),
                    _buildBasicStep(),
                    _buildDetailsStep(),
                    _buildLocationStep(),
                    _buildReviewStep(),
                  ],
                ),
              ),
            ),
            
            // Footer
            Container(
              padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: Colors.grey.shade200),
                ),
              ),
              child: isSmallScreen 
                  ? Column(
                      children: [
                        if (_currentStep.index > 0)
                          SizedBox(
                            width: double.infinity,
                            child: TextButton.icon(
                              onPressed: _previousStep,
                              icon: const Icon(Icons.arrow_back),
                              label: const Text('Previous'),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              ),
                            ),
                          ),
                        if (_currentStep.index > 0) const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: _currentStep == InventoryWizardStep.review
                              ? ElevatedButton.icon(
                                  onPressed: _isLoading ? null : _saveInventoryItem,
                                  icon: _isLoading 
                                      ? const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        )
                                      : const Icon(Icons.save),
                                  label: Text(widget.item == null ? 'Create Item' : 'Update Item'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Theme.of(context).colorScheme.primary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  ),
                                )
                              : ElevatedButton.icon(
                                  onPressed: _canGoNext() ? _nextStep : null,
                                  icon: const Icon(Icons.arrow_forward),
                                  label: const Text('Next'),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Theme.of(context).colorScheme.primary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  ),
                                ),
                        ),
                      ],
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (_currentStep.index > 0)
                          TextButton.icon(
                            onPressed: _previousStep,
                            icon: const Icon(Icons.arrow_back),
                            label: const Text('Previous'),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            ),
                          )
                        else
                          const SizedBox(),
                        
                        if (_currentStep == InventoryWizardStep.review)
                          ElevatedButton.icon(
                            onPressed: _isLoading ? null : _saveInventoryItem,
                            icon: _isLoading 
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  )
                                : const Icon(Icons.save),
                            label: Text(widget.item == null ? 'Create Item' : 'Update Item'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                            ),
                          )
                        else
                          ElevatedButton.icon(
                            onPressed: _canGoNext() ? _nextStep : null,
                            icon: const Icon(Icons.arrow_forward),
                            label: const Text('Next'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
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

  Widget _buildTrackingTypeStep() {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 600;
    
    return SingleChildScrollView(
      padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How do you want to track this item?',
            style: GoogleFonts.roboto(
              fontSize: isSmallScreen ? 16 : 18,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          SizedBox(height: isSmallScreen ? 6 : 8),
          Text(
            'Choose the tracking method that best fits your needs:',
            style: GoogleFonts.roboto(
              fontSize: isSmallScreen ? 14 : 16,
              color: Colors.grey.shade600,
            ),
          ),
          SizedBox(height: isSmallScreen ? 24 : 32),
          
          // Bulk Location Storage Option
          _buildTrackingOption(
            isSelected: _trackingType == 'location',
            onTap: () => setState(() => _trackingType = 'location'),
            icon: Icons.location_on_outlined,
            title: 'Bulk Location Storage',
            description: 'Track items by quantity in specific locations. Best for bulk inventory like screws, cables, etc.',
            color: Theme.of(context).colorScheme.primary,
            isSmallScreen: isSmallScreen,
          ),
          
          SizedBox(height: isSmallScreen ? 12 : 16),
          
          // Individual QR Items Option
          _buildTrackingOption(
            isSelected: _trackingType == 'per_item',
            onTap: () => setState(() => _trackingType = 'per_item'),
            icon: Icons.qr_code,
            title: 'Individual QR Items',
            description: 'Track each item individually with unique QR codes. Best for valuable items like laptops, tools, etc.',
            color: const Color(0xFFFFA726),
            isSmallScreen: isSmallScreen,
          ),
        ],
      ),
    );
  }

  Widget _buildTrackingOption({
    required bool isSelected,
    required VoidCallback onTap,
    required IconData icon,
    required String title,
    required String description,
    required Color color,
    required bool isSmallScreen,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(isSmallScreen ? 16 : 20),
        decoration: BoxDecoration(
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(12),
          color: isSelected ? color.withValues(alpha: 0.05) : Colors.transparent,
        ),
        child: isSmallScreen 
            ? Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isSelected ? color.withValues(alpha: 0.1) : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          icon,
                          color: isSelected ? color : Colors.grey.shade600,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          title,
                          style: GoogleFonts.roboto(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? color : Colors.grey.shade800,
                          ),
                        ),
                      ),
                      if (isSelected)
                        Icon(
                          Icons.check_circle,
                          color: color,
                          size: 20,
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    style: GoogleFonts.roboto(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSelected ? color.withValues(alpha: 0.1) : Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      icon,
                      color: isSelected ? color : Colors.grey.shade600,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: GoogleFonts.roboto(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? color : Colors.grey.shade800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          description,
                          style: GoogleFonts.roboto(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isSelected)
                    Icon(
                      Icons.check_circle,
                      color: color,
                      size: 24,
                    ),
                ],
              ),
      ),
    );
  }

  Widget _buildBasicStep() {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 600;
    
    return SingleChildScrollView(
      padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Enter the basic information for your inventory item',
            style: GoogleFonts.roboto(
              fontSize: isSmallScreen ? 14 : 16,
              color: Colors.grey.shade600,
            ),
          ),
          SizedBox(height: isSmallScreen ? 24 : 32),
          
          TextFormField(
            controller: _itemNameController,
            decoration: InputDecoration(
              labelText: 'Item Name *',
              hintText: 'Enter the name of the item',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              prefixIcon: const Icon(Icons.inventory_2),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: isSmallScreen ? 12 : 16,
              ),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Item name is required';
              }
              return null;
            },
            onChanged: (value) => setState(() {}),
          ),
          SizedBox(height: isSmallScreen ? 16 : 24),
          
          TextFormField(
            controller: _inventoryNumberController,
            decoration: InputDecoration(
              labelText: 'Inventory Number *',
              hintText: 'Enter a unique inventory number',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              prefixIcon: const Icon(Icons.qr_code),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: isSmallScreen ? 12 : 16,
              ),
            ),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Inventory number is required';
              }
              return null;
            },
            onChanged: (value) => setState(() {}),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsStep() {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 600;
    
    return SingleChildScrollView(
      padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Set the quantity and stock threshold for this item',
            style: GoogleFonts.roboto(
              fontSize: isSmallScreen ? 14 : 16,
              color: Colors.grey.shade600,
            ),
          ),
          SizedBox(height: isSmallScreen ? 24 : 32),
          
          // Form fields layout - responsive
          isSmallScreen 
              ? Column(
                  children: [
                    TextFormField(
                      controller: _quantityController,
                      decoration: InputDecoration(
                        labelText: 'Initial Quantity *',
                        hintText: '0',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.numbers),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Quantity is required';
                        }
                        if (int.tryParse(value) == null || int.parse(value) < 0) {
                          return 'Enter a valid number';
                        }
                        return null;
                      },
                      onChanged: (value) => setState(() {}),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _lowStockController,
                      decoration: InputDecoration(
                        labelText: 'Low Stock Threshold *',
                        hintText: '5',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.warning),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Threshold is required';
                        }
                        if (int.tryParse(value) == null || int.parse(value) < 0) {
                          return 'Enter a valid number';
                        }
                        return null;
                      },
                      onChanged: (value) => setState(() {}),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _quantityController,
                        decoration: InputDecoration(
                          labelText: 'Initial Quantity *',
                          hintText: '0',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          prefixIcon: const Icon(Icons.numbers),
                        ),
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Quantity is required';
                          }
                          if (int.tryParse(value) == null || int.parse(value) < 0) {
                            return 'Enter a valid number';
                          }
                          return null;
                        },
                        onChanged: (value) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextFormField(
                        controller: _lowStockController,
                        decoration: InputDecoration(
                          labelText: 'Low Stock Threshold *',
                          hintText: '5',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          prefixIcon: const Icon(Icons.warning),
                        ),
                        keyboardType: TextInputType.number,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Threshold is required';
                          }
                          if (int.tryParse(value) == null || int.parse(value) < 0) {
                            return 'Enter a valid number';
                          }
                          return null;
                        },
                        onChanged: (value) => setState(() {}),
                      ),
                    ),
                  ],
                ),
          
          SizedBox(height: isSmallScreen ? 16 : 24),
          
          // Serial number prefix for individual items
          if (_trackingType == 'per_item') ...[
            TextFormField(
              controller: _serialPrefixController,
              decoration: InputDecoration(
                labelText: 'Serial Number Prefix (Optional)',
                hintText: 'e.g., LAPTOP, TOOL, DEV',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: const Icon(Icons.tag),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: isSmallScreen ? 12 : 16,
                ),
                helperText: 'Format: PREFIX-0001, PREFIX-0002, etc.',
              ),
              textCapitalization: TextCapitalization.characters,
              onChanged: (value) => setState(() {}),
            ),
            SizedBox(height: isSmallScreen ? 16 : 24),
          ],
          
          // Show selected tracking method and generation info
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _trackingType == 'per_item' 
                  ? const Color(0xFFFFA726).withValues(alpha: 0.05)
                  : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _trackingType == 'per_item' 
                    ? const Color(0xFFFFA726)
                    : Colors.grey.shade200,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      _trackingType == 'location' ? Icons.location_on : Icons.qr_code,
                      color: _trackingType == 'location' 
                          ? Theme.of(context).colorScheme.primary 
                          : const Color(0xFFFFA726),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tracking Method',
                            style: GoogleFonts.roboto(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          Text(
                            _trackingType == 'location' 
                                ? 'Bulk Location Storage' 
                                : 'Individual QR Items',
                            style: GoogleFonts.roboto(
                              fontSize: 16,
                              color: Colors.grey.shade900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_trackingType == 'per_item' && int.tryParse(_quantityController.text) != null && int.parse(_quantityController.text) > 0) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFA726).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFFFFA726).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.auto_awesome,
                          color: const Color(0xFFFFA726),
                          size: isSmallScreen ? 20 : 24,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Auto-Generation Info',
                                style: GoogleFonts.roboto(
                                  fontSize: isSmallScreen ? 12 : 14,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFFFA726),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${_quantityController.text} individual items will be created with:',
                                style: GoogleFonts.roboto(
                                  fontSize: isSmallScreen ? 11 : 12,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(Icons.qr_code, size: 16, color: Colors.grey.shade600),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Unique QR codes',
                                    style: GoogleFonts.roboto(
                                      fontSize: isSmallScreen ? 10 : 11,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Icon(Icons.tag, size: 16, color: Colors.grey.shade600),
                                  const SizedBox(width: 6),
                                  Text(
                                    _serialPrefixController.text.trim().isEmpty 
                                        ? 'Serial: ITEM-[timestamp]-0001, ITEM-[timestamp]-0002, etc.'
                                        : 'Serial: ${_serialPrefixController.text.trim().toUpperCase()}-0001, ${_serialPrefixController.text.trim().toUpperCase()}-0002, etc.',
                                    style: GoogleFonts.roboto(
                                      fontSize: isSmallScreen ? 10 : 11,
                                      color: Colors.grey.shade600,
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
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationStep() {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 600;
    
    return Padding(
      padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Select a location for this item',
            style: GoogleFonts.roboto(
              fontSize: isSmallScreen ? 14 : 16,
              color: Colors.grey.shade600,
            ),
          ),
          SizedBox(height: isSmallScreen ? 16 : 24),
          
          // No location checkbox
          Container(
            padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
            decoration: BoxDecoration(
              color: _noLocationSelected 
                  ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.05)
                  : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _noLocationSelected 
                    ? Theme.of(context).colorScheme.primary
                    : Colors.grey.shade300,
                width: _noLocationSelected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Checkbox(
                  value: _noLocationSelected,
                  onChanged: (bool? value) {
                    setState(() {
                      _noLocationSelected = value ?? false;
                      if (_noLocationSelected) {
                        _selectedLocationId = null; // Clear location selection
                      }
                    });
                  },
                  activeColor: Theme.of(context).colorScheme.primary,
                ),
                SizedBox(width: isSmallScreen ? 8 : 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'No location assigned yet',
                        style: GoogleFonts.roboto(
                          fontSize: isSmallScreen ? 14 : 16,
                          fontWeight: FontWeight.w600,
                          color: _noLocationSelected 
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey.shade800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Item will be created without a specific location',
                        style: GoogleFonts.roboto(
                          fontSize: isSmallScreen ? 12 : 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          
          SizedBox(height: isSmallScreen ? 16 : 24),
          
          // Or divider
          if (!_noLocationSelected) ...[
            Row(
              children: [
                Expanded(child: Divider(color: Colors.grey.shade300)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    'OR',
                    style: GoogleFonts.roboto(
                      fontSize: 12,
                      color: Colors.grey.shade500,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Expanded(child: Divider(color: Colors.grey.shade300)),
              ],
            ),
            SizedBox(height: isSmallScreen ? 16 : 24),
          ],
          
          // Locations list (only show if no location is not selected)
          if (!_noLocationSelected)
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: _allLocations.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.location_off,
                                size: isSmallScreen ? 48 : 64,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No locations available',
                                style: GoogleFonts.roboto(
                                  fontSize: isSmallScreen ? 14 : 16,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'You can create locations in the Locations page',
                                style: GoogleFonts.roboto(
                                  fontSize: isSmallScreen ? 12 : 14,
                                  color: Colors.grey.shade500,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _allLocations.length,
                        itemBuilder: (context, index) {
                          final location = _allLocations[index];
                          final isSelected = _selectedLocationId == location.id;
                          
                          return ListTile(
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isSelected 
                                    ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)
                                    : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                Icons.location_on,
                                color: isSelected 
                                    ? Theme.of(context).colorScheme.primary 
                                    : Colors.grey.shade600,
                                size: isSmallScreen ? 18 : 20,
                              ),
                            ),
                            title: Text(
                              location.name,
                              style: TextStyle(fontSize: isSmallScreen ? 14 : 16),
                            ),
                            subtitle: Text(
                              'QR: ${location.qrCode}',
                              style: TextStyle(fontSize: isSmallScreen ? 12 : 14),
                            ),
                            trailing: isSelected 
                                ? Icon(
                                    Icons.check_circle,
                                    color: Theme.of(context).colorScheme.primary,
                                    size: isSmallScreen ? 18 : 24,
                                  ) 
                                : null,
                            selected: isSelected,
                            selectedTileColor: Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
                            onTap: () {
                              setState(() {
                                _selectedLocationId = location.id;
                                _noLocationSelected = false; // Clear no location checkbox
                              });
                            },
                          );
                        },
                      ),
              ),
            )
          else
            // Show a placeholder when no location is selected
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: isSmallScreen ? 48 : 64,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No location assigned',
                          style: GoogleFonts.roboto(
                            fontSize: isSmallScreen ? 14 : 16,
                            fontWeight: FontWeight.w500,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Item will be created without a specific location\nYou can assign a location later',
                          style: GoogleFonts.roboto(
                            fontSize: isSmallScreen ? 12 : 14,
                            color: Colors.grey.shade600,
                          ),
                          textAlign: TextAlign.center,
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

  Widget _buildReviewStep() {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 600;
    final selectedLocation = _allLocations.where((l) => l.id == _selectedLocationId).firstOrNull;
    
    return SingleChildScrollView(
      padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Review your inventory item details',
            style: GoogleFonts.roboto(
              fontSize: isSmallScreen ? 14 : 16,
              color: Colors.grey.shade600,
            ),
          ),
          SizedBox(height: isSmallScreen ? 24 : 32),
          
          Container(
            padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildReviewItem('Tracking Method', _trackingType == 'location' ? 'Bulk Location Storage' : 'Individual QR Items', isSmallScreen),
                _buildReviewItem('Item Name', _itemNameController.text, isSmallScreen),
                _buildReviewItem('Inventory Number', _inventoryNumberController.text, isSmallScreen),
                _buildReviewItem('Initial Quantity', _quantityController.text, isSmallScreen),
                _buildReviewItem('Low Stock Threshold', _lowStockController.text, isSmallScreen),
                if (_trackingType == 'per_item')
                  _buildReviewItem('Serial Number Prefix', _serialPrefixController.text.trim().isEmpty ? 'ITEM-[timestamp]' : _serialPrefixController.text.trim().toUpperCase(), isSmallScreen),
                _buildReviewItem('Location', _noLocationSelected ? 'No location assigned' : (selectedLocation?.name ?? 'Not selected'), isSmallScreen),
                
                // QR Code and Serial Number generation info for individual items
                if (_trackingType == 'per_item' && int.tryParse(_quantityController.text) != null && int.parse(_quantityController.text) > 0) ...[
                  SizedBox(height: isSmallScreen ? 16 : 24),
                  Container(
                    padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFA726).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFFFFA726).withValues(alpha: 0.3),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.auto_awesome,
                              color: const Color(0xFFFFA726),
                              size: isSmallScreen ? 18 : 20,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Individual Item Generation',
                              style: GoogleFonts.roboto(
                                fontSize: isSmallScreen ? 12 : 14,
                                fontWeight: FontWeight.w600,
                                color: const Color(0xFFFFA726),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${_quantityController.text} individual items will be automatically created with:',
                          style: GoogleFonts.roboto(
                            fontSize: isSmallScreen ? 11 : 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(Icons.qr_code, size: 16, color: Colors.grey.shade600),
                            const SizedBox(width: 8),
                            Text(
                              'Unique QR codes for each item',
                              style: GoogleFonts.roboto(
                                fontSize: isSmallScreen ? 10 : 11,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.tag, size: 16, color: Colors.grey.shade600),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _serialPrefixController.text.isEmpty 
                                    ? 'Auto-generated serial numbers'
                                    : 'Serial numbers: ${_serialPrefixController.text}-0001, ${_serialPrefixController.text}-0002, etc.',
                                style: GoogleFonts.roboto(
                                  fontSize: isSmallScreen ? 10 : 11,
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
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewItem(String label, String value, bool isSmallScreen) {
    return Padding(
      padding: EdgeInsets.only(bottom: isSmallScreen ? 12 : 16),
      child: isSmallScreen
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.roboto(
                    fontWeight: FontWeight.w500,
                    color: Colors.grey.shade700,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: GoogleFonts.roboto(
                    color: Colors.grey.shade900,
                    fontSize: 14,
                  ),
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 150,
                  child: Text(
                    label,
                    style: GoogleFonts.roboto(
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    value,
                    style: GoogleFonts.roboto(
                      color: Colors.grey.shade900,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}