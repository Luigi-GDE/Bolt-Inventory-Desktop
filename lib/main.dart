library;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'dart:io';
import 'package:window_size/window_size.dart';
import 'config/supabase_config.dart';
import 'pages/home_page.dart';
import 'pages/notifications_page.dart';
import 'pages/inventory_page.dart';
import 'pages/shipments_page.dart';
import 'pages/contacts_page.dart';
import 'pages/reports_page.dart';
import 'pages/settings_page.dart';

// Global key to allow other widgets to change the selected page on the main shell
// Use a non-private generic State key to avoid exposing private types in public API.
final GlobalKey<State> boltDesktopHomeKey = GlobalKey<State>();

// Global key for the inventory page to trigger dialogs
final GlobalKey<State> inventoryPageKey = GlobalKey<State>();

// Global key for the shipments page to trigger dialogs and navigation
final GlobalKey<State> shipmentsPageKey = GlobalKey<State>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    await SupabaseConfig.initialize();
    debugPrint('✅ Supabase initialized successfully');
    
    _configureDesktopWindow();
    
  } catch (e) {
    debugPrint('❌ Initialization error: $e');
  }
  
  runApp(const BoltDesktopApp());
}

void _configureDesktopWindow() {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    setWindowMinSize(const Size(1200, 800));
    debugPrint('🖥️ Desktop window configured');
  }
}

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

  ThemeData _buildAppTheme() {
    return ThemeData(
      scaffoldBackgroundColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF4DB6AC),
        secondary: Color(0xFFFFA726),
        surface: Colors.white,
        onPrimary: Colors.white,
        onSurface: Color(0xFF0D47A1),
        outline: Color(0xFFE0E0E0),
      ),
      cardTheme: _buildCardTheme(),
      inputDecorationTheme: _buildInputTheme(),
      textTheme: _buildTextTheme(),
      elevatedButtonTheme: _buildButtonTheme(),
    );
  }

  CardThemeData _buildCardTheme() {
    return const CardThemeData(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      color: Colors.white,
    );
  }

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

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() => _isLoading = true);
    
    try {
      await Future.delayed(const Duration(milliseconds: 500));
      
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => BoltDesktopHome(key: boltDesktopHomeKey)),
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

class BoltDesktopHome extends StatefulWidget {
  const BoltDesktopHome({super.key});

  @override
  State<BoltDesktopHome> createState() => _BoltDesktopHomeState();
}

class _BoltDesktopHomeState extends State<BoltDesktopHome> {
  int _selectedIndex = 0;

  final List<Widget> _pages = [
    const HomePage(),
    const NotificationsPage(),
    InventoryPage(key: inventoryPageKey),
    ShipmentsPage(key: shipmentsPageKey),
    const ContactsPage(),
    const ReportsPage(),
    const SettingsPage(),
  ];

  void _onItemTapped(int index) {
    try {
      setState(() {
        _selectedIndex = index;
      });
    } catch (e) {
      debugPrint('Navigation error: $e');
      setState(() {
        _selectedIndex = 0;
      });
    }
  }

  // Allows external widgets to programmatically change the selected sidebar index.
  void setSelectedIndex(int index) {
    if (index < 0 || index >= _pages.length) return;
    if (mounted) {
      setState(() => _selectedIndex = index);
    }
  }

  // Trigger the add inventory dialog on the inventory page
  void showInventoryAddDialog() {
    try {
      final inventoryState = inventoryPageKey.currentState as dynamic;
      if (inventoryState != null) {
        inventoryState.showAddInventoryDialog();
      }
    } catch (e) {
      debugPrint('Could not trigger inventory add dialog: $e');
    }
  }



  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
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
                            label: "Contacts",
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
                              _selectedIndex = 0;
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