import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/supplier.dart';
import '../config/supabase_config.dart';

class SupplierService {
  final SupabaseClient _client = SupabaseConfig.client;

  Future<List<Supplier>> getAllSuppliers() async {
    try {
      final response = await _client
          .from('suppliers')
          .select()
          .order('created_at', ascending: false);
      
      return (response as List)
          .map((supplier) => Supplier.fromJson(supplier))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch suppliers: $e');
    }
  }

  Future<Supplier?> getSupplierById(String id) async {
    try {
      final response = await _client
          .from('suppliers')
          .select()
          .eq('id', id)
          .single();
      
      return Supplier.fromJson(response);
    } catch (e) {
      throw Exception('Failed to fetch supplier: $e');
    }
  }

  Future<Supplier> createSupplier(String name, String? contactInfo) async {
    try {
      final newSupplier = Supplier(
        id: '',
        name: name,
        contactInfo: contactInfo,
        createdAt: DateTime.now(),
      );

      final response = await _client
          .from('suppliers')
          .insert(newSupplier.toInsertJson())
          .select()
          .single();
      
      return Supplier.fromJson(response);
    } catch (e) {
      throw Exception('Failed to create supplier: $e');
    }
  }

  Future<Supplier> updateSupplier(String id, String name, String? contactInfo) async {
    try {
      final response = await _client
          .from('suppliers')
          .update({
            'name': name,
            'contact_info': contactInfo,
          })
          .eq('id', id)
          .select()
          .single();
      
      return Supplier.fromJson(response);
    } catch (e) {
      throw Exception('Failed to update supplier: $e');
    }
  }

  Future<void> deleteSupplier(String id) async {
    try {
      await _client
          .from('suppliers')
          .delete()
          .eq('id', id);
    } catch (e) {
      throw Exception('Failed to delete supplier: $e');
    }
  }

  Future<List<Supplier>> searchSuppliers(String searchTerm) async {
    try {
      final response = await _client
          .from('suppliers')
          .select()
          .ilike('name', '%$searchTerm%')
          .order('created_at', ascending: false);
      
      return (response as List)
          .map((supplier) => Supplier.fromJson(supplier))
          .toList();
    } catch (e) {
      throw Exception('Failed to search suppliers: $e');
    }
  }
}
