import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/supplier.dart';
import '../models/customer.dart';
import '../services/supplier_service.dart';
import '../services/customer_service.dart';
import '../services/data_preloader_service.dart';

class ContactsPage extends StatefulWidget {
  const ContactsPage({super.key});

  @override
  State<ContactsPage> createState() => _ContactsPageState();
}

class _ContactsPageState extends State<ContactsPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: Column(
        children: [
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
                    child: Text('Suppliers', style: TextStyle(fontSize: 16)),
                  ),
                ),
                Tab(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text('Customers', style: TextStyle(fontSize: 16)),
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
          
          // Tab views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: const [
                SuppliersTab(),
                CustomersTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SuppliersTab extends StatefulWidget {
  const SuppliersTab({super.key});

  @override
  State<SuppliersTab> createState() => _SuppliersTabState();
}

class _SuppliersTabState extends State<SuppliersTab> {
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
    return Container(
      color: Colors.grey.shade50,
      child: Column(
        children: [
          // Header with search and add button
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
                        hintText: "Search suppliers...",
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
                ElevatedButton.icon(
                  onPressed: _showAddSupplierDialog,
                  icon: const Icon(Icons.add),
                  label: const Text("Add Supplier"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    minimumSize: const Size(0, 56),
                  ),
                ),
              ],
            ),
          ),
          
          // Error message
          if (_errorMessage != null)
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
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
            child: Container(
              margin: const EdgeInsets.all(16),
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _filteredSuppliers.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.business_outlined,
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
                      : Container(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                int crossAxisCount = 3;
                                if (constraints.maxWidth < 800) {
                                  crossAxisCount = 1;
                                } else if (constraints.maxWidth < 1200) {
                                  crossAxisCount = 2;
                                }
                                
                                return GridView.builder(
                                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: crossAxisCount,
                                    crossAxisSpacing: 16,
                                    mainAxisSpacing: 16,
                                    childAspectRatio: 1.3,
                                  ),
                                  itemCount: _filteredSuppliers.length,
                                  itemBuilder: (context, index) {
                                    final supplier = _filteredSuppliers[index];
                                    return Card(
                                      elevation: 4,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(16),
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              Colors.white,
                                              Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
                                            ],
                                          ),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(20),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              // Header with icon and actions
                                              Row(
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets.all(12),
                                                    decoration: BoxDecoration(
                                                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                    child: Icon(
                                                      Icons.business,
                                                      color: Theme.of(context).colorScheme.primary,
                                                      size: 24,
                                                    ),
                                                  ),
                                                  const Spacer(),
                                                  PopupMenuButton<String>(
                                                    onSelected: (value) {
                                                      if (value == 'edit') {
                                                        _showEditSupplierDialog(supplier);
                                                      } else if (value == 'delete') {
                                                        _deleteSupplier(supplier);
                                                      }
                                                    },
                                                    itemBuilder: (context) => [
                                                      PopupMenuItem(
                                                        value: 'edit',
                                                        child: Row(
                                                          children: [
                                                            Icon(Icons.edit, size: 18, color: Theme.of(context).colorScheme.primary),
                                                            const SizedBox(width: 8),
                                                            const Text('Edit'),
                                                          ],
                                                        ),
                                                      ),
                                                      PopupMenuItem(
                                                        value: 'delete',
                                                        child: Row(
                                                          children: [
                                                            const Icon(Icons.delete, size: 18, color: Color(0xFFE65100)),
                                                            const SizedBox(width: 8),
                                                            const Text('Delete'),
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
                                                        color: Colors.grey.shade600,
                                                        size: 20,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 16),
                                              
                                              // Supplier name
                                              Text(
                                                supplier.name,
                                                style: GoogleFonts.roboto(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.bold,
                                                  color: Theme.of(context).colorScheme.onSurface,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 12),
                                              
                                              // Contact info
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.contact_mail,
                                                    size: 16,
                                                    color: Colors.grey.shade600,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      supplier.contactInfo ?? "No contact info",
                                                      style: GoogleFonts.roboto(
                                                        fontSize: 14,
                                                        color: supplier.contactInfo != null
                                                            ? Colors.grey.shade700
                                                            : Colors.grey.shade500,
                                                        fontStyle: supplier.contactInfo == null 
                                                            ? FontStyle.italic 
                                                            : FontStyle.normal,
                                                      ),
                                                      maxLines: 2,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 12),
                                              
                                              // Created date
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.calendar_today,
                                                    size: 16,
                                                    color: Colors.grey.shade600,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    "Created ${supplier.createdAt.day}/${supplier.createdAt.month}/${supplier.createdAt.year}",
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
                                      ),
                                    );
                                  },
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
}

class CustomersTab extends StatefulWidget {
  const CustomersTab({super.key});

  @override
  State<CustomersTab> createState() => _CustomersTabState();
}

class _CustomersTabState extends State<CustomersTab> {
  final CustomerService _customerService = CustomerService();
  final DataPreloaderService _preloader = DataPreloaderService();
  final TextEditingController _searchController = TextEditingController();
  
  List<Customer> _customers = [];
  List<Customer> _filteredCustomers = [];
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadCustomers();
    _searchController.addListener(_filterCustomers);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadCustomers() async {
    final preloadedCustomers = _preloader.customers;
    
    if (preloadedCustomers != null) {
      setState(() {
        _customers = preloadedCustomers;
        _filteredCustomers = preloadedCustomers;
        _isLoading = false;
      });
      
      debugPrint('✅ Using preloaded customers data: ${_customers.length} customers');
      return;
    }
    
    debugPrint('⏳ Preloaded customers data not available, loading manually...');
    
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final customers = await _customerService.getAllCustomers();
      if (mounted) {
        setState(() {
          _customers = customers;
          _filteredCustomers = customers;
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

  void _filterCustomers() {
    final searchTerm = _searchController.text.toLowerCase();
    if (mounted) {
      setState(() {
        _filteredCustomers = _customers.where((customer) {
          return customer.name.toLowerCase().contains(searchTerm) ||
                 (customer.contactInfo?.toLowerCase().contains(searchTerm) ?? false);
        }).toList();
      });
    }
  }

  Future<void> _showAddCustomerDialog() async {
    await showDialog(
      context: context,
      builder: (dialogContext) => AddEditCustomerDialog(
        onSave: (name, contactInfo) async {
          try {
            final newCustomer = await _customerService.createCustomer(name, contactInfo);
            
            // Update cache with new customer
            _preloader.addCustomerToCache(newCustomer);
            
            // Refresh local state from updated cache
            setState(() {
              _customers = _preloader.customers ?? _customers;
              _filterCustomers();
            });
            
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Customer added successfully'),
                  backgroundColor: Theme.of(context).colorScheme.onSurface,
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error adding customer: $e')),
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _showEditCustomerDialog(Customer customer) async {
    await showDialog(
      context: context,
      builder: (dialogContext) => AddEditCustomerDialog(
        customer: customer,
        onSave: (name, contactInfo) async {
          try {
            final updatedCustomer = await _customerService.updateCustomer(customer.id, name, contactInfo);
            
            // Update cache with modified customer
            _preloader.updateCustomerInCache(updatedCustomer);
            
            // Refresh local state from updated cache
            setState(() {
              _customers = _preloader.customers ?? _customers;
              _filterCustomers();
            });
            
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: const Text('Customer updated successfully'),
                  backgroundColor: Theme.of(context).colorScheme.onSurface,
                ),
              );
            }
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error updating customer: $e')),
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _deleteCustomer(Customer customer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Customer'),
        content: Text('Are you sure you want to delete "${customer.name}"?'),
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
        await _customerService.deleteCustomer(customer.id);
        
        // Update cache - remove customer
        _preloader.removeCustomerFromCache(customer.id);
        
        // Refresh local state from updated cache
        setState(() {
          _customers = _preloader.customers ?? _customers;
          _filterCustomers();
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Customer deleted successfully'),
              backgroundColor: Theme.of(context).colorScheme.onSurface,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error deleting customer: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.grey.shade50,
      child: Column(
        children: [
          // Header with search and add button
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
                        hintText: "Search customers...",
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
                ElevatedButton.icon(
                  onPressed: _showAddCustomerDialog,
                  icon: const Icon(Icons.add),
                  label: const Text("Add Customer"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    minimumSize: const Size(0, 56),
                  ),
                ),
              ],
            ),
          ),
          
          // Error message
          if (_errorMessage != null)
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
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
                    onPressed: _loadCustomers,
                    icon: const Icon(Icons.refresh),
                    color: Colors.red.shade700,
                  ),
                ],
              ),
            ),

          // Content area
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(16),
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _filteredCustomers.isEmpty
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
                                    ? "No customers found matching your search"
                                    : "No customers yet",
                                style: GoogleFonts.roboto(
                                  fontSize: 18,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _searchController.text.isNotEmpty
                                    ? "Try adjusting your search terms"
                                    : "Add your first customer to get started",
                                style: GoogleFonts.roboto(
                                  fontSize: 14,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Container(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: LayoutBuilder(
                              builder: (context, constraints) {
                                int crossAxisCount = 3;
                                if (constraints.maxWidth < 800) {
                                  crossAxisCount = 1;
                                } else if (constraints.maxWidth < 1200) {
                                  crossAxisCount = 2;
                                }
                                
                                return GridView.builder(
                                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: crossAxisCount,
                                    crossAxisSpacing: 16,
                                    mainAxisSpacing: 16,
                                    childAspectRatio: 1.3,
                                  ),
                                  itemCount: _filteredCustomers.length,
                                  itemBuilder: (context, index) {
                                    final customer = _filteredCustomers[index];
                                    return Card(
                                      elevation: 4,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Container(
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(16),
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: [
                                              Colors.white,
                                              Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
                                            ],
                                          ),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(20),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              // Header with icon and actions
                                              Row(
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets.all(12),
                                                    decoration: BoxDecoration(
                                                      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                    child: Icon(
                                                      Icons.person,
                                                      color: Theme.of(context).colorScheme.primary,
                                                      size: 24,
                                                    ),
                                                  ),
                                                  const Spacer(),
                                                  PopupMenuButton<String>(
                                                    onSelected: (value) {
                                                      if (value == 'edit') {
                                                        _showEditCustomerDialog(customer);
                                                      } else if (value == 'delete') {
                                                        _deleteCustomer(customer);
                                                      }
                                                    },
                                                    itemBuilder: (context) => [
                                                      PopupMenuItem(
                                                        value: 'edit',
                                                        child: Row(
                                                          children: [
                                                            Icon(Icons.edit, size: 18, color: Theme.of(context).colorScheme.primary),
                                                            const SizedBox(width: 8),
                                                            const Text('Edit'),
                                                          ],
                                                        ),
                                                      ),
                                                      PopupMenuItem(
                                                        value: 'delete',
                                                        child: Row(
                                                          children: [
                                                            const Icon(Icons.delete, size: 18, color: Color(0xFFE65100)),
                                                            const SizedBox(width: 8),
                                                            const Text('Delete'),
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
                                                        color: Colors.grey.shade600,
                                                        size: 20,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 16),
                                              
                                              // Customer name
                                              Text(
                                                customer.name,
                                                style: GoogleFonts.roboto(
                                                  fontSize: 18,
                                                  fontWeight: FontWeight.bold,
                                                  color: Theme.of(context).colorScheme.onSurface,
                                                ),
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                              const SizedBox(height: 12),
                                              
                                              // Contact info
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.contact_mail,
                                                    size: 16,
                                                    color: Colors.grey.shade600,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      customer.contactInfo ?? "No contact info",
                                                      style: GoogleFonts.roboto(
                                                        fontSize: 14,
                                                        color: customer.contactInfo != null
                                                            ? Colors.grey.shade700
                                                            : Colors.grey.shade500,
                                                        fontStyle: customer.contactInfo == null 
                                                            ? FontStyle.italic 
                                                            : FontStyle.normal,
                                                      ),
                                                      maxLines: 2,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 12),
                                              
                                              // Created date
                                              Row(
                                                children: [
                                                  Icon(
                                                    Icons.calendar_today,
                                                    size: 16,
                                                    color: Colors.grey.shade600,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    "Created ${customer.createdAt.day}/${customer.createdAt.month}/${customer.createdAt.year}",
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
                                      ),
                                    );
                                  },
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

class AddEditCustomerDialog extends StatefulWidget {
  final Customer? customer;
  final Function(String name, String? contactInfo) onSave;

  const AddEditCustomerDialog({
    super.key,
    this.customer,
    required this.onSave,
  });

  @override
  State<AddEditCustomerDialog> createState() => _AddEditCustomerDialogState();
}

class _AddEditCustomerDialogState extends State<AddEditCustomerDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _contactController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.customer?.name ?? '');
    _contactController = TextEditingController(text: widget.customer?.contactInfo ?? '');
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
      title: Text(widget.customer == null ? 'Add Customer' : 'Edit Customer'),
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
                  widget.customer == null ? 'Add' : 'Save',
                ),
        ),
      ],
    );
  }
}