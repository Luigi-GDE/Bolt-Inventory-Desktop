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
import 'widgets/auth_wrapper.dart';
import 'services/auth_service.dart';

// Global key to allow other widgets to change the selected page on the main shell
// Use a non-private generic State key to avoid exposing private types in public API.
final GlobalKey<State> boltDesktopHomeKey = GlobalKey<State>();

// Global key for the inventory page to trigger dialogs
final GlobalKey<State> inventoryPageKey = GlobalKey<State>();

// Global key for the shipments page to trigger dialogs and navigation
final GlobalKey<State> shipmentsPageKey = GlobalKey<State>();

// Global theme callback
Function(bool)? globalThemeToggle;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    await SupabaseConfig.initialize();
    debugPrint('Supabase initialized successfully');
    
    _configureDesktopWindow();
    
  } catch (e) {
    debugPrint('Initialization error: $e');
  }
  
  runApp(const BoltDesktopApp());
}

void _configureDesktopWindow() {
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    setWindowMinSize(const Size(1200, 800));
    debugPrint('Desktop window configured');
  }
}

class BoltDesktopApp extends StatefulWidget {
  const BoltDesktopApp({super.key});

  @override
  State<BoltDesktopApp> createState() => _BoltDesktopAppState();
}

class _BoltDesktopAppState extends State<BoltDesktopApp> {
  bool _isDarkMode = false;

  @override
  void initState() {
    super.initState();
    globalThemeToggle = _toggleDarkMode;
  }

  void _toggleDarkMode(bool value) {
    setState(() {
      _isDarkMode = value;
    });
    
    // Force rebuild of the main home widget
    final homeState = boltDesktopHomeKey.currentState;
    if (homeState != null && homeState.mounted) {
      try {
        (homeState as dynamic).forceRebuild();
      } catch (e) {
        debugPrint('Could not force rebuild: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Bolt Inventory Desktop',
      theme: _buildLightTheme(),
      darkTheme: _buildDarkTheme(),
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      home: AuthWrapper(
        onThemeToggle: _toggleDarkMode, 
        isDarkMode: _isDarkMode,
      ),
    );
  }

  ThemeData _buildLightTheme() {
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: Colors.white,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF4DB6AC),
        secondary: Color(0xFFFFA726),
        surface: Colors.white,
        onPrimary: Colors.white,
        onSurface: Color(0xFF0D47A1),
        outline: Color(0xFFE0E0E0),
      ),
      cardTheme: _buildCardTheme(false),
      inputDecorationTheme: _buildInputTheme(false),
      textTheme: _buildTextTheme(),
      elevatedButtonTheme: _buildButtonTheme(),
    );
  }

  ThemeData _buildDarkTheme() {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF121212),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF4DB6AC),
        secondary: Color(0xFFFFA726),
        surface: Color(0xFF1E1E1E),
        onPrimary: Colors.white,
        onSurface: Colors.white,
        outline: Color(0xFF424242),
      ),
      cardTheme: _buildCardTheme(true),
      inputDecorationTheme: _buildInputTheme(true),
      textTheme: _buildTextTheme(),
      elevatedButtonTheme: _buildButtonTheme(),
    );
  }

  CardThemeData _buildCardTheme(bool isDark) {
    return CardThemeData(
      elevation: 2,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
    );
  }

  InputDecorationTheme _buildInputTheme(bool isDark) {
    final borderColor = isDark ? const Color(0xFF424242) : const Color(0xFFE0E0E0);
    return InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: borderColor),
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
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passController = TextEditingController();
  final AuthService _authService = AuthService();
  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() => _isLoading = true);
    
    try {
      final response = await _authService.signInWithEmail(
        email: _emailController.text.trim(),
        password: _passController.text.trim(),
      );

      if (response.user != null) {
        if (!mounted) return;
        
        // Navigate to main app
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => BoltDesktopHome(key: boltDesktopHomeKey)),
        );
      } else {
        _showError('Login failed. Please check your credentials.');
      }
    } catch (e) {
      _showError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        margin: EdgeInsets.only(
          bottom: MediaQuery.of(context).size.height - 100,
          right: 20,
          left: 20,
        ),
      ),
    );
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
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  labelText: "Email",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  prefixIcon: const Icon(Icons.email),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Email is required';
                  }
                  if (!value.contains('@')) {
                    return 'Please enter a valid email';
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
  final Function(bool)? onThemeToggle;
  final bool? isDarkMode;
  
  const BoltDesktopHome({
    super.key, 
    this.onThemeToggle, 
    this.isDarkMode,
  });

  @override
  State<BoltDesktopHome> createState() => _BoltDesktopHomeState();
}

class _BoltDesktopHomeState extends State<BoltDesktopHome> {
  int _selectedIndex = 0;

  late List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _buildPages();
  }

  @override
  void didUpdateWidget(BoltDesktopHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Rebuild pages when theme properties change
    if (oldWidget.isDarkMode != widget.isDarkMode) {
      _buildPages();
      setState(() {});
    }
  }

  void _buildPages() {
    _pages = [
      const HomePage(),
      const NotificationsPage(),
      InventoryPage(key: inventoryPageKey),
      ShipmentsPage(key: shipmentsPageKey),
      const ContactsPage(),
      const ReportsPage(),
      SettingsPage(
        onThemeToggle: widget.onThemeToggle ?? globalThemeToggle,
        isDarkMode: widget.isDarkMode ?? false,
      ),
    ];
  }

  // Public method to force rebuild from external calls
  void forceRebuild() {
    if (mounted) {
      _buildPages();
      setState(() {});
    }
  }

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
          ? Theme.of(context).colorScheme.onPrimary.withOpacity(0.15)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
          child: Row(
            children: [
              Icon(
                icon,
                color: Theme.of(context).colorScheme.onPrimary,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: GoogleFonts.roboto(
                    color: Theme.of(context).colorScheme.onPrimary,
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