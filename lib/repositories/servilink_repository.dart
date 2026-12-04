import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/catalog.dart';

class ServiLinkRepository {
  ServiLinkRepository(this.client);
  final SupabaseClient client;

  GoTrueClient get auth => client.auth;
  String get userId => auth.currentUser!.id;

  Future<void> ensureProfile() async {
    await client
        .from('profiles')
        .upsert({'id': userId}, onConflict: 'id', ignoreDuplicates: true);
  }

  Future<RecordData> profile() async =>
      await client.from('profiles').select().eq('id', userId).single();

  Future<void> saveProfile(String name, String description) async {
    await client
        .from('profiles')
        .update({'full_name': name, 'description': description})
        .eq('id', userId);
  }

  Future<List<RecordData>> categories() async =>
      await client.from('categories').select().order('name');

  Future<List<Service>> services() async {
    final rows = await client
        .from('services')
        .select('*, categories(name), profiles(full_name, description)')
        .order('created_at', ascending: false);
    return rows.map(Service.new).toList();
  }

  Future<void> saveService(String? id, RecordData values) async {
    if (id == null) {
      await client.from('services').insert({
        ...values,
        'professional_id': userId,
      });
    } else {
      await client.from('services').update(values).eq('id', id);
    }
  }

  Future<void> deleteService(String id) async {
    await client.from('services').delete().eq('id', id);
  }

  Future<List<RecordData>> requests() async => await client
      .from('requests')
      .select('*, services(title, professional_id)')
      .order('created_at', ascending: false);

  Future<void> request(String serviceId, String message) async {
    await client.from('requests').insert({
      'service_id': serviceId,
      'description': message,
    });
  }

  Future<void> transition(String id, String status) async {
    await client.from('requests').update({'status': status}).eq('id', id);
  }
}
