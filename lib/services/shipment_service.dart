import 'package:supabase_flutter/supabase_flutter.dart';import 'package:supabase_flutter/supabase_flutter.dart';import 'package:supabase_flutter/supabase_flutter.dart';import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/shipment.dart';

import '../models/shipment_item.dart';import '../models/shipment.dart';

import '../config/supabase_config.dart';

import '../models/shipment_item.dart';import '../models/shipment.dart';import '../models/shipment.dart';

class ShipmentService {

  final SupabaseClient _client = SupabaseConfig.client;import '../config/supabase_config.dart';



  /// Get all shipments with their itemsimport '../models/shipment_item.dart';import '../config/supabase_config.dart';

  Future<List<Shipment>> getAllShipments() async {

    try {class ShipmentService {

      final response = await _client

          .from('shipments')  final SupabaseClient _client = SupabaseConfig.client;import '../config/supabase_config.dart';import 'inventory_service.dart';

          .select('''

            *,

            suppliers(name),

            customers(name),  /// Get all shipments with their items

            shipment_items(*)

          ''')  Future<List<Shipment>> getAllShipments() async {

          .order('created_at', ascending: false);

    try {class ShipmentService {class ShipmentService {

      return response.map((json) {

        // Extract supplier and customer names      final response = await _client

        final supplierName = json['suppliers']?['name'] as String?;

        final customerName = json['customers']?['name'] as String?;          .from('shipments')  final SupabaseClient _client = SupabaseConfig.client;  final SupabaseClient _client = SupabaseConfig.client;

        

        return Shipment.fromJson({          .select('''

          ...json,

          'supplier_name': supplierName,            *,  final InventoryService _inventoryService = InventoryService();

          'customer_name': customerName,

        });            suppliers(name),

      }).toList();

    } catch (e) {            customers(name),  /// Get all shipments with their items

      throw Exception('Failed to load shipments: $e');

    }            shipment_items(*)

  }

          ''')  Future<List<Shipment>> getAllShipments() async {  /// Create an outgoing shipment with proper stock management

  /// Get a specific shipment by ID with its items

  Future<Shipment?> getShipmentById(String id) async {          .order('created_at', ascending: false);

    try {

      final response = await _client    try {  Future<Shipment> createOutgoingShipment({

          .from('shipments')

          .select('''      return response.map((json) {

            *,

            suppliers(name),        // Extract supplier and customer names      final response = await _client    required String inventoryId,

            customers(name),

            shipment_items(*)        final supplierName = json['suppliers']?['name'] as String?;

          ''')

          .eq('id', id)        final customerName = json['customers']?['name'] as String?;          .from('shipments')    required String customerId,

          .single();

        

      final supplierName = response['suppliers']?['name'] as String?;

      final customerName = response['customers']?['name'] as String?;        return Shipment.fromJson({          .select('''    required int quantity,

      

      return Shipment.fromJson({          ...json,

        ...response,

        'supplier_name': supplierName,          'supplier_name': supplierName,            *,    required String status,

        'customer_name': customerName,

      });          'customer_name': customerName,

    } catch (e) {

      throw Exception('Failed to load shipment: $e');        });            suppliers(name),    required DateTime shipmentDate,

    }

  }      }).toList();



  /// Create a new shipment with items    } catch (e) {            customers(name),  }) async {

  Future<Shipment> createShipment({

    required String? supplierId,      throw Exception('Failed to load shipments: $e');

    required String? customerId,

    required int quantity,    }            shipment_items(*)    try {

    required String type,

    required String status,  }

    required DateTime shipmentDate,

    required List<ShipmentItem> items,          ''')      // Check if enough stock is available

  }) async {

    try {  /// Get a specific shipment by ID with its items

      // Create the shipment first

      final newShipment = Shipment(  Future<Shipment?> getShipmentById(String id) async {          .order('created_at', ascending: false);      final hasStock = await _inventoryService.hasEnoughStock(inventoryId, quantity);

        id: '',

        supplierId: supplierId,    try {

        customerId: customerId,

        quantity: quantity,      final response = await _client      if (!hasStock) {

        type: type,

        status: status,          .from('shipments')

        shipmentDate: shipmentDate,

        createdAt: DateTime.now(),          .select('''      return response.map((json) {        final item = await _inventoryService.getInventoryItemById(inventoryId);

      );

            *,

      final shipmentResponse = await _client

          .from('shipments')            suppliers(name),        // Extract supplier and customer names        throw Exception('Insufficient stock. Available: ${item?.quantity ?? 0}, Requested: $quantity');

          .insert(newShipment.toInsertJson())

          .select()            customers(name),

          .single();

            shipment_items(*)        final supplierName = json['suppliers']?['name'] as String?;      }

      final shipmentId = shipmentResponse['id'] as String;

          ''')

      // Create shipment items

      if (items.isNotEmpty) {          .eq('id', id)        final customerName = json['customers']?['name'] as String?;

        final itemsToInsert = items.map((item) => 

          item.copyWith(shipmentId: shipmentId).toInsertJson()          .single();

        ).toList();

        await _client.from('shipment_items').insert(itemsToInsert);              // Create the shipment first

      }

      final supplierName = response['suppliers']?['name'] as String?;

      // Return the complete shipment with items

      return getShipmentById(shipmentId) ?? newShipment;      final customerName = response['customers']?['name'] as String?;        return Shipment.fromJson({      final newShipment = Shipment(

    } catch (e) {

      throw Exception('Failed to create shipment: $e');      

    }

  }      return Shipment.fromJson({          ...json,        id: '',



  /// Create an outgoing shipment        ...response,

  Future<Shipment> createOutgoingShipment({

    required String customerId,        'supplier_name': supplierName,          'supplier_name': supplierName,        inventoryId: inventoryId,

    required List<ShipmentItem> items,

    required String status,        'customer_name': customerName,

    required DateTime shipmentDate,

  }) async {      });          'customer_name': customerName,        supplierId: null,

    final totalQuantity = items.fold(0, (sum, item) => sum + item.quantity);

        } catch (e) {

    return createShipment(

      supplierId: null,      throw Exception('Failed to load shipment: $e');        });        customerId: customerId,

      customerId: customerId,

      quantity: totalQuantity,    }

      type: 'outgoing',

      status: status,  }      }).toList();        quantity: quantity,

      shipmentDate: shipmentDate,

      items: items,

    );

  }  /// Create a new shipment with items    } catch (e) {        type: 'outgoing',



  /// Create an incoming shipment  Future<Shipment> createShipment({

  Future<Shipment> createIncomingShipment({

    required String supplierId,    required String? supplierId,      throw Exception('Failed to load shipments: $e');        status: status,

    required List<ShipmentItem> items,

    required String status,    required String? customerId,

    required DateTime shipmentDate,

  }) async {    required int quantity,    }        shipmentDate: shipmentDate,

    final totalQuantity = items.fold(0, (sum, item) => sum + item.quantity);

        required String type,

    return createShipment(

      supplierId: supplierId,    required String status,  }        createdAt: DateTime.now(),

      customerId: null,

      quantity: totalQuantity,    required DateTime shipmentDate,

      type: 'incoming',

      status: status,    required List<ShipmentItem> items,      );

      shipmentDate: shipmentDate,

      items: items,  }) async {

    );

  }    try {  /// Get a specific shipment by ID with its items



  /// Update shipment status      // Create the shipment first

  Future<Shipment> updateShipmentStatus(String id, String status) async {

    try {      final newShipment = Shipment(  Future<Shipment?> getShipmentById(String id) async {      final response = await _client

      await _client

          .from('shipments')        id: '',

          .update({'status': status})

          .eq('id', id);        supplierId: supplierId,    try {          .from('shipments')



      final updatedShipment = await getShipmentById(id);        customerId: customerId,

      if (updatedShipment == null) {

        throw Exception('Shipment not found after update');        quantity: quantity,      final response = await _client          .insert(newShipment.toInsertJson())

      }

      return updatedShipment;        type: type,

    } catch (e) {

      throw Exception('Failed to update shipment status: $e');        status: status,          .from('shipments')          .select('''

    }

  }        shipmentDate: shipmentDate,



  /// Delete a shipment and its items        createdAt: DateTime.now(),          .select('''            *,

  Future<void> deleteShipment(String id) async {

    try {      );

      // Delete shipment items first (due to foreign key constraint)

      await _client.from('shipment_items').delete().eq('shipment_id', id);            *,            inventory(item_name),

      

      // Then delete the shipment      final shipmentResponse = await _client

      await _client.from('shipments').delete().eq('id', id);

    } catch (e) {          .from('shipments')            suppliers(name),            suppliers(name),

      throw Exception('Failed to delete shipment: $e');

    }          .insert(newShipment.toInsertJson())

  }

          .select('''            customers(name),            customers(name)

  /// Get shipments by type

  Future<List<Shipment>> getShipmentsByType(String type) async {            *,

    try {

      final response = await _client            suppliers(name),            shipment_items(*)          ''')

          .from('shipments')

          .select('''            customers(name)

            *,

            suppliers(name),          ''')          ''')          .single();

            customers(name),

            shipment_items(*)          .single();

          ''')

          .eq('type', type)          .eq('id', id)

          .order('created_at', ascending: false);

      final shipmentId = shipmentResponse['id'] as String;

      return response.map((json) {

        final supplierName = json['suppliers']?['name'] as String?;          .single();      // If shipment creation successful, update inventory stock

        final customerName = json['customers']?['name'] as String?;

              // Create shipment items

        return Shipment.fromJson({

          ...json,      if (items.isNotEmpty) {      await _inventoryService.updateInventoryStock(

          'supplier_name': supplierName,

          'customer_name': customerName,        final itemsToInsert = items.map((item) => item.copyWith(shipmentId: shipmentId).toInsertJson()).toList();

        });

      }).toList();        await _client.from('shipment_items').insert(itemsToInsert);      final supplierName = response['suppliers']?['name'] as String?;        inventoryId: inventoryId,

    } catch (e) {

      throw Exception('Failed to load shipments by type: $e');      }

    }

  }      final customerName = response['customers']?['name'] as String?;        quantityChange: quantity,



  /// Get shipments by status      // Return the complete shipment with items

  Future<List<Shipment>> getShipmentsByStatus(String status) async {

    try {      return getShipmentById(shipmentId) ?? newShipment;              operation: 'subtract',

      final response = await _client

          .from('shipments')    } catch (e) {

          .select('''

            *,      throw Exception('Failed to create shipment: $e');      return Shipment.fromJson({      );

            suppliers(name),

            customers(name),    }

            shipment_items(*)

          ''')  }        ...response,

          .eq('status', status)

          .order('created_at', ascending: false);



      return response.map((json) {  /// Create an outgoing shipment        'supplier_name': supplierName,      final itemName = response['inventory']?['item_name'] as String?;

        final supplierName = json['suppliers']?['name'] as String?;

        final customerName = json['customers']?['name'] as String?;  Future<Shipment> createOutgoingShipment({

        

        return Shipment.fromJson({    required String customerId,        'customer_name': customerName,      final supplierName = response['suppliers']?['name'] as String?;

          ...json,

          'supplier_name': supplierName,    required List<ShipmentItem> items,

          'customer_name': customerName,

        });    required String status,      });      final customerName = response['customers']?['name'] as String?;

      }).toList();

    } catch (e) {    required DateTime shipmentDate,

      throw Exception('Failed to load shipments by status: $e');

    }  }) async {    } catch (e) {      

  }

}    final totalQuantity = items.fold(0, (sum, item) => sum + item.quantity);

          throw Exception('Failed to load shipment: $e');      return Shipment.fromJson({

    return createShipment(

      supplierId: null,    }        ...response,

      customerId: customerId,

      quantity: totalQuantity,  }        'item_name': itemName,

      type: 'outgoing',

      status: status,        'supplier_name': supplierName,

      shipmentDate: shipmentDate,

      items: items,  /// Create a new shipment with items        'customer_name': customerName,

    );

  }  Future<Shipment> createShipment({      });



  /// Create an incoming shipment    required String? supplierId,    } catch (e) {

  Future<Shipment> createIncomingShipment({

    required String supplierId,    required String? customerId,      throw Exception('Failed to create outgoing shipment: $e');

    required List<ShipmentItem> items,

    required String status,    required int quantity,    }

    required DateTime shipmentDate,

  }) async {    required String type,  }

    final totalQuantity = items.fold(0, (sum, item) => sum + item.quantity);

        required String status,

    return createShipment(

      supplierId: supplierId,    required DateTime shipmentDate,  /// Create an incoming shipment with proper stock management

      customerId: null,

      quantity: totalQuantity,    required List<ShipmentItem> items,  Future<Shipment> createIncomingShipment({

      type: 'incoming',

      status: status,  }) async {    required String inventoryId,

      shipmentDate: shipmentDate,

      items: items,    try {    required String supplierId,

    );

  }      // Create the shipment first    required int quantity,



  /// Update shipment status      final newShipment = Shipment(    required String status,

  Future<Shipment> updateShipmentStatus(String id, String status) async {

    try {        id: '',    required DateTime shipmentDate,

      await _client

          .from('shipments')        supplierId: supplierId,  }) async {

          .update({'status': status})

          .eq('id', id);        customerId: customerId,    try {



      final updatedShipment = await getShipmentById(id);        quantity: quantity,      // Create the shipment first

      if (updatedShipment == null) {

        throw Exception('Shipment not found after update');        type: type,      final newShipment = Shipment(

      }

      return updatedShipment;        status: status,        id: '',

    } catch (e) {

      throw Exception('Failed to update shipment status: $e');        shipmentDate: shipmentDate,        inventoryId: inventoryId,

    }

  }        createdAt: DateTime.now(),        supplierId: supplierId,



  /// Update entire shipment      );        customerId: null,

  Future<Shipment> updateShipment(Shipment shipment) async {

    try {        quantity: quantity,

      await _client

          .from('shipments')      final shipmentResponse = await _client        type: 'incoming',

          .update(shipment.toJson())

          .eq('id', shipment.id);          .from('shipments')        status: status,



      final updatedShipment = await getShipmentById(shipment.id);          .insert(newShipment.toInsertJson())        shipmentDate: shipmentDate,

      if (updatedShipment == null) {

        throw Exception('Shipment not found after update');          .select('''        createdAt: DateTime.now(),

      }

      return updatedShipment;            *,      );

    } catch (e) {

      throw Exception('Failed to update shipment: $e');            suppliers(name),

    }

  }            customers(name)      final response = await _client



  /// Delete a shipment and its items          ''')          .from('shipments')

  Future<void> deleteShipment(String id) async {

    try {          .single();          .insert(newShipment.toInsertJson())

      // Delete shipment items first (due to foreign key constraint)

      await _client.from('shipment_items').delete().eq('shipment_id', id);          .select('''

      

      // Then delete the shipment      final shipmentId = shipmentResponse['id'] as String;            *,

      await _client.from('shipments').delete().eq('id', id);

    } catch (e) {            inventory(item_name),

      throw Exception('Failed to delete shipment: $e');

    }      // Create shipment items            suppliers(name),

  }

      if (items.isNotEmpty) {            customers(name)

  /// Get shipments by type

  Future<List<Shipment>> getShipmentsByType(String type) async {        final itemsToInsert = items.map((item) => item.copyWith(shipmentId: shipmentId).toInsertJson()).toList();          ''')

    try {

      final response = await _client        await _client.from('shipment_items').insert(itemsToInsert);          .single();

          .from('shipments')

          .select('''      }

            *,

            suppliers(name),      // If shipment creation successful and status is 'arrived', update inventory stock

            customers(name),

            shipment_items(*)      // Return the complete shipment with items      if (status == 'arrived') {

          ''')

          .eq('type', type)      return getShipmentById(shipmentId) ?? newShipment;        await _inventoryService.updateInventoryStock(

          .order('created_at', ascending: false);

    } catch (e) {          inventoryId: inventoryId,

      return response.map((json) {

        final supplierName = json['suppliers']?['name'] as String?;      throw Exception('Failed to create shipment: $e');          quantityChange: quantity,

        final customerName = json['customers']?['name'] as String?;

            }          operation: 'add',

        return Shipment.fromJson({

          ...json,  }        );

          'supplier_name': supplierName,

          'customer_name': customerName,      }

        });

      }).toList();  /// Create an outgoing shipment

    } catch (e) {

      throw Exception('Failed to load shipments by type: $e');  Future<Shipment> createOutgoingShipment({      final itemName = response['inventory']?['item_name'] as String?;

    }

  }    required String customerId,      final supplierName = response['suppliers']?['name'] as String?;



  /// Get shipments by status    required List<ShipmentItem> items,      final customerName = response['customers']?['name'] as String?;

  Future<List<Shipment>> getShipmentsByStatus(String status) async {

    try {    required String status,      

      final response = await _client

          .from('shipments')    required DateTime shipmentDate,      return Shipment.fromJson({

          .select('''

            *,  }) async {        ...response,

            suppliers(name),

            customers(name),    final totalQuantity = items.fold(0, (sum, item) => sum + item.quantity);        'item_name': itemName,

            shipment_items(*)

          ''')            'supplier_name': supplierName,

          .eq('status', status)

          .order('created_at', ascending: false);    return createShipment(        'customer_name': customerName,



      return response.map((json) {      supplierId: null,      });

        final supplierName = json['suppliers']?['name'] as String?;

        final customerName = json['customers']?['name'] as String?;      customerId: customerId,    } catch (e) {

        

        return Shipment.fromJson({      quantity: totalQuantity,      throw Exception('Failed to create incoming shipment: $e');

          ...json,

          'supplier_name': supplierName,      type: 'outgoing',    }

          'customer_name': customerName,

        });      status: status,  }

      }).toList();

    } catch (e) {      shipmentDate: shipmentDate,

      throw Exception('Failed to load shipments by status: $e');

    }      items: items,  Future<List<Shipment>> getAllShipments() async {

  }

    );    try {

  /// Search shipments

  Future<List<Shipment>> searchShipments(String query) async {  }      final response = await _client

    try {

      final response = await _client          .from('shipments')

          .from('shipments')

          .select('''  /// Create an incoming shipment          .select('''

            *,

            suppliers(name),  Future<Shipment> createIncomingShipment({            *,

            customers(name),

            shipment_items(*)    required String supplierId,            inventory(item_name),

          ''')

          .or('suppliers.name.ilike.%$query%,customers.name.ilike.%$query%')    required List<ShipmentItem> items,            suppliers(name),

          .order('created_at', ascending: false);

    required String status,            customers(name)

      return response.map((json) {

        final supplierName = json['suppliers']?['name'] as String?;    required DateTime shipmentDate,          ''')

        final customerName = json['customers']?['name'] as String?;

          }) async {          .order('created_at', ascending: false);

        return Shipment.fromJson({

          ...json,    final totalQuantity = items.fold(0, (sum, item) => sum + item.quantity);      

          'supplier_name': supplierName,

          'customer_name': customerName,          return (response as List).map((shipment) {

        });

      }).toList();    return createShipment(        final itemName = shipment['inventory']?['item_name'] as String?;

    } catch (e) {

      throw Exception('Failed to search shipments: $e');      supplierId: supplierId,        final supplierName = shipment['suppliers']?['name'] as String?;

    }

  }      customerId: null,        final customerName = shipment['customers']?['name'] as String?;



  /// Get shipments within date range      quantity: totalQuantity,        

  Future<List<Shipment>> getShipmentsInDateRange(DateTime start, DateTime end) async {

    try {      type: 'incoming',        return Shipment.fromJson({

      final response = await _client

          .from('shipments')      status: status,          ...shipment,

          .select('''

            *,      shipmentDate: shipmentDate,          'item_name': itemName,

            suppliers(name),

            customers(name),      items: items,          'supplier_name': supplierName,

            shipment_items(*)

          ''')    );          'customer_name': customerName,

          .gte('shipment_date', start.toIso8601String())

          .lte('shipment_date', end.toIso8601String())  }        });

          .order('shipment_date', ascending: false);

      }).toList();

      return response.map((json) {

        final supplierName = json['suppliers']?['name'] as String?;  /// Update shipment status    } catch (e) {

        final customerName = json['customers']?['name'] as String?;

          Future<Shipment> updateShipmentStatus(String id, String status) async {      throw Exception('Failed to fetch shipments: $e');

        return Shipment.fromJson({

          ...json,    try {    }

          'supplier_name': supplierName,

          'customer_name': customerName,      await _client  }

        });

      }).toList();          .from('shipments')

    } catch (e) {

      throw Exception('Failed to load shipments in date range: $e');          .update({'status': status})  Future<Shipment?> getShipmentById(String id) async {

    }

  }          .eq('id', id);    try {

}
      final response = await _client

      final updatedShipment = await getShipmentById(id);          .from('shipments')

      if (updatedShipment == null) {          .select('''

        throw Exception('Shipment not found after update');            *,

      }            inventory(item_name),

      return updatedShipment;            suppliers(name),

    } catch (e) {            customers(name)

      throw Exception('Failed to update shipment status: $e');          ''')

    }          .eq('id', id)

  }          .single();

      

  /// Update entire shipment      final itemName = response['inventory']?['item_name'] as String?;

  Future<Shipment> updateShipment(Shipment shipment) async {      final supplierName = response['suppliers']?['name'] as String?;

    try {      final customerName = response['customers']?['name'] as String?;

      await _client      

          .from('shipments')      return Shipment.fromJson({

          .update(shipment.toJson())        ...response,

          .eq('id', shipment.id);        'item_name': itemName,

        'supplier_name': supplierName,

      final updatedShipment = await getShipmentById(shipment.id);        'customer_name': customerName,

      if (updatedShipment == null) {      });

        throw Exception('Shipment not found after update');    } catch (e) {

      }      throw Exception('Failed to fetch shipment: $e');

      return updatedShipment;    }

    } catch (e) {  }

      throw Exception('Failed to update shipment: $e');

    }  Future<Shipment> createShipment({

  }    String? inventoryId,

    String? supplierId,

  /// Delete a shipment and its items    String? customerId,

  Future<void> deleteShipment(String id) async {    required int quantity,

    try {    required String type,

      // Delete shipment items first (due to foreign key constraint)    required String status,

      await _client.from('shipment_items').delete().eq('shipment_id', id);    required DateTime shipmentDate,

        }) async {

      // Then delete the shipment    try {

      await _client.from('shipments').delete().eq('id', id);      final newShipment = Shipment(

    } catch (e) {        id: '',

      throw Exception('Failed to delete shipment: $e');        inventoryId: inventoryId,

    }        supplierId: supplierId,

  }        customerId: customerId,

        quantity: quantity,

  /// Get shipments by type        type: type,

  Future<List<Shipment>> getShipmentsByType(String type) async {        status: status,

    try {        shipmentDate: shipmentDate,

      final response = await _client        createdAt: DateTime.now(),

          .from('shipments')      );

          .select('''

            *,      final response = await _client

            suppliers(name),          .from('shipments')

            customers(name),          .insert(newShipment.toInsertJson())

            shipment_items(*)          .select('''

          ''')            *,

          .eq('type', type)            inventory(item_name),

          .order('created_at', ascending: false);            suppliers(name),

            customers(name)

      return response.map((json) {          ''')

        final supplierName = json['suppliers']?['name'] as String?;          .single();

        final customerName = json['customers']?['name'] as String?;      

              final itemName = response['inventory']?['item_name'] as String?;

        return Shipment.fromJson({      final supplierName = response['suppliers']?['name'] as String?;

          ...json,      final customerName = response['customers']?['name'] as String?;

          'supplier_name': supplierName,      

          'customer_name': customerName,      return Shipment.fromJson({

        });        ...response,

      }).toList();        'item_name': itemName,

    } catch (e) {        'supplier_name': supplierName,

      throw Exception('Failed to load shipments by type: $e');        'customer_name': customerName,

    }      });

  }    } catch (e) {

      throw Exception('Failed to create shipment: $e');

  /// Get shipments by status    }

  Future<List<Shipment>> getShipmentsByStatus(String status) async {  }

    try {

      final response = await _client  Future<Shipment> updateShipment({

          .from('shipments')    required String id,

          .select('''    String? inventoryId,

            *,    String? supplierId,

            suppliers(name),    String? customerId,

            customers(name),    required int quantity,

            shipment_items(*)    required String type,

          ''')    required String status,

          .eq('status', status)    required DateTime shipmentDate,

          .order('created_at', ascending: false);  }) async {

    try {

      return response.map((json) {      final updateData = <String, dynamic>{

        final supplierName = json['suppliers']?['name'] as String?;        'inventory_id': inventoryId,

        final customerName = json['customers']?['name'] as String?;        'supplier_id': supplierId,

                'customer_id': customerId,

        return Shipment.fromJson({        'quantity': quantity,

          ...json,        'type': type,

          'supplier_name': supplierName,        'status': status,

          'customer_name': customerName,        'shipment_date': shipmentDate.toIso8601String(),

        });      };

      }).toList();

    } catch (e) {      final response = await _client

      throw Exception('Failed to load shipments by status: $e');          .from('shipments')

    }          .update(updateData)

  }          .eq('id', id)

          .select('''

  /// Search shipments            *,

  Future<List<Shipment>> searchShipments(String query) async {            inventory(item_name),

    try {            suppliers(name),

      final response = await _client            customers(name)

          .from('shipments')          ''')

          .select('''          .single();

            *,      

            suppliers(name),      final itemName = response['inventory']?['item_name'] as String?;

            customers(name),      final supplierName = response['suppliers']?['name'] as String?;

            shipment_items(*)      final customerName = response['customers']?['name'] as String?;

          ''')      

          .or('suppliers.name.ilike.%$query%,customers.name.ilike.%$query%')      return Shipment.fromJson({

          .order('created_at', ascending: false);        ...response,

        'item_name': itemName,

      return response.map((json) {        'supplier_name': supplierName,

        final supplierName = json['suppliers']?['name'] as String?;        'customer_name': customerName,

        final customerName = json['customers']?['name'] as String?;      });

            } catch (e) {

        return Shipment.fromJson({      throw Exception('Failed to update shipment: $e');

          ...json,    }

          'supplier_name': supplierName,  }

          'customer_name': customerName,

        });  Future<Shipment> updateShipmentStatus(String id, String status) async {

      }).toList();    try {

    } catch (e) {      final response = await _client

      throw Exception('Failed to search shipments: $e');          .from('shipments')

    }          .update({'status': status})

  }          .eq('id', id)

          .select('''

  /// Get shipments within date range            *,

  Future<List<Shipment>> getShipmentsInDateRange(DateTime start, DateTime end) async {            inventory(item_name),

    try {            suppliers(name),

      final response = await _client            customers(name)

          .from('shipments')          ''')

          .select('''          .single();

            *,      

            suppliers(name),      final itemName = response['inventory']?['item_name'] as String?;

            customers(name),      final supplierName = response['suppliers']?['name'] as String?;

            shipment_items(*)      final customerName = response['customers']?['name'] as String?;

          ''')      

          .gte('shipment_date', start.toIso8601String())      return Shipment.fromJson({

          .lte('shipment_date', end.toIso8601String())        ...response,

          .order('shipment_date', ascending: false);        'item_name': itemName,

        'supplier_name': supplierName,

      return response.map((json) {        'customer_name': customerName,

        final supplierName = json['suppliers']?['name'] as String?;      });

        final customerName = json['customers']?['name'] as String?;    } catch (e) {

              throw Exception('Failed to update shipment status: $e');

        return Shipment.fromJson({    }

          ...json,  }

          'supplier_name': supplierName,

          'customer_name': customerName,  Future<void> deleteShipment(String id) async {

        });    try {

      }).toList();      await _client

    } catch (e) {          .from('shipments')

      throw Exception('Failed to load shipments in date range: $e');          .delete()

    }          .eq('id', id);

  }    } catch (e) {

}      throw Exception('Failed to delete shipment: $e');
    }
  }

  Future<List<Shipment>> searchShipments(String searchTerm) async {
    try {
      final response = await _client
          .from('shipments')
          .select('''
            *,
            inventory(item_name),
            suppliers(name),
            customers(name)
          ''')
          .or('type.ilike.%$searchTerm%,status.ilike.%$searchTerm%')
          .order('created_at', ascending: false);
      
      return (response as List).map((shipment) {
        final itemName = shipment['inventory']?['item_name'] as String?;
        final supplierName = shipment['suppliers']?['name'] as String?;
        final customerName = shipment['customers']?['name'] as String?;
        
        return Shipment.fromJson({
          ...shipment,
          'item_name': itemName,
          'supplier_name': supplierName,
          'customer_name': customerName,
        });
      }).toList();
    } catch (e) {
      throw Exception('Failed to search shipments: $e');
    }
  }

  Future<List<Shipment>> getShipmentsByType(String type) async {
    try {
      final response = await _client
          .from('shipments')
          .select('''
            *,
            inventory(item_name),
            suppliers(name),
            customers(name)
          ''')
          .eq('type', type)
          .order('created_at', ascending: false);
      
      return (response as List).map((shipment) {
        final itemName = shipment['inventory']?['item_name'] as String?;
        final supplierName = shipment['suppliers']?['name'] as String?;
        final customerName = shipment['customers']?['name'] as String?;
        
        return Shipment.fromJson({
          ...shipment,
          'item_name': itemName,
          'supplier_name': supplierName,
          'customer_name': customerName,
        });
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch shipments by type: $e');
    }
  }

  Future<List<Shipment>> getShipmentsByStatus(String status) async {
    try {
      final response = await _client
          .from('shipments')
          .select('''
            *,
            inventory(item_name),
            suppliers(name),
            customers(name)
          ''')
          .eq('status', status)
          .order('created_at', ascending: false);
      
      return (response as List).map((shipment) {
        final itemName = shipment['inventory']?['item_name'] as String?;
        final supplierName = shipment['suppliers']?['name'] as String?;
        final customerName = shipment['customers']?['name'] as String?;
        
        return Shipment.fromJson({
          ...shipment,
          'item_name': itemName,
          'supplier_name': supplierName,
          'customer_name': customerName,
        });
      }).toList();
    } catch (e) {
      throw Exception('Failed to fetch shipments by status: $e');
    }
  }
}