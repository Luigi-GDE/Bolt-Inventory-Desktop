import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/notification.dart';
import '../services/notification_service.dart';
import '../services/data_preloader_service.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  final NotificationService _notificationService = NotificationService();
  final DataPreloaderService _preloader = DataPreloaderService();
  
  List<AppNotification> _notifications = [];
  bool _isLoading = false;
  String? _errorMessage;
  bool _showOnlyUnread = false;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  /// Load notifications using preloaded data first, then fallback to API
  Future<void> _loadNotifications() async {
    // Priority 1: Try to use preloaded data for instant loading
    if (_tryLoadFromCache()) return;
    
    // Priority 2: Fallback to manual loading
    await _loadNotificationsManually();
  }

  /// Attempt to load notifications from preloaded cache
  bool _tryLoadFromCache() {
    final preloadedNotifications = _preloader.notifications;
    
    if (preloadedNotifications != null) {
      setState(() {
        _notifications = _showOnlyUnread 
            ? preloadedNotifications.where((n) => !n.isRead).toList()
            : preloadedNotifications;
        _isLoading = false;
        _errorMessage = null;
      });
      
      debugPrint('✅ Using preloaded notifications: ${_notifications.length} notifications');
      return true;
    }
    
    return false;
  }

  /// Manual notification loading with error handling
  Future<void> _loadNotificationsManually() async {
    debugPrint('⏳ Preloaded notifications unavailable, loading manually...');
    
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final notifications = _showOnlyUnread 
          ? await _notificationService.getUnreadNotifications()
          : await _notificationService.getAllNotifications();
      
      if (mounted) {
        setState(() {
          _notifications = notifications;
          _isLoading = false;
        });
        debugPrint('✅ Manual notification loading completed: ${notifications.length} notifications');
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load notifications: $e';
          _isLoading = false;
        });
        debugPrint('❌ Error loading notifications: $e');
      }
    }
  }

  Future<void> _markAsRead(AppNotification notification) async {
    if (notification.isRead) return;
    
    try {
      await _notificationService.markAsRead(notification.id);
      
      // Update cache with modified notification
      final updatedNotification = notification.copyWith(isRead: true);
      _preloader.updateNotificationInCache(updatedNotification);
      
      // Refresh local state from updated cache
      setState(() {
        _notifications = _preloader.notifications?.where((n) => 
          _showOnlyUnread ? !n.isRead : true
        ).toList() ?? _notifications;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Notification marked as read')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      await _notificationService.markAllAsRead();
      
      // Refresh the notification cache
      await _preloader.refreshNotificationData();
      
      // Refresh local state from updated cache
      setState(() {
        _notifications = _preloader.notifications?.where((n) => 
          _showOnlyUnread ? !n.isRead : true
        ).toList() ?? [];
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All notifications marked as read')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _deleteNotification(AppNotification notification) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Notification'),
        content: const Text('Are you sure you want to delete this notification?'),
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
        await _notificationService.deleteNotification(notification.id);
        
        // Update cache by removing the notification
        _preloader.removeNotificationFromCache(notification.id);
        
        // Refresh local state from updated cache
        setState(() {
          _notifications = _preloader.notifications?.where((n) => 
            _showOnlyUnread ? !n.isRead : true
          ).toList() ?? _notifications;
        });
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Notification deleted')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error deleting notification: $e')),
          );
        }
      }
    }
  }

  String _getTimeAgo(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);
    
    if (difference.inDays > 0) {
      return '${difference.inDays}d ago';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h ago';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m ago';
    } else {
      return 'Just now';
    }
  }

  IconData _getNotificationIcon(String message) {
    final lowerMessage = message.toLowerCase();
    if (lowerMessage.contains('low stock') || lowerMessage.contains('inventory')) {
      return Icons.inventory_2;
    } else if (lowerMessage.contains('shipment') || lowerMessage.contains('delivery')) {
      return Icons.local_shipping;
    } else if (lowerMessage.contains('supplier')) {
      return Icons.people;
    } else if (lowerMessage.contains('warning') || lowerMessage.contains('alert')) {
      return Icons.warning;
    } else {
      return Icons.notifications;
    }
  }

  Color _getNotificationColor(String message) {
    final lowerMessage = message.toLowerCase();
    if (lowerMessage.contains('low stock') || lowerMessage.contains('warning')) {
      return const Color(0xFFE65100); // Orange for warnings
    } else if (lowerMessage.contains('shipment')) {
      return const Color(0xFF42A5F5); // Blue for shipments
    } else if (lowerMessage.contains('supplier')) {
      return const Color(0xFF66BB6A); // Green for suppliers
    } else {
      return Theme.of(context).colorScheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _notifications.where((n) => !n.isRead).length;
    
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with title and actions
          Row(
            children: [
              Text(
                "Notifications",
                style: GoogleFonts.roboto(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: unreadCount > 0 
                      ? const Color(0xFFE65100).withValues(alpha: 0.1)
                      : Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$unreadCount unread',
                  style: GoogleFonts.roboto(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: unreadCount > 0 
                        ? const Color(0xFFE65100)
                        : Colors.grey.shade600,
                  ),
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  // Filter toggle
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        InkWell(
                          onTap: () {
                            setState(() => _showOnlyUnread = false);
                            _loadNotifications();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: !_showOnlyUnread 
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.transparent,
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(8),
                                bottomLeft: Radius.circular(8),
                              ),
                            ),
                            child: Text(
                              'All',
                              style: GoogleFonts.roboto(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: !_showOnlyUnread 
                                    ? Colors.white
                                    : Colors.grey.shade700,
                              ),
                            ),
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            setState(() => _showOnlyUnread = true);
                            _loadNotifications();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: _showOnlyUnread 
                                  ? Theme.of(context).colorScheme.primary
                                  : Colors.transparent,
                              borderRadius: const BorderRadius.only(
                                topRight: Radius.circular(8),
                                bottomRight: Radius.circular(8),
                              ),
                            ),
                            child: Text(
                              'Unread',
                              style: GoogleFonts.roboto(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: _showOnlyUnread 
                                    ? Colors.white
                                    : Colors.grey.shade700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  // Mark all as read button
                  if (unreadCount > 0)
                    ElevatedButton.icon(
                      onPressed: _markAllAsRead,
                      icon: const Icon(Icons.done_all, size: 18, color: Colors.white),
                      label: const Text('Mark All Read', style: TextStyle(color: Colors.white)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  const SizedBox(width: 12),
                  IconButton(
                    onPressed: _loadNotifications,
                    icon: const Icon(Icons.refresh),
                    tooltip: 'Refresh',
                  ),
                ],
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
                    onPressed: _loadNotifications,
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
                : _notifications.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              _showOnlyUnread ? Icons.notifications_off : Icons.notifications_none,
                              size: 64,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _showOnlyUnread 
                                  ? "No unread notifications"
                                  : "No notifications yet",
                              style: GoogleFonts.roboto(
                                fontSize: 18,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _showOnlyUnread
                                  ? "All caught up! Check back later for updates."
                                  : "You'll see inventory alerts and updates here",
                              style: GoogleFonts.roboto(
                                fontSize: 14,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: _notifications.length,
                        itemBuilder: (context, index) {
                          final notification = _notifications[index];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Card(
                              elevation: notification.isRead ? 1 : 3,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: notification.isRead 
                                      ? Colors.grey.shade200
                                      : _getNotificationColor(notification.message).withValues(alpha: 0.3),
                                  width: notification.isRead ? 1 : 2,
                                ),
                              ),
                              child: InkWell(
                                onTap: () => _markAsRead(notification),
                                borderRadius: BorderRadius.circular(12),
                                child: Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Row(
                                    children: [
                                      // Icon
                                      Container(
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: _getNotificationColor(notification.message).withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Icon(
                                          _getNotificationIcon(notification.message),
                                          color: _getNotificationColor(notification.message),
                                          size: 20,
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      
                                      // Content
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              notification.message,
                                              style: GoogleFonts.roboto(
                                                fontSize: 16,
                                                fontWeight: notification.isRead 
                                                    ? FontWeight.normal 
                                                    : FontWeight.w600,
                                                color: notification.isRead 
                                                    ? Colors.grey.shade700
                                                    : Theme.of(context).colorScheme.onSurface,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              _getTimeAgo(notification.createdAt),
                                              style: GoogleFonts.roboto(
                                                fontSize: 12,
                                                color: Colors.grey.shade500,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      
                                      // Actions
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          if (!notification.isRead)
                                            Container(
                                              width: 8,
                                              height: 8,
                                              decoration: BoxDecoration(
                                                color: _getNotificationColor(notification.message),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          const SizedBox(width: 8),
                                          IconButton(
                                            onPressed: () => _deleteNotification(notification),
                                            icon: const Icon(Icons.delete_outline, size: 18),
                                            color: const Color(0xFFE65100),
                                            tooltip: 'Delete',
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
