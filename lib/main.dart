/// Bolt Inventory Desktop Application
/// A professional desktop inventory management system built with Flutter
/// 
/// Features:
/// - Real-time inventory tracking
/// - Supplier management
/// - Low stock notifications
/// - Efficient data preloading and caching
/// - Modern Material Design 3 interface
library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:io';
import 'package:window_size/window_size.dart';
import 'config/supabase_config.dart';
import 'services/data_preloader_service.dart';
import 'pages/suppliers_page_with_crud.dart';
import 'pages/notifications_page.dart';
import 'pages/inventory_page_with_crud.dart';

/// Application entry point with comprehensive initialization
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    // Initialize Supabase connection
    await SupabaseConfig.initialize();
    debugPrint('✅ Supabase initialized successfully');
    
    // Configure desktop window properties
    _configureDesktopWindow();
    
    // Start background data preloading (non-blocking)
    _initializeDataPreloading();
    
  } catch (e) {
    debugPrint('❌ Initialization error: $e');
    // Continue app startup even if some initialization fails
  }
  
  runApp(const BoltDesktopApp());
}

/// Configure desktop window size and properties
void _configureDesktopWindow() {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    setWindowMinSize(const Size(1200, 800));
    debugPrint('🖥️ Desktop window configured');
  }
}

/// Initialize background data preloading with error handling
void _initializeDataPreloading() {
  DataPreloaderService().preloadAllData().then((success) {
    debugPrint(success 
        ? '🚀 Background data preloading completed successfully'
        : '⚠️ Background data preloading completed with warnings');
  }).catchError((error) {
    debugPrint('❌ Data preload error: $error');
    // Error is logged but doesn't prevent app startup
  });
}

/// Main application widget with professional theming
class BoltDesktopApp extends StatelessWidget {
  const BoltDesktopApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Bolt Inventory Desktop',
      theme: _buildAppTheme(),
      home: const DesktopLoginScreen(),
    );
  }

  /// Build comprehensive app theme with Material Design 3
  ThemeData _buildAppTheme() {
    return ThemeData(
      scaffoldBackgroundColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF4DB6AC), // Professional teal
        secondary: Color(0xFFFFA726), // Accent orange
        surface: Colors.white,
        onPrimary: Colors.white,
        onSurface: Color(0xFF0D47A1), // Dark blue for text
        outline: Color(0xFFE0E0E0), // Light grey for borders
      ),
      cardTheme: _buildCardTheme(),
      inputDecorationTheme: _buildInputTheme(),
      textTheme: _buildTextTheme(),
      elevatedButtonTheme: _buildButtonTheme(),
    );
  }

  /// Card theme configuration
  CardThemeData _buildCardTheme() {
    return const CardThemeData(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      color: Colors.white,
    );
  }

  /// Input decoration theme
  InputDecorationTheme _buildInputTheme() {
    return InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE0E0E0)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF4DB6AC), width: 2),
      ),
    );
  }

  /// Text theme using Google Fonts
  TextTheme _buildTextTheme() {
    return GoogleFonts.robotoTextTheme().copyWith(
      titleLarge: GoogleFonts.roboto(
        color: const Color(0xFF0D47A1),
        fontWeight: FontWeight.bold,
      ),
      bodyMedium: GoogleFonts.roboto(
        color: Colors.black87,
      ),
    );
  }

  /// Elevated button theme
  ElevatedButtonThemeData _buildButtonTheme() {
    return ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      ),
    );
  }
}

/// Professional desktop login screen with validation
class DesktopLoginScreen extends StatefulWidget {
  const DesktopLoginScreen({super.key});

  @override
  State<DesktopLoginScreen> createState() => _DesktopLoginScreenState();
}

