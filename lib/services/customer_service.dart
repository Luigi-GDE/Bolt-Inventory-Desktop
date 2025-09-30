import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/customer.dart';
import '../config/supabase_config.dart';

class CustomerService {
  final SupabaseClient _client = SupabaseConfig.client;

  Future<List<Customer>> getAllCustomers() async {
    try {
      final response = await _client
          .from('customers')
          .select()
          .order('created_at', ascending: false);
      
      return (response as List)
          .map((customer) => Customer.fromJson(customer))
          .toList();
    } catch (e) {
      throw Exception('Failed to fetch customers: $e');
    }
  }

  Future<Customer?> getCustomerById(String id) async {
    try {
      final response = await _client
          .from('customers')
          .select()
          .eq('id', id)
          .single();
      
      return Customer.fromJson(response);
    } catch (e) {
      throw Exception('Failed to fetch customer: $e');
    }
  }

  Future<Customer> createCustomer(String name, String? contactInfo) async {
    try {
      final newCustomer = Customer(
        id: '',
        name: name,
        contactInfo: contactInfo,
        createdAt: DateTime.now(),
      );

      final response = await _client
          .from('customers')
          .insert(newCustomer.toInsertJson())
          .select()
          .single();
      
      return Customer.fromJson(response);
    } catch (e) {
      throw Exception('Failed to create customer: $e');
    }
  }

  Future<Customer> updateCustomer(String id, String name, String? contactInfo) async {
    try {
      final response = await _client
          .from('customers')
          .update({
            'name': name,
            'contact_info': contactInfo,
          })
          .eq('id', id)
          .select()
          .single();
      
      return Customer.fromJson(response);
    } catch (e) {
      throw Exception('Failed to update customer: $e');
    }
  }

  Future<void> deleteCustomer(String id) async {
    try {
      await _client
          .from('customers')
          .delete()
          .eq('id', id);
    } catch (e) {
      throw Exception('Failed to delete customer: $e');
    }
  }

  Future<List<Customer>> searchCustomers(String searchTerm) async {
    try {
      final response = await _client
          .from('customers')
          .select()
          .or('name.ilike.%$searchTerm%,contact_info.ilike.%$searchTerm%')
          .order('created_at', ascending: false);
      
      return (response as List)
          .map((customer) => Customer.fromJson(customer))
          .toList();
    } catch (e) {
      throw Exception('Failed to search customers: $e');
    }
  }
}