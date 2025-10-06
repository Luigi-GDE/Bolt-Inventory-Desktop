import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/supplier.dart';
import '../services/supplier_service.dart';
import '../services/data_preloader_service.dart';

class SuppliersPage extends StatefulWidget {
  const SuppliersPage({super.key});

  @override
  State<SuppliersPage> createState() => _SuppliersPageState();
}

class _SuppliersPageState extends State<SuppliersPage> {
  final SupplierService _supplierService = SupplierService();
  final DataPreloaderService _preloader = DataPreloaderService();
  final TextEditingController _searchController = TextEditingController();
  
  List<Supplier> _suppliers = [];
  List<Supplier> _filteredSuppliers = [];
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadSuppliers();
    _searchController.addListener(_filterSuppliers);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSuppliers() async {
    final preloadedSuppliers = _preloader.suppliers;
    
    if (preloadedSuppliers != null) {
      setState(() {
        _suppliers = preloadedSuppliers;
        _filteredSuppliers = preloadedSuppliers;
        _isLoading = false;
      });
      
      debugPrint('✅ Using preloaded suppliers data: ${_suppliers.length} suppliers');
      return;
    }
    
    debugPrint('⏳ Preloaded suppliers data not available, loading manually...');
    
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final suppliers = await _supplierService.getAllSuppliers();
      if (mounted) {
        setState(() {
          _suppliers = suppliers;
          _filteredSuppliers = suppliers;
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

  void _filterSuppliers() {
    final searchTerm = _searchController.text.toLowerCase();
    if (mounted) {
      setState(() {
        _filteredSuppliers = _suppliers.where((supplier) {
          return supplier.name.toLowerCase().contains(searchTerm) ||
                 (supplier.contactInfo?.toLowerCase().contains(searchTerm) ?? false);
        }).toList();
      });
    }
  }

  Future<void> _showAddSupplierDialog() async {
    await showDialog(
      context: context,
      builder: (dialogContext) => AddEditSupplierDialog(
        onSave: (name, contactInfo) async {
          try {
            final newSupplier = await _supplierService.createSupplier(name, contactInfo);
            
            // Update cache with new supplier
            _preloader.addSupplierToCache(newSupplier);
            
            // Refresh local state from updated cache
            setState(() {
              _suppliers = _preloader.suppliers ?? _suppliers;
              _filterSuppliers();
            });
            
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Supplier added successfully'),
                  backgroundColor: Theme.of(context).colorScheme.onSurface,
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error adding supplier: $e')),
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _showEditSupplierDialog(Supplier supplier) async {
    await showDialog(
      context: context,
      builder: (dialogContext) => AddEditSupplierDialog(
        supplier: supplier,
        onSave: (name, contactInfo) async {
          try {
            final updatedSupplier = await _supplierService.updateSupplier(supplier.id, name, contactInfo);
            
            // Update cache with modified supplier
            _preloader.updateSupplierInCache(updatedSupplier);
            
            // Refresh local state from updated cache
            setState(() {
              _suppliers = _preloader.suppliers ?? _suppliers;
              _filterSuppliers();
            });
            
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Supplier updated successfully'),
                  backgroundColor: Theme.of(context).colorScheme.onSurface,
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error updating supplier: $e')),
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _deleteSupplier(Supplier supplier) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Supplier'),
        content: Text('Are you sure you want to delete "${supplier.name}"?'),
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
        await _supplierService.deleteSupplier(supplier.id);
        
        // Update cache - remove supplier
        _preloader.removeSupplierFromCache(supplier.id);
        
        // Refresh local state from updated cache
        setState(() {
          _suppliers = _preloader.suppliers ?? _suppliers;
          _filterSuppliers();
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Supplier deleted successfully'),
              backgroundColor: Theme.of(context).colorScheme.onSurface,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error deleting supplier: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with search and add button
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: "Search suppliers...",
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              ElevatedButton.icon(
                onPressed: _showAddSupplierDialog,
                icon: const Icon(Icons.add, color: Colors.white),
                label: const Text("Add Supplier", style: TextStyle(color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          
          // Error message
          if (_errorMessage != null)
            Container(
              padding: const EdgeInsets.all(16),
              margin: const EdgeInsets.only(bottom: 16),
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
                    onPressed: _loadSuppliers,
                    icon: const Icon(Icons.refresh),
                    color: Colors.red.shade700,
                  ),
                ],
              ),
            ),

          // Content area
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredSuppliers.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.people_outline,
                              size: 64,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _searchController.text.isNotEmpty
                                  ? "No suppliers found matching your search"
                                  : "No suppliers yet",
                              style: GoogleFonts.roboto(
                                fontSize: 18,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _searchController.text.isNotEmpty
                                  ? "Try adjusting your search terms"
                                  : "Add your first supplier to get started",
                              style: GoogleFonts.roboto(
                                fontSize: 14,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Card(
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
                                color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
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
                                      "Name",
                                      style: GoogleFonts.roboto(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(context).colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      "Contact Info",
                                      style: GoogleFonts.roboto(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(context).colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 2,
                                    child: Text(
                                      "Created",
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
                                itemCount: _filteredSuppliers.length,
                                itemBuilder: (context, index) {
                                  final supplier = _filteredSuppliers[index];
                                  return Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      border: Border(
                                        bottom: BorderSide(
                                          color: Colors.grey.shade200,
                                          width: 1,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            supplier.name,
                                            style: GoogleFonts.roboto(
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 3,
                                          child: Text(
                                            supplier.contactInfo ?? "No contact info",
                                            style: GoogleFonts.roboto(
                                              color: supplier.contactInfo != null
                                                  ? Colors.black87
                                                  : Colors.grey.shade500,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 2,
                                          child: Text(
                                            "${supplier.createdAt.day}/${supplier.createdAt.month}/${supplier.createdAt.year}",
                                            style: GoogleFonts.roboto(
                                              color: Colors.grey.shade600,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 100,
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              IconButton(
                                                onPressed: () => _showEditSupplierDialog(supplier),
                                                icon: const Icon(Icons.edit, size: 20),
                                                color: Theme.of(context).colorScheme.primary,
                                                tooltip: "Edit",
                                              ),
                                              IconButton(
                                                onPressed: () => _deleteSupplier(supplier),
                                                icon: const Icon(Icons.delete, size: 20),
                                                color: const Color(0xFFE65100), // Darker orange for delete
                                                tooltip: "Delete",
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
                      ),
          ),
        ],
      ),
    );
  }
}

class AddEditSupplierDialog extends StatefulWidget {
  final Supplier? supplier;
  final Function(String name, String? contactInfo) onSave;

  const AddEditSupplierDialog({
    super.key,
    this.supplier,
    required this.onSave,
  });

  @override
  State<AddEditSupplierDialog> createState() => _AddEditSupplierDialogState();
}

class _AddEditSupplierDialogState extends State<AddEditSupplierDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _contactController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.supplier?.name ?? '');
    _contactController = TextEditingController(text: widget.supplier?.contactInfo ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_formKey.currentState!.validate()) {
      if (mounted) setState(() => _isLoading = true);
      
      try {
        await widget.onSave(
          _nameController.text.trim(),
          _contactController.text.trim().isEmpty ? null : _contactController.text.trim(),
        );
        if (mounted) Navigator.of(context).pop();
      } catch (e) {
        // Error handling is done in the parent widget
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.supplier == null ? 'Add Supplier' : 'Edit Supplier'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Name *',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Name is required';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _contactController,
              decoration: const InputDecoration(
                labelText: 'Contact Info',
                border: OutlineInputBorder(),
                hintText: 'Email, phone, address, etc.',
              ),
              maxLines: 3,
            ),
          ],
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
              : Text(
                  widget.supplier == null ? 'Add' : 'Save',
                ),
        ),
      ],
    );
  }
}