class _DesktopLoginScreenState extends State<DesktopLoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _userController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  /// Handle login with validation
  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() => _isLoading = true);
    
    try {
      // Simulate authentication delay
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const BoltDesktopHome()),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Login failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 16,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              const SizedBox(height: 24),
              Text(
                "Bolt Inventory Desktop",
                style: GoogleFonts.oswald(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 32),
              TextFormField(
                controller: _userController,
                decoration: InputDecoration(
                  labelText: "Username",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  prefixIcon: const Icon(Icons.person),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Username is required';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: "Password",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  prefixIcon: const Icon(Icons.lock),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Password is required';
                  }
                  return null;
                },
                onFieldSubmitted: (_) => _handleLogin(),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text("Login"),
                ),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }
}

// Desktop Home with Sidebar Navigation
class BoltDesktopHome extends StatefulWidget {
  const BoltDesktopHome({super.key});

  @override
  State<BoltDesktopHome> createState() => _BoltDesktopHomeState();
}

class _BoltDesktopHomeState extends State<BoltDesktopHome> {
  int _selectedIndex = 0; // Start with Home (index 0)

  final List<Widget> _pages = const [
    DesktopHomePage(),
    NotificationsPage(),
    InventoryPageWithCrud(),
    DesktopShipmentsPage(),
    SuppliersPageWithCrud(),
    DesktopReportsPage(),
    DesktopSettingsPage(),
  ];

