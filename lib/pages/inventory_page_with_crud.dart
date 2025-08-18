import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/inventory_item.dart';
import '../models/supplier.dart';
import '../models/location.dart';
import '../services/inventory_service.dart';

class InventoryPageWithCrud extends StatefulWidget {
  const InventoryPageWithCrud({super.key});

  @override
  State<InventoryPageWithCrud> createState() => _InventoryPageWithCrudState();
}

class _InventoryPageWithCrudState extends State<InventoryPageWithCrud> {
  final InventoryService _inventoryService = InventoryService();
  final TextEditingController _searchController = TextEditingController();
  
  List<InventoryItem> _inventoryItems = [];
  List<InventoryItem> _filteredItems = [];
  List<Supplier> _suppliers = [];
  List<Location> _locations = [];
  
  bool _isLoading = false;
  String? _errorMessage;
  
  // Filter states
  bool _showLowStockOnly = false;
  String? _selectedSupplierFilter;
  String? _selectedLocationFilter;
  bool _isCardView = true; // Toggle between card and table view

  @override
  void initState() {
    super.initState();
    _loadData();
    _searchController.addListener(_filterItems);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        _inventoryService.getAllInventoryItems(),
        _inventoryService.getAllSuppliers(),
        _inventoryService.getAllLocations(),
      ]);
      
      setState(() {
        _inventoryItems = results[0] as List<InventoryItem>;
        _suppliers = results[1] as List<Supplier>;
        _locations = results[2] as List<Location>;
        _filteredItems = _inventoryItems;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  void _filterItems() {
    final searchTerm = _searchController.text.toLowerCase();
    setState(() {
      _filteredItems = _inventoryItems.where((item) {
        final matchesSearch = item.itemName.toLowerCase().contains(searchTerm) ||
                             item.inventoryNumber.toLowerCase().contains(searchTerm) ||
                             (item.supplierName?.toLowerCase().contains(searchTerm) ?? false) ||
                             (item.locationName?.toLowerCase().contains(searchTerm) ?? false);
        
        final matchesLowStock = !_showLowStockOnly || item.isLowStock;
        final matchesSupplier = _selectedSupplierFilter == null || item.supplierId == _selectedSupplierFilter;
        final matchesLocation = _selectedLocationFilter == null || item.locationId == _selectedLocationFilter;
        
        return matchesSearch && matchesLowStock && matchesSupplier && matchesLocation;
      }).toList();
    });
  }

  Future<void> _showAddInventoryDialog() async {
    await showDialog(
      context: context,
      builder: (context) => AddEditInventoryDialog(
        suppliers: _suppliers,
        locations: _locations,
        inventoryService: _inventoryService,
        onSave: () {
          _loadData();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Inventory item added successfully')),
            );
          }
        },
      ),
    );
  }

  Future<void> _showEditInventoryDialog(InventoryItem item) async {
    await showDialog(
      context: context,
      builder: (context) => AddEditInventoryDialog(
        item: item,
        suppliers: _suppliers,
        locations: _locations,
        inventoryService: _inventoryService,
        onSave: () {
          _loadData();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Inventory item updated successfully')),
            );
          }
        },
      ),
    );
  }

  Future<void> _deleteInventoryItem(InventoryItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Inventory Item'),
        content: Text('Are you sure you want to delete "${item.itemName}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: const Color(0xFFE65100)),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _inventoryService.deleteInventoryItem(item.id);
        _loadData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Inventory item deleted successfully')),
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

  Widget _buildQuickStatCard(String title, String value, IconData icon, Color color) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(height: 12),
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: 0, end: int.tryParse(value) ?? 0),
            duration: const Duration(milliseconds: 800),
            builder: (context, value, child) {
              return Text(
                value.toString(),
                style: GoogleFonts.roboto(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              );
            },
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: GoogleFonts.roboto(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showFilterDialog() async {
    await showDialog(
      context: context,
      builder: (context) => FilterDialog(
        showLowStockOnly: _showLowStockOnly,
        selectedSupplierId: _selectedSupplierFilter,
        selectedLocationId: _selectedLocationFilter,
        suppliers: _suppliers,
        locations: _locations,
        onApplyFilters: (showLowStock, supplierId, locationId) {
          setState(() {
            _showLowStockOnly = showLowStock;
            _selectedSupplierFilter = supplierId;
            _selectedLocationFilter = locationId;
          });
          _filterItems();
        },
      ),
    );
  }

  Widget _buildInventoryPage() {
    return Column(
      children: [
        // Modern header section with centered stats cards
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
                Theme.of(context).colorScheme.primary.withValues(alpha: 0.02),
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Centered stats cards
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildQuickStatCard(
                      "Total Items", 
                      _inventoryItems.length.toString(),
                      Icons.inventory_2_outlined,
                      Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 24),
                    _buildQuickStatCard(
                      "Low Stock", 
                      _inventoryItems.where((item) => item.isLowStock).length.toString(),
                      Icons.warning_outlined,
                      Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 24),
                    _buildQuickStatCard(
                      "Suppliers", 
                      _suppliers.length.toString(),
                      Icons.business_outlined,
                      Theme.of(context).colorScheme.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                
                // Search and action bar
                Row(
                  children: [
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
                            hintText: "Search inventory items, suppliers, or locations...",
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
                    
                    // View toggle button
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade300, width: 1.5),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => setState(() => _isCardView = true),
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(16),
                                bottomLeft: Radius.circular(16),
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                decoration: BoxDecoration(
                                  color: _isCardView ? Theme.of(context).colorScheme.primary : Colors.transparent,
                                  borderRadius: const BorderRadius.only(
                                    topLeft: Radius.circular(16),
                                    bottomLeft: Radius.circular(16),
                                  ),
                                ),
                                child: Icon(
                                  Icons.grid_view,
                                  color: _isCardView ? Colors.white : Colors.grey.shade600,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                          Container(width: 1, height: 20, color: Colors.grey.shade300),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => setState(() => _isCardView = false),
                              borderRadius: const BorderRadius.only(
                                topRight: Radius.circular(16),
                                bottomRight: Radius.circular(16),
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                decoration: BoxDecoration(
                                  color: !_isCardView ? Theme.of(context).colorScheme.primary : Colors.transparent,
                                  borderRadius: const BorderRadius.only(
                                    topRight: Radius.circular(16),
                                    bottomRight: Radius.circular(16),
                                  ),
                                ),
                                child: Icon(
                                  Icons.table_rows,
                                  color: !_isCardView ? Colors.white : Colors.grey.shade600,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    
                    // Filter button with badge
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      decoration: BoxDecoration(
                        color: (_showLowStockOnly || _selectedSupplierFilter != null || _selectedLocationFilter != null)
                            ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: (_showLowStockOnly || _selectedSupplierFilter != null || _selectedLocationFilter != null)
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
                                  color: (_showLowStockOnly || _selectedSupplierFilter != null || _selectedLocationFilter != null)
                                      ? Theme.of(context).colorScheme.primary
                                      : Colors.grey.shade600,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  "Filters",
                                  style: GoogleFonts.roboto(
                                    color: (_showLowStockOnly || _selectedSupplierFilter != null || _selectedLocationFilter != null)
                                        ? Theme.of(context).colorScheme.primary
                                        : Colors.grey.shade600,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (_showLowStockOnly || _selectedSupplierFilter != null || _selectedLocationFilter != null)
                                  Container(
                                    margin: const EdgeInsets.only(left: 8),
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context).colorScheme.primary,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      ((_showLowStockOnly ? 1 : 0) + 
                                      (_selectedSupplierFilter != null ? 1 : 0) + 
                                      (_selectedLocationFilter != null ? 1 : 0)).toString(),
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
                    
                    // Add item button with gradient
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Theme.of(context).colorScheme.primary,
                            Theme.of(context).colorScheme.primary.withValues(alpha: 0.8),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: _showAddInventoryDialog,
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.add_rounded, color: Colors.white, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  "Add Item",
                                  style: GoogleFonts.roboto(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        
        // Inventory table
        Expanded(
          child: _isLoading
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "Loading inventory...",
                        style: GoogleFonts.roboto(
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                )
              : _filteredItems.isEmpty
                  ? _buildEmptyState()
                  : _isCardView
                      ? _buildInventoryCards()
                      : _buildInventoryTable(),
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              _searchController.text.isNotEmpty 
                  ? Icons.search_off_rounded
                  : Icons.inventory_2_outlined,
              size: 64,
              color: Colors.grey.shade400,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            _searchController.text.isNotEmpty
                ? "No items found"
                : "No inventory items yet",
            style: GoogleFonts.roboto(
              fontSize: 24,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _searchController.text.isNotEmpty
                ? "Try adjusting your search or filters"
                : "Get started by adding your first inventory item",
            style: GoogleFonts.roboto(
              fontSize: 16,
              color: Colors.grey.shade500,
            ),
          ),
          if (_searchController.text.isEmpty) ...[
            const SizedBox(height: 24),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Theme.of(context).colorScheme.primary,
                    Theme.of(context).colorScheme.primary.withValues(alpha: 0.8),
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: _showAddInventoryDialog,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.add_rounded, color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          "Add Your First Item",
                          style: GoogleFonts.roboto(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInventoryCards() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: GridView.builder(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 16,
          crossAxisSpacing: 16,
          childAspectRatio: 1.2,
        ),
        itemCount: _filteredItems.length,
        itemBuilder: (context, index) {
          final item = _filteredItems[index];
          return _buildInventoryCard(item);
        },
      ),
    );
  }

  Widget _buildInventoryCard(InventoryItem item) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: item.isLowStock 
            ? Border.all(color: const Color(0xFFE65100), width: 2)
            : Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: item.isLowStock 
                ? const Color(0xFFE65100).withValues(alpha: 0.1)
                : Colors.black.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _showEditInventoryDialog(item),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with stock status
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.itemName,
                        style: GoogleFonts.roboto(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade800,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (item.isLowStock)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE65100),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.warning_rounded,
                              color: Colors.white,
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              "LOW",
                              style: GoogleFonts.roboto(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                
                // Inventory number
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    item.inventoryNumber,
                    style: GoogleFonts.robotoMono(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                
                // Stock level without progress bar
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: item.isLowStock 
                        ? const Color(0xFFE65100).withValues(alpha: 0.1)
                        : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 16,
                        color: item.isLowStock 
                            ? const Color(0xFFE65100)
                            : Colors.grey.shade600,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "${item.quantity} units in stock",
                              style: GoogleFonts.roboto(
                                fontWeight: FontWeight.w600,
                                color: item.isLowStock 
                                    ? const Color(0xFFE65100)
                                    : Colors.grey.shade800,
                              ),
                            ),
                            if (item.isLowStock)
                              Text(
                                "Below threshold of ${item.lowStockThreshold}",
                                style: GoogleFonts.roboto(
                                  fontSize: 12,
                                  color: const Color(0xFFE65100),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                
                // Supplier and Location
                if (item.supplierName != null) ...[
                  Row(
                    children: [
                      Icon(Icons.business_outlined, size: 14, color: Colors.grey.shade500),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.supplierName!,
                          style: GoogleFonts.roboto(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                ],
                
                if (item.locationName != null) ...[
                  Row(
                    children: [
                      Icon(Icons.location_on_outlined, size: 14, color: Colors.grey.shade500),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          item.locationName!,
                          style: GoogleFonts.roboto(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
                
                const Spacer(),
                
                // Three-dot menu for actions
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      _showEditInventoryDialog(item);
                    } else if (value == 'delete') {
                      _deleteInventoryItem(item);
                    }
                  },
                  itemBuilder: (context) => [
                    PopupMenuItem<String>(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(
                            Icons.edit_rounded, 
                            size: 16, 
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          const Text('Edit Item'),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: [
                          const Icon(Icons.delete_rounded, size: 16, color: Color(0xFFE65100)),
                          const SizedBox(width: 8),
                          const Text('Delete Item'),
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
      ),
    );
  }

  Widget _buildInventoryTable() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          // Table header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    "Item Name",
                    style: GoogleFonts.roboto(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    "Inventory Number",
                    style: GoogleFonts.roboto(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    "Stock",
                    style: GoogleFonts.roboto(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    "Supplier",
                    style: GoogleFonts.roboto(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    "Location",
                    style: GoogleFonts.roboto(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
                SizedBox(
                  width: 100,
                  child: Text(
                    "Actions",
                    style: GoogleFonts.roboto(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
          
          // Table body
          Expanded(
            child: ListView.builder(
              itemCount: _filteredItems.length,
              itemBuilder: (context, index) {
                final item = _filteredItems[index];
                return Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: Colors.grey.shade200,
                        width: 1,
                      ),
                    ),
                    color: item.isLowStock 
                        ? const Color(0xFFE65100).withOpacity(0.05)
                        : null,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: Row(
                          children: [
                            if (item.isLowStock)
                              Container(
                                margin: const EdgeInsets.only(right: 12),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE65100),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.warning_rounded,
                                      color: Colors.white,
                                      size: 12,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      "LOW",
                                      style: GoogleFonts.roboto(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            Expanded(
                              child: Text(
                                item.itemName,
                                style: GoogleFonts.roboto(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          item.inventoryNumber,
                          style: GoogleFonts.roboto(
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          "${item.quantity} ${item.isLowStock ? '(Low: ${item.lowStockThreshold})' : ''}",
                          style: GoogleFonts.roboto(
                            color: item.isLowStock 
                                ? const Color(0xFFE65100)
                                : Colors.black87,
                            fontWeight: item.isLowStock 
                                ? FontWeight.w600
                                : null,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          item.supplierName ?? "No supplier",
                          style: GoogleFonts.roboto(
                            color: item.supplierName != null
                                ? Colors.black87
                                : Colors.grey.shade500,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          item.locationName ?? "No location",
                          style: GoogleFonts.roboto(
                            color: item.locationName != null
                                ? Colors.black87
                                : Colors.grey.shade500,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 100,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Tooltip(
                              message: "Edit Item",
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: IconButton(
                                  onPressed: () => _showEditInventoryDialog(item),
                                  icon: const Icon(Icons.edit_rounded, size: 18),
                                  color: Theme.of(context).colorScheme.primary,
                                  padding: const EdgeInsets.all(8),
                                  constraints: const BoxConstraints(
                                    minWidth: 36,
                                    minHeight: 36,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'delete') {
                                  _deleteInventoryItem(item);
                                }
                              },
                              itemBuilder: (context) => [
                                PopupMenuItem<String>(
                                  value: 'delete',
                                  child: Row(
                                    children: [
                                      const Icon(Icons.delete_rounded, size: 16, color: Color(0xFFE65100)),
                                      const SizedBox(width: 8),
                                      Text(
                                        'Delete Item',
                                        style: GoogleFonts.roboto(color: const Color(0xFFE65100)),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              child: Tooltip(
                                message: "More Actions",
                                child: Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    Icons.more_vert,
                                    size: 18,
                                    color: Colors.grey.shade600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          // Error message
          if (_errorMessage != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red.shade700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(color: Colors.red.shade700),
                    ),
                  ),
                  IconButton(
                    onPressed: _loadData,
                    icon: const Icon(Icons.refresh),
                    color: Colors.red.shade700,
                  ),
                ],
              ),
            ),
          
          // Inventory content
          Expanded(
            child: _buildInventoryPage(),
          ),
        ],
      ),
    );
  }
}

// Add/Edit Inventory Dialog - simplified version
class AddEditInventoryDialog extends StatefulWidget {
  final InventoryItem? item;
  final List<Supplier> suppliers;
  final List<Location> locations;
  final InventoryService inventoryService;
  final VoidCallback onSave;

  const AddEditInventoryDialog({
    super.key,
    this.item,
    required this.suppliers,
    required this.locations,
    required this.inventoryService,
    required this.onSave,
  });

  @override
  State<AddEditInventoryDialog> createState() => _AddEditInventoryDialogState();
}

class _AddEditInventoryDialogState extends State<AddEditInventoryDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _itemNameController;
  late TextEditingController _inventoryNumberController;
  late TextEditingController _quantityController;
  late TextEditingController _lowStockController;
  
  String? _selectedSupplierId;
  String? _selectedLocationId;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _itemNameController = TextEditingController(text: widget.item?.itemName ?? '');
    _inventoryNumberController = TextEditingController(text: widget.item?.inventoryNumber ?? '');
    _quantityController = TextEditingController(text: widget.item?.quantity.toString() ?? '0');
    _lowStockController = TextEditingController(text: widget.item?.lowStockThreshold.toString() ?? '5');
    _selectedSupplierId = widget.item?.supplierId;
    _selectedLocationId = widget.item?.locationId;
  }

  @override
  void dispose() {
    _itemNameController.dispose();
    _inventoryNumberController.dispose();
    _quantityController.dispose();
    _lowStockController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      
      try {
        if (widget.item == null) {
          // Create new item
          await widget.inventoryService.createInventoryItem(
            itemName: _itemNameController.text.trim(),
            inventoryNumber: _inventoryNumberController.text.trim(),
            quantity: int.parse(_quantityController.text),
            lowStockThreshold: int.parse(_lowStockController.text),
            locationId: _selectedLocationId,
            supplierId: _selectedSupplierId,
          );
        } else {
          // Update existing item
          await widget.inventoryService.updateInventoryItem(
            id: widget.item!.id,
            itemName: _itemNameController.text.trim(),
            inventoryNumber: _inventoryNumberController.text.trim(),
            quantity: int.parse(_quantityController.text),
            lowStockThreshold: int.parse(_lowStockController.text),
            locationId: _selectedLocationId,
            supplierId: _selectedSupplierId,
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
    return AlertDialog(
      title: Text(widget.item == null ? 'Add Inventory Item' : 'Edit Inventory Item'),
      content: SizedBox(
        width: 500,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _itemNameController,
                      decoration: const InputDecoration(
                        labelText: 'Item Name *',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Item name is required';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _inventoryNumberController,
                      decoration: const InputDecoration(
                        labelText: 'Inventory Number *',
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Inventory number is required';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _quantityController,
                      decoration: const InputDecoration(
                        labelText: 'Quantity *',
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
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextFormField(
                      controller: _lowStockController,
                      decoration: const InputDecoration(
                        labelText: 'Low Stock Threshold *',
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
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedSupplierId,
                      decoration: const InputDecoration(
                        labelText: 'Supplier',
                      ),
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('No supplier'),
                        ),
                        ...widget.suppliers.map((supplier) => DropdownMenuItem<String>(
                          value: supplier.id,
                          child: Text(supplier.name),
                        )),
                      ],
                      onChanged: (value) {
                        setState(() => _selectedSupplierId = value);
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: _selectedLocationId,
                      decoration: const InputDecoration(
                        labelText: 'Location',
                      ),
                      items: [
                        const DropdownMenuItem<String>(
                          value: null,
                          child: Text('No location'),
                        ),
                        ...widget.locations.map((location) => DropdownMenuItem<String>(
                          value: location.id,
                          child: Text(location.name),
                        )),
                      ],
                      onChanged: (value) {
                        setState(() => _selectedLocationId = value);
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _save,
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Colors.white,
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : Text(widget.item == null ? 'Add' : 'Save'),
        ),
      ],
    );
  }
}

// Filter Dialog
class FilterDialog extends StatefulWidget {
  final bool showLowStockOnly;
  final String? selectedSupplierId;
  final String? selectedLocationId;
  final List<Supplier> suppliers;
  final List<Location> locations;
  final Function(bool, String?, String?) onApplyFilters;

  const FilterDialog({
    super.key,
    required this.showLowStockOnly,
    required this.selectedSupplierId,
    required this.selectedLocationId,
    required this.suppliers,
    required this.locations,
    required this.onApplyFilters,
  });

  @override
  State<FilterDialog> createState() => _FilterDialogState();
}

class _FilterDialogState extends State<FilterDialog> {
  late bool _showLowStockOnly;
  late String? _selectedSupplierId;
  late String? _selectedLocationId;

  @override
  void initState() {
    super.initState();
    _showLowStockOnly = widget.showLowStockOnly;
    _selectedSupplierId = widget.selectedSupplierId;
    _selectedLocationId = widget.selectedLocationId;
  }

  void _clearFilters() {
    setState(() {
      _showLowStockOnly = false;
      _selectedSupplierId = null;
      _selectedLocationId = null;
    });
  }

  void _applyFilters() {
    widget.onApplyFilters(_showLowStockOnly, _selectedSupplierId, _selectedLocationId);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.filter_list),
          const SizedBox(width: 8),
          const Text('Filter Inventory'),
          const Spacer(),
          TextButton(
            onPressed: _clearFilters,
            child: const Text('Clear All'),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Low stock filter
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Stock Level',
                      style: GoogleFonts.roboto(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      title: const Text('Show low stock items only'),
                      subtitle: const Text('Items below their threshold'),
                      value: _showLowStockOnly,
                      onChanged: (value) {
                        setState(() {
                          _showLowStockOnly = value ?? false;
                        });
                      },
                      contentPadding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            // Supplier filter
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Supplier',
                      style: GoogleFonts.roboto(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      value: _selectedSupplierId,
                      decoration: const InputDecoration(
                        labelText: 'Filter by supplier',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All suppliers'),
                        ),
                        ...widget.suppliers.map((supplier) => DropdownMenuItem<String?>(
                          value: supplier.id,
                          child: Text(supplier.name),
                        )),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _selectedSupplierId = value;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            
            // Location filter
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Location',
                      style: GoogleFonts.roboto(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      value: _selectedLocationId,
                      decoration: const InputDecoration(
                        labelText: 'Filter by location',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('All locations'),
                        ),
                        ...widget.locations.map((location) => DropdownMenuItem<String?>(
                          value: location.id,
                          child: Text(location.name),
                        )),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _selectedLocationId = value;
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _applyFilters,
          style: ElevatedButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.primary,
            foregroundColor: Colors.white,
          ),
          child: const Text('Apply Filters'),
        ),
      ],
    );
  }
}
