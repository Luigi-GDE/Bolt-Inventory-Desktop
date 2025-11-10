import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:excel/excel.dart' as excel_lib;
import 'package:file_picker/file_picker.dart';
import 'dart:io';
import '../services/shipment_service.dart';
import '../services/inventory_service.dart';
import '../models/shipment.dart';
import '../models/inventory_item.dart';

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  final ShipmentService _shipmentService = ShipmentService();
  final InventoryService _inventoryService = InventoryService();
  
  List<Shipment> _shipments = [];
  List<InventoryItem> _inventoryItems = [];
  bool _isLoading = true;
  
  // Essential metrics
  List<FlSpot> _shipmentTrendData = [];
  Map<String, int> _shipmentStatusCounts = {};
  List<InventoryItem> _lowStockItems = [];
  List<Map<String, dynamic>> _topShippedItems = [];
  
  @override
  void initState() {
    super.initState();
    _loadData();
  }
  
  Future<void> _loadData() async {
    try {
      setState(() => _isLoading = true);
      
      final results = await Future.wait([
        _shipmentService.getAllShipments(),
        _inventoryService.getAllInventoryItems(),
      ]);
      
      _shipments = results[0] as List<Shipment>;
      _inventoryItems = results[1] as List<InventoryItem>;
      
      _generateEssentialMetrics();
      
      setState(() => _isLoading = false);
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading data: $e')),
        );
      }
    }
  }
  
  void _generateEssentialMetrics() {
    // 1. Shipment trend (last 14 days for better visibility)
    final now = DateTime.now();
    final twoWeeksAgo = now.subtract(const Duration(days: 14));
    
    Map<int, int> dailyCounts = {};
    
    for (var shipment in _shipments) {
      if (shipment.createdAt.isAfter(twoWeeksAgo)) {
        final daysDifference = now.difference(shipment.createdAt).inDays;
        final day = 14 - daysDifference;
        if (day >= 0 && day <= 14) {
          dailyCounts[day] = (dailyCounts[day] ?? 0) + 1;
        }
      }
    }
    
    _shipmentTrendData = [];
    for (int i = 0; i <= 14; i++) {
      _shipmentTrendData.add(FlSpot(i.toDouble(), (dailyCounts[i] ?? 0).toDouble()));
    }
    
    // 2. Current shipment status distribution
    _shipmentStatusCounts = {};
    for (var shipment in _shipments) {
      final status = shipment.status;
      _shipmentStatusCounts[status] = (_shipmentStatusCounts[status] ?? 0) + 1;
    }
    
    // 3. Low stock items (critical for operations)
    _lowStockItems = _inventoryItems
        .where((item) => item.quantity <= item.lowStockThreshold)
        .toList()
      ..sort((a, b) => a.quantity.compareTo(b.quantity));
    
    // 4. Load most shipped items (will be loaded separately)
    _loadMostShippedItems();
  }

  Future<void> _loadMostShippedItems() async {
    try {
      final mostShippedItems = await _shipmentService.getMostShippedItems(limit: 3);
      if (mounted) {
        setState(() {
          _topShippedItems = mostShippedItems;
        });
      }
    } catch (e) {
      debugPrint('Error loading most shipped items: $e');
      if (mounted) {
        setState(() {
          _topShippedItems = [];
        });
      }
    }
  }

  Future<void> _exportToExcel() async {
    try {
      // Check if data is loaded
      if (_isLoading) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please wait for data to load before exporting'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      // Debug: Check if we have data
      debugPrint('Exporting data - Shipments: ${_shipments.length}, Inventory: ${_inventoryItems.length}, Low Stock: ${_lowStockItems.length}');

      // Show file save dialog
      String? outputFile = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Report',
        fileName: 'report.xlsx',
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
      );

      if (outputFile == null) {
        return;
      }

      // Create Excel workbook
      var excel = excel_lib.Excel.createExcel();
      
      // Create Summary Sheet
      var summarySheet = excel['Summary'];
      
      // Add title and timestamp
      summarySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value = excel_lib.TextCellValue('Bolt Inventory Management Report');
      summarySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1)).value = excel_lib.TextCellValue('Generated: ${DateTime.now().toString().substring(0, 19)}');
      summarySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 2)).value = excel_lib.TextCellValue('');
      
      // Add key metrics
      summarySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 3)).value = excel_lib.TextCellValue('SUMMARY METRICS');
      summarySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 4)).value = excel_lib.TextCellValue('Total Shipments:');
      summarySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 4)).value = excel_lib.IntCellValue(_shipments.length);
      
      summarySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 5)).value = excel_lib.TextCellValue('Total Inventory Items:');
      summarySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 5)).value = excel_lib.IntCellValue(_inventoryItems.length);
      
      summarySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 6)).value = excel_lib.TextCellValue('Low Stock Items:');
      summarySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 6)).value = excel_lib.IntCellValue(_lowStockItems.length);

      // Create Shipments Sheet
      if (_shipments.isNotEmpty) {
        var shipmentsSheet = excel['Shipments Data'];
        
        // Headers
        shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value = excel_lib.TextCellValue('Item Name');
        shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 0)).value = excel_lib.TextCellValue('Type');
        shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 0)).value = excel_lib.TextCellValue('Status');
        shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: 0)).value = excel_lib.TextCellValue('Quantity');
        shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: 0)).value = excel_lib.TextCellValue('Supplier/Customer');
        shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: 0)).value = excel_lib.TextCellValue('Created Date');
        shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: 0)).value = excel_lib.TextCellValue('Shipment Date');
        
        // Add shipment data
        for (int i = 0; i < _shipments.length; i++) {
          final shipment = _shipments[i];
          final row = i + 1;
          
          shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value = excel_lib.TextCellValue(shipment.itemName ?? 'Unknown Item');
          shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value = excel_lib.TextCellValue(shipment.type.toUpperCase());
          shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value = excel_lib.TextCellValue(shipment.status.toUpperCase());
          shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value = excel_lib.IntCellValue(shipment.quantity);
          
          String partnerName = shipment.type == 'incoming' 
              ? (shipment.supplierName ?? 'Unknown Supplier')
              : (shipment.customerName ?? 'Unknown Customer');
          shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row)).value = excel_lib.TextCellValue(partnerName);
          
          shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row)).value = excel_lib.TextCellValue(shipment.createdAt.toString().substring(0, 10));
          shipmentsSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: row)).value = excel_lib.TextCellValue(shipment.shipmentDate.toString().substring(0, 10));
        }
      }

      // Create Inventory Sheet
      if (_inventoryItems.isNotEmpty) {
        var inventorySheet = excel['Inventory Data'];
        
        // Headers
        inventorySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value = excel_lib.TextCellValue('Item Name');
        inventorySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 0)).value = excel_lib.TextCellValue('Inventory Number');
        inventorySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 0)).value = excel_lib.TextCellValue('Current Stock');
        inventorySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: 0)).value = excel_lib.TextCellValue('Low Stock Threshold');
        inventorySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: 0)).value = excel_lib.TextCellValue('Location');
        inventorySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: 0)).value = excel_lib.TextCellValue('Stock Status');
        
        // Add inventory data
        for (int i = 0; i < _inventoryItems.length; i++) {
          final item = _inventoryItems[i];
          final row = i + 1;
          
          inventorySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value = excel_lib.TextCellValue(item.itemName);
          inventorySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value = excel_lib.TextCellValue(item.inventoryNumber);
          inventorySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value = excel_lib.IntCellValue(item.quantity);
          inventorySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value = excel_lib.IntCellValue(item.lowStockThreshold);
          inventorySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row)).value = excel_lib.TextCellValue(item.locationName ?? 'No Location');
          
          String status = item.quantity <= item.lowStockThreshold ? 'LOW STOCK' : 'OK';
          inventorySheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: row)).value = excel_lib.TextCellValue(status);
        }
      }

      // Create Low Stock Sheet if there are low stock items
      if (_lowStockItems.isNotEmpty) {
        var lowStockSheet = excel['Low Stock Alert'];
        
        lowStockSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).value = excel_lib.TextCellValue('Item Name');
        lowStockSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 0)).value = excel_lib.TextCellValue('Current Stock');
        lowStockSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 0)).value = excel_lib.TextCellValue('Threshold');
        lowStockSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: 0)).value = excel_lib.TextCellValue('Location');
        lowStockSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: 0)).value = excel_lib.TextCellValue('Priority');
        
        for (int i = 0; i < _lowStockItems.length; i++) {
          final item = _lowStockItems[i];
          final row = i + 1;
          
          lowStockSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).value = excel_lib.TextCellValue(item.itemName);
          lowStockSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).value = excel_lib.IntCellValue(item.quantity);
          lowStockSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: row)).value = excel_lib.IntCellValue(item.lowStockThreshold);
          lowStockSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: row)).value = excel_lib.TextCellValue(item.locationName ?? 'Unknown');
          
          String priority = item.quantity == 0 ? 'CRITICAL' : 
                           item.quantity <= 5 ? 'HIGH' : 'MEDIUM';
          lowStockSheet.cell(excel_lib.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: row)).value = excel_lib.TextCellValue(priority);
        }
      }

      // Remove the default sheet if it still exists
      if (excel.sheets.containsKey('Sheet1')) {
        excel.delete('Sheet1');
      }

      // Save the file
      List<int>? fileBytes = excel.save();
      
      if (fileBytes != null) {
        final file = File(outputFile);
        await file.writeAsBytes(fileBytes);
        
        debugPrint('Excel file saved with ${fileBytes.length} bytes');
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Report exported successfully!\nShipments: ${_shipments.length}, Inventory: ${_inventoryItems.length}'),
              backgroundColor: Theme.of(context).colorScheme.onSurface,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } else {
        throw Exception('Failed to generate Excel file bytes');
      }
      
    } catch (e) {
      debugPrint('Export error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export failed: $e'),
            backgroundColor: Color(0xFFFFA726),
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      body: Column(
        children: [
          // Header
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
                Text(
                  'Operations Dashboard',
                  style: GoogleFonts.roboto(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey.shade800,
                  ),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: _exportToExcel,
                  icon: const Icon(Icons.download),
                  label: const Text('Export to Excel'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton.icon(
                  onPressed: _loadData,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  ),
                ),
              ],
            ),
          ),

          // Content
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : Padding(
                    padding: const EdgeInsets.all(24),
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Critical Metrics
                          Row(
                            children: [
                              Expanded(child: _buildMetricCard('Active Shipments', _getActiveShipmentsCount().toString(), Icons.local_shipping, Colors.blue)),
                              const SizedBox(width: 16),
                              Expanded(child: _buildMetricCard('Low Stock Items', _lowStockItems.length.toString(), Icons.warning, Color(0xFFFFA726))),
                              const SizedBox(width: 16),
                              Expanded(child: _buildMetricCard('Total Inventory', _inventoryItems.length.toString(), Icons.inventory, Color(0xFF4DB6AC))),
                              const SizedBox(width: 16),
                              Expanded(child: _buildMetricCard('Pending Actions', _getPendingActionsCount().toString(), Icons.pending_actions, Colors.orange)),
                            ],
                          ),
                          
                          const SizedBox(height: 32),
                          
                          // Main Analytics
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Shipment Activity (Last 2 Weeks)
                              Expanded(
                                flex: 2,
                                child: _buildShipmentTrendChart(),
                              ),
                              const SizedBox(width: 16),
                              
                              // Current Status Overview
                              Expanded(
                                child: _buildStatusOverview(),
                              ),
                            ],
                          ),
                          
                          const SizedBox(height: 32),
                          
                          // Action Items
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _buildLowStockAlert()),
                              const SizedBox(width: 16),
                              Expanded(child: _buildTopMovingItems()),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
  
  // Helper methods
  int _getActiveShipmentsCount() {
    return _shipments.where((s) => s.status != 'delivered' && s.status != 'complete' && s.status != 'cancelled').length;
  }
  
  int _getPendingActionsCount() {
    return (_shipmentStatusCounts['pending'] ?? 0) + _lowStockItems.length;
  }
  
  double _getMaxShipmentCount() {
    if (_shipmentTrendData.isEmpty) return 10;
    final maxY = _shipmentTrendData.map((spot) => spot.y).reduce((a, b) => a > b ? a : b);
    return (maxY + 2).ceilToDouble();
  }
  
  Widget _buildMetricCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 24),
              const Spacer(),
              Text(
                value,
                style: GoogleFonts.roboto(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: GoogleFonts.roboto(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildShipmentTrendChart() {
    return Container(
      height: 300,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Shipment Activity (Last 2 Weeks)',
            style: GoogleFonts.roboto(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: LineChart(
              LineChartData(
                gridData: FlGridData(show: true, drawVerticalLine: false),
                titlesData: FlTitlesData(
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 3,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          '${14 - value.toInt()}d',
                          style: GoogleFonts.roboto(
                            fontSize: 10,
                            color: Colors.grey.shade600,
                          ),
                        );
                      },
                    ),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 35,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          value.toInt().toString(),
                          style: GoogleFonts.roboto(
                            fontSize: 10,
                            color: Colors.grey.shade600,
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                lineBarsData: [
                  LineChartBarData(
                    spots: _shipmentTrendData,
                    isCurved: true,
                    color: Colors.blue,
                    barWidth: 3,
                    isStrokeCapRound: true,
                    dotData: const FlDotData(show: false),
                    belowBarData: BarAreaData(
                      show: true,
                      color: Colors.blue.withValues(alpha: 0.1),
                    ),
                  ),
                ],
                minX: 0,
                maxX: 14,
                minY: 0,
                maxY: _getMaxShipmentCount(),
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildStatusOverview() {
    return Container(
      height: 300,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Current Status',
            style: GoogleFonts.roboto(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade800,
            ),
          ),
          const SizedBox(height: 16),
          Expanded(
            child: ListView(
              children: _shipmentStatusCounts.entries.map((entry) {
                final color = _getStatusColor(entry.key);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _getStatusLabel(entry.key),
                          style: GoogleFonts.roboto(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Text(
                        entry.value.toString(),
                        style: GoogleFonts.roboto(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildLowStockAlert() {
    return Container(
      height: 300,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Color(0xFFFFA726).withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.warning, color: Color(0xFFFFA726), size: 20),
              const SizedBox(width: 8),
              Text(
                'Low Stock Alert',
                style: GoogleFonts.roboto(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _lowStockItems.isEmpty
                ? Center(
                    child: Text(
                      'All items well stocked',
                      style: GoogleFonts.roboto(
                        color: Color(0xFF4DB6AC),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  )
                : ListView.builder(
                    itemCount: _lowStockItems.length,
                    itemBuilder: (context, index) {
                      final item = _lowStockItems[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: item.quantity <= 5 ? Color(0xFFFFA726) : Colors.orange,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                item.itemName,
                                style: GoogleFonts.roboto(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${item.quantity}',
                              style: GoogleFonts.roboto(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: item.quantity <= 5 ? Color(0xFFFFA726) : Colors.orange,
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
  
  Widget _buildTopMovingItems() {
    return Container(
      height: 300,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Color(0xFF4DB6AC).withValues(alpha: 0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.trending_up,
                color: Color(0xFF4DB6AC),
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'Top 3 Most Shipped Items',
                style: GoogleFonts.roboto(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: _topShippedItems.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.inventory_2_outlined,
                          color: Colors.grey.shade400,
                          size: 32,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No shipment data available',
                          style: GoogleFonts.roboto(
                            color: Colors.grey.shade600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  )
                : Column(
                    children: _topShippedItems.asMap().entries.map((entry) {
                      final index = entry.key;
                      final item = entry.value;
                      final String itemName = item['item_name'] ?? 'Unknown Item';
                      final String inventoryNumber = item['inventory_number'] ?? 'N/A';
                      final int totalShipped = item['total_shipped'] ?? 0;
                      
                      return Container(
                        margin: EdgeInsets.only(bottom: index < _topShippedItems.length - 1 ? 12 : 0),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: _getRankColor(index),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Center(
                                child: Text(
                                  '${index + 1}',
                                  style: GoogleFonts.roboto(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    itemName,
                                    style: GoogleFonts.roboto(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey.shade800,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Inv #: $inventoryNumber',
                                    style: GoogleFonts.roboto(
                                      fontSize: 11,
                                      color: Colors.grey.shade600,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '$totalShipped units',
                              style: GoogleFonts.roboto(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF4DB6AC),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
        ],
      ),
    );
  }

  Color _getRankColor(int index) {
    switch (index) {
      case 0:
        return const Color(0xFFFFD700); // Gold
      case 1:
        return const Color(0xFFC0C0C0); // Silver
      case 2:
        return const Color(0xFFCD7F32); // Bronze
      default:
        return Color(0xFF4DB6AC);
    }
  }
  
  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending':
        return Colors.orange;
      case 'preparing':
        return Colors.amber;
      case 'in_transit':
        return Colors.blue;
      case 'arrived':
        return Colors.teal;
      case 'processing':
        return Colors.indigo;
      case 'delivered':
        return Color(0xFF4DB6AC);
      case 'complete':
        return Color(0xFF4DB6AC);
      case 'cancelled':
        return Color(0xFFFFA726);
      default:
        return Colors.grey;
    }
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
}