  void _onItemTapped(int index) {
    try {
      setState(() {
        _selectedIndex = index;
      });
    } catch (e) {
      debugPrint('Navigation error: $e');
      // Fallback to home page
      setState(() {
        _selectedIndex = 0;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          // Responsive Sidebar with proper constraints
          LayoutBuilder(
            builder: (context, constraints) {
              // Make sidebar responsive based on screen width
              double sidebarWidth = constraints.maxWidth < 1000 ? 200 : 220;
              return Container(
                width: sidebarWidth,
                color: Theme.of(context).colorScheme.primary,
                child: Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        children: [
                          SidebarItem(
                            icon: Icons.home,
                            label: "Home",
                            selected: _selectedIndex == 0,
                            onTap: () => _onItemTapped(0),
                          ),
                          SidebarItem(
                            icon: Icons.notifications,
                            label: "Notifications",
                            selected: _selectedIndex == 1,
                            onTap: () => _onItemTapped(1),
                          ),
                          SidebarItem(
                            icon: Icons.inventory,
                            label: "Stock Overview",
                            selected: _selectedIndex == 2,
                            onTap: () => _onItemTapped(2),
                          ),
                          SidebarItem(
                            icon: Icons.local_shipping,
                            label: "Shipments",
                            selected: _selectedIndex == 3,
                            onTap: () => _onItemTapped(3),
                          ),
                          SidebarItem(
                            icon: Icons.people,
                            label: "Suppliers",
                            selected: _selectedIndex == 4,
                            onTap: () => _onItemTapped(4),
                          ),
                          SidebarItem(
                            icon: Icons.bar_chart,
                            label: "Reports",
                            selected: _selectedIndex == 5,
                            onTap: () => _onItemTapped(5),
                          ),
                          SidebarItem(
                            icon: Icons.settings,
                            label: "Settings",
                            selected: _selectedIndex == 6,
                            onTap: () => _onItemTapped(6),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          Expanded(
            child: Builder(
              builder: (context) {
                try {
                  return _pages[_selectedIndex];
                } catch (e) {
                  debugPrint('Page loading error: $e');
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 64,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Error loading page',
                          style: GoogleFonts.roboto(
                            fontSize: 18,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Please try again or contact support',
                          style: GoogleFonts.roboto(
                            fontSize: 14,
                            color: Colors.grey.shade500,
                          ),
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () {
                            setState(() {
                              _selectedIndex = 0; // Go back to home
                            });
                          },
                          child: const Text('Go to Home'),
                        ),
                      ],
                    ),
                  );
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

// Sidebar Item Widget
class SidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const SidebarItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected 
          ? Colors.white.withValues(alpha: 0.15)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          child: Row(
            children: [
              Icon(
                icon,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.roboto(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: selected ? FontWeight.bold : FontWeight.normal,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Desktop Home Page
class DesktopHomePage extends StatelessWidget {
  const DesktopHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        children: [
          // Hero Section with Logo and Welcome
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 40),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white,
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.05),
                ],
              ),
            ),
            child: Column(
              children: [
                // Logo
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.2),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset(
                      'assets/Logo.png',
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Icon(
                            Icons.inventory_2,
                            size: 60,
                            color: Colors.white,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  "Welcome to Bolt Inventory",
                  style: GoogleFonts.roboto(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  "Streamline your inventory management with powerful tools and real-time insights",
                  style: GoogleFonts.roboto(
                    fontSize: 18,
                    color: Colors.grey.shade600,
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          
          // Quick Stats Cards with Real Data
          Padding(
            padding: const EdgeInsets.all(40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Quick Overview",
                  style: GoogleFonts.roboto(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 24),
                
                // Real-time stats using preloader
                ListenableBuilder(
                  listenable: DataPreloaderService(),
                  builder: (context, child) {
                    final preloader = DataPreloaderService();
                    final inventory = preloader.inventoryItems ?? [];
                    final suppliers = preloader.suppliers ?? [];
                    final lowStock = preloader.lowStockItems ?? [];
                    final isLoading = preloader.isLoadingAny;
                    
                    return Row(
                      children: [
                        Expanded(
                          child: ModernStatsCard(
                            title: "Total Items",
                            value: isLoading ? "..." : "${inventory.length}",
                            icon: Icons.inventory_2,
                            color: Theme.of(context).colorScheme.primary,
                            trend: isLoading ? "Loading..." : "+${inventory.where((i) => i.createdAt.isAfter(DateTime.now().subtract(const Duration(days: 30)))).length} this month",
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: ModernStatsCard(
                            title: "Low Stock",
                            value: isLoading ? "..." : "${lowStock.length}",
                            icon: Icons.warning_amber,
                            color: Theme.of(context).colorScheme.secondary,
                            trend: lowStock.isEmpty ? "All good!" : "Needs attention",
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: ModernStatsCard(
                            title: "Suppliers",
                            value: isLoading ? "..." : "${suppliers.length}",
                            icon: Icons.people,
                            color: const Color(0xFF66BB6A),
                            trend: isLoading ? "Loading..." : "+${suppliers.where((s) => s.createdAt.isAfter(DateTime.now().subtract(const Duration(days: 30)))).length} new",
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: ModernStatsCard(
                            title: "Total Value",
                            value: isLoading ? "..." : "\$${inventory.fold(0, (sum, item) => sum + (item.quantity * 10)).toStringAsFixed(0)}", // Estimated value
                            icon: Icons.attach_money,
                            color: const Color(0xFF42A5F5),
                            trend: "Estimated",
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 40),
                
                // Quick Actions
                Text(
                  "Quick Actions",
                  style: GoogleFonts.roboto(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: ModernActionCard(
                        title: "Add New Item",
                        description: "Quickly add inventory items to your stock",
                        icon: Icons.add_box,
                        color: Theme.of(context).colorScheme.primary,
                        onTap: () {
                          // Navigate to inventory page and trigger add dialog
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                              builder: (context) => const BoltDesktopHome(),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: ModernActionCard(
                        title: "Generate Report",
                        description: "Create detailed inventory reports",
                        icon: Icons.assessment,
                        color: const Color(0xFF66BB6A),
                        onTap: () {
                          // Generate reports functionality - show placeholder dialog
                          showDialog(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Generate Report'),
                              content: const Text('Advanced reporting features will be available in a future update.'),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: const Text('OK'),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Modern Stats Card Widget
class ModernStatsCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String trend;

  const ModernStatsCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.trend,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: color.withValues(alpha: 0.1),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const Spacer(),
              Icon(
                Icons.trending_up,
                color: Colors.green.shade600,
                size: 16,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            value,
            style: GoogleFonts.roboto(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: GoogleFonts.roboto(
              fontSize: 14,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            trend,
            style: GoogleFonts.roboto(
              fontSize: 12,
              color: Colors.green.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

// Modern Action Card Widget
class ModernActionCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const ModernActionCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
          border: Border.all(
            color: Colors.grey.shade200,
            width: 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 32),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: GoogleFonts.roboto(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              description,
              style: GoogleFonts.roboto(
                fontSize: 14,
                color: Colors.grey.shade600,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Text(
                  "Get Started",
                  style: GoogleFonts.roboto(
                    fontSize: 14,
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_forward,
                  color: color,
                  size: 16,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Home Card Widget
class HomeCard extends StatelessWidget {
  final String title;
  final IconData icon;

  const HomeCard({
    super.key,
    required this.title,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        width: 180,
        height: 120,
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 40, color: Theme.of(context).colorScheme.secondary),
            const SizedBox(height: 16),
            Text(
              title,
              style: GoogleFonts.roboto(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Shipments Page
class DesktopShipmentsPage extends StatelessWidget {
  const DesktopShipmentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Shipments", style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 24),
          Expanded(
            child: Container(
              color: Colors.grey[100],
              child: Center(
                child: Text(
                  "Shipments content goes here",
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Stock Overview Page
class DesktopStockOverviewPage extends StatelessWidget {
  const DesktopStockOverviewPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    hintText: "Search stock...",
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              ElevatedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.filter_list, color: Colors.white),
                label: const Text("Filter", style: TextStyle(color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          Expanded(
            child: Container(
              color: Colors.grey[100],
              child: Center(
                child: Text(
                  "Stock items table goes here",
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Suppliers Page
class DesktopSuppliersPage extends StatelessWidget {
  const DesktopSuppliersPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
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
                onPressed: () {},
                icon: const Icon(Icons.add, color: Colors.white),
                label: const Text("Add Supplier", style: TextStyle(color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),
          Expanded(
            child: Container(
              color: Colors.grey[100],
              child: Center(
                child: Text(
                  "Suppliers table goes here",
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Reports Page
class DesktopReportsPage extends StatelessWidget {
  const DesktopReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Reports", style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 24),
          Expanded(
            child: Container(
              color: Colors.grey[100],
              child: Center(
                child: Text(
                  "Reports content goes here",
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              ElevatedButton(
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text("Export"),
              ),
              const SizedBox(width: 16),
              ElevatedButton(
                onPressed: () {},
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text("Print"),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// Settings Page
class DesktopSettingsPage extends StatelessWidget {
  const DesktopSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Row(
        children: [
          Expanded(
            child: Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Account Info",
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: const Text("John Doe"),
                      subtitle: const Text("john.doe@email.com"),
                      trailing: IconButton(
                        onPressed: () {},
                        icon: const Icon(Icons.edit),
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.lock),
                      title: const Text("Change Password"),
                      onTap: () {},
                    ),
                    ListTile(
                      leading: const Icon(Icons.logout),
                      title: const Text("Logout"),
                      onTap: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 32),
          Expanded(
            child: Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "General Settings",
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    const SettingSwitch(title: "Enable Notifications"),
                    const SettingSwitch(title: "Location Access"),
                    const SettingSwitch(title: "Auto Sync Data"),
                    const SettingSwitch(title: "Use Biometrics"),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// Setting Switch Widget
class SettingSwitch extends StatefulWidget {
  final String title;

  const SettingSwitch({super.key, required this.title});

  @override
  State<SettingSwitch> createState() => _SettingSwitchState();
}

class _SettingSwitchState extends State<SettingSwitch> {
  bool value = false;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: Text(widget.title),
      value: value,
      onChanged: (val) => setState(() => value = val),
    );
  }
}
