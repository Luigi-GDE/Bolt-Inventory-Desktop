import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/notification.dart';
import '../config/supabase_config.dart';

class NotificationService {
  final SupabaseClient _client = SupabaseConfig.client;

  Future<List<AppNotification>> getAllNotifications() async {
    try {
      final response = await _client
          .from('notifications')
          .select()
          .order('created_at', ascending: false);
      
      return (response as List)
          .map((notification) => AppNotification.fromJson(notification))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch notifications: $e');
    }
  }

  Future<List<AppNotification>> getUnreadNotifications() async {
    try {
      final response = await _client
          .from('notifications')
          .select()
          .eq('is_read', false)
          .order('created_at', ascending: false);
      
      return (response as List)
          .map((notification) => AppNotification.fromJson(notification))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch unread notifications: $e');
    }
  }

  Future<AppNotification> markAsRead(String id) async {
    try {
      final response = await _client
          .from('notifications')
          .update({'is_read': true})
          .eq('id', id)
          .select()
          .single();
      
      return AppNotification.fromJson(response);
    } catch (e) {
      throw Exception('Failed to mark notification as read: $e');
    }
  }

  Future<void> markAllAsRead() async {
    try {
      await _client
          .from('notifications')
          .update({'is_read': true})
          .eq('is_read', false);
    } catch (e) {
      throw Exception('Failed to mark all notifications as read: $e');
    }
  }

  Future<AppNotification> createNotification(String message, {String? inventoryId}) async {
    try {
      final newNotification = AppNotification(
        id: '',
        inventoryId: inventoryId,
        message: message,
        isRead: false,
        createdAt: DateTime.now(),
      );

      final response = await _client
          .from('notifications')
          .insert(newNotification.toInsertJson())
          .select()
          .single();
      
      return AppNotification.fromJson(response);
    } catch (e) {
      throw Exception('Failed to create notification: $e');
    }
  }

  Future<void> deleteNotification(String id) async {
    try {
      await _client
          .from('notifications')
          .delete()
          .eq('id', id);
    } catch (e) {
      throw Exception('Failed to delete notification: $e');
    }
  }

  Future<int> getUnreadCount() async {
    try {
      final response = await _client
          .from('notifications')
          .select()
          .eq('is_read', false);
      
      return (response as List).length;
    } catch (e) {
      throw Exception('Failed to get notification count: $e');
    }
  }
}
