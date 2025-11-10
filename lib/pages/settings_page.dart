import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../main.dart';

class SettingsPage extends StatefulWidget {
  final Function(bool)? onThemeToggle;
  final bool isDarkMode;
  
  const SettingsPage({
    super.key, 
    this.onThemeToggle, 
    this.isDarkMode = false,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final AuthService _authService = AuthService();
  Map<String, dynamic>? _userProfile;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  Future<void> _loadUserProfile() async {
    try {
      final profile = await _authService.getUserProfile();
      if (mounted) {
        setState(() {
          _userProfile = profile;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Confirm Logout',
          style: GoogleFonts.roboto(
            fontWeight: FontWeight.bold,
            color: const Color(0xFF0D47A1),
          ),
        ),
        content: Text(
          'Are you sure you want to logout?',
          style: GoogleFonts.roboto(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Cancel',
              style: GoogleFonts.roboto(color: Colors.grey.shade600),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            child: Text(
              'Logout',
              style: GoogleFonts.roboto(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _authService.signOut();
        if (!mounted) return;
        
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const DesktopLoginScreen()),
          (route) => false,
        );
      } catch (e) {
        if (!mounted) return;
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Logout failed: ${e.toString().replaceFirst('Exception: ', '')}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showEditProfileDialog() {
    final nameController = TextEditingController(
      text: _userProfile?['name'] ?? '',
    );

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Edit Profile',
          style: GoogleFonts.roboto(
            fontWeight: FontWeight.bold,
            color: const Color(0xFF0D47A1),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: InputDecoration(
                labelText: 'Name',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Cancel',
              style: GoogleFonts.roboto(color: Colors.grey.shade600),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await _authService.updateUserProfile(
                  name: nameController.text.trim(),
                );
                
                if (mounted) {
                  Navigator.of(context).pop();
                  _loadUserProfile(); // Reload profile data
                  
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Profile updated successfully',
                        style: GoogleFonts.roboto(),
                      ),
                      backgroundColor: const Color(0xFF4DB6AC),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Failed to update profile: ${e.toString().replaceFirst('Exception: ', '')}',
                        style: GoogleFonts.roboto(),
                      ),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            child: Text(
              'Save',
              style: GoogleFonts.roboto(),
            ),
          ),
        ],
      ),
    );
  }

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
                    if (_isLoading)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24.0),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFF4DB6AC),
                          child: Text(
                            (_userProfile?['name'] ?? 'User').toString().substring(0, 1).toUpperCase(),
                            style: GoogleFonts.roboto(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        title: Text(
                          _userProfile?['name'] ?? 'Unknown User',
                          style: GoogleFonts.roboto(fontWeight: FontWeight.w500),
                        ),
                        subtitle: Text(
                          _userProfile?['email'] ?? _authService.currentUser?.email ?? 'No email',
                          style: GoogleFonts.roboto(),
                        ),
                        trailing: IconButton(
                          onPressed: _showEditProfileDialog,
                          icon: const Icon(Icons.edit),
                          tooltip: 'Edit Profile',
                        ),
                      ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.admin_panel_settings),
                      title: Text(
                        "Role: ${(_userProfile?['role'] ?? 'admin').toString().replaceAll('_', ' ').toUpperCase()}",
                        style: GoogleFonts.roboto(),
                      ),
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.logout, color: Colors.red),
                      title: Text(
                        "Logout",
                        style: GoogleFonts.roboto(color: Colors.red),
                      ),
                      onTap: _logout,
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
                    SwitchListTile(
                      title: Text(
                        "Dark Mode",
                        style: GoogleFonts.roboto(),
                      ),
                      subtitle: Text(
                        "Switch between light and dark themes",
                        style: GoogleFonts.roboto(
                          color: Theme.of(context).textTheme.bodySmall?.color?.withOpacity(0.7) ?? Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                      value: widget.isDarkMode,
                      onChanged: (value) {
                        if (widget.onThemeToggle != null) {
                          widget.onThemeToggle!(value);
                        }
                      },
                      activeColor: const Color(0xFF4DB6AC),
                      activeTrackColor: const Color(0xFF4DB6AC).withOpacity(0.3),
                      inactiveThumbColor: Colors.grey.shade400,
                      inactiveTrackColor: Colors.grey.shade300,
                      secondary: Icon(
                        widget.isDarkMode ? Icons.dark_mode : Icons.light_mode,
                        color: const Color(0xFF4DB6AC),
                      ),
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
}

