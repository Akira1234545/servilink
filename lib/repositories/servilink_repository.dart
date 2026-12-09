import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/catalog.dart';

class ServiLinkRepository {
  ServiLinkRepository(this.client);
  final SupabaseClient client;

  Future<String> uploadServicePhoto(Uint8List bytes, String type) async {
    final suffix = type.split('/').last;
    const cloudName = String.fromEnvironment('CLOUDINARY_CLOUD_NAME');
    const preset = String.fromEnvironment('CLOUDINARY_UPLOAD_PRESET');
    if (cloudName.isNotEmpty || preset.isNotEmpty) {
      if (cloudName.isEmpty || preset.isEmpty) {
        throw StateError('Falta configurar Cloudinary');
      }
      final request =
          http.MultipartRequest(
              'POST',
              Uri.https('api.cloudinary.com', '/v1_1/$cloudName/image/upload'),
            )
            ..fields['upload_preset'] = preset
            ..files.add(
              http.MultipartFile.fromBytes(
                'file',
                bytes,
                filename: 'foto.$suffix',
              ),
            );
      final transport = http.Client();
      try {
        final response = await http.Response.fromStream(
          await transport.send(request),
        ).timeout(const Duration(seconds: 35));
        if (response.statusCode != 200) {
          throw StateError('Cloudinary rechazó la imagen');
        }
        final url =
            (jsonDecode(response.body) as Map<String, dynamic>)['secure_url']
                as String;
        if (!isServicePhotoUrl(url) ||
            Uri.parse(url).host != 'res.cloudinary.com') {
          throw StateError('Cloudinary devolvió un enlace inválido');
        }
        return url;
      } finally {
        transport.close();
      }
    }
    final random = Random.secure();
    final token = List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final path = '$userId/$token.$suffix';
    final bucket = client.storage.from('servilink-service-photos');
    await bucket.uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: type),
    );
    return bucket.getPublicUrl(path);
  }

  Future<Set<String>> favorites() async {
    final rows = await client.from('favorite_services').select('service_id');
    return {for (final row in rows) row['service_id'] as String};
  }

  Future<void> setFavorite(String serviceId, bool saved) async {
    if (saved) {
      await client
          .from('favorite_services')
          .upsert(
            {'service_id': serviceId},
            onConflict: 'user_id,service_id',
            ignoreDuplicates: true,
          );
    } else {
      await client
          .from('favorite_services')
          .delete()
          .eq('service_id', serviceId);
    }
  }

  Future<List<RecordData>> notifications() async => await client
      .from('request_notifications')
      .select('id,request_id,event,created_at,read_at')
      .order('created_at', ascending: false)
      .limit(50);

  Future<void> markNotificationsRead() async {
    await client
        .from('request_notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .isFilter('read_at', null);
  }

  Future<void> markNotificationRead(String id) async {
    await client
        .from('request_notifications')
        .update({'read_at': DateTime.now().toUtc().toIso8601String()})
        .eq('id', id)
        .isFilter('read_at', null);
  }

  GoTrueClient get auth => client.auth;
  String get userId => auth.currentUser!.id;

  Future<void> ensureProfile() async {
    await client
        .from('profiles')
        .upsert({'id': userId}, onConflict: 'id', ignoreDuplicates: true);
  }

  Future<RecordData> profile() async =>
      await client.from('profiles').select().eq('id', userId).single();

  Future<void> saveProfile(RecordData fields) async {
    await client.from('profiles').update(fields).eq('id', userId);
  }

  Future<List<RecordData>> categories() async =>
      await client.from('categories').select().order('name');

  Future<List<Service>> services() async {
    final rows = await client
        .from('services')
        .select(
          '*, categories(name), profiles!services_professional_id_fkey(full_name, description, specialty, coverage_area)',
        )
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
      .select('*, services(title, professional_id), profiles(full_name)')
      .order('created_at', ascending: false);

  Future<void> request(String serviceId, RecordData fields) async {
    await client.from('requests').insert({'service_id': serviceId, ...fields});
  }

  Future<void> transition(String id, String status) async {
    await client.from('requests').update({'status': status}).eq('id', id);
  }

  Future<void> advanceRequest(
    String id,
    String action, {
    DateTime? date,
    String? note,
  }) async {
    await client.rpc(
      'advance_service_request',
      params: {
        'target': id,
        'action': action,
        'appointment': date?.toUtc().toIso8601String(),
        'note': note,
      },
    );
  }

  Future<List<RecordData>> quotes(String id) async => await client
      .from('request_quotes')
      .select()
      .eq('request_id', id)
      .order('created_at', ascending: false);

  Future<List<RecordData>> messages(String id) async => await client
      .from('request_messages')
      .select()
      .eq('request_id', id)
      .order('created_at');

  Future<void> sendMessage(String id, String body) async {
    await client.from('request_messages').insert({
      'request_id': id,
      'body': body,
    });
  }

  Future<void> offerQuote(String id, RecordData fields) async {
    await client.rpc('offer_request_quote', params: {'target': id, ...fields});
  }

  Future<void> answerQuote(String id, String answer, String note) async {
    await client.rpc(
      'answer_request_quote',
      params: {'target': id, 'answer': answer, 'note': note},
    );
  }

  Future<List<RecordData>> providerHours() async => await client
      .from('provider_hours')
      .select()
      .eq('provider_id', userId)
      .order('weekday');

  Future<List<RecordData>> daysOff() async => await client
      .from('provider_days_off')
      .select()
      .eq('provider_id', userId)
      .order('day');

  Future<void> saveHours(int weekday, int opens, int closes) async {
    await client.from('provider_hours').upsert({
      'provider_id': userId,
      'weekday': weekday,
      'opens_minute': opens,
      'closes_minute': closes,
    }, onConflict: 'provider_id,weekday');
  }

  Future<void> removeHours(int weekday) async {
    await client
        .from('provider_hours')
        .delete()
        .eq('provider_id', userId)
        .eq('weekday', weekday);
  }

  Future<void> setDayOff(String day, {required bool blocked}) async {
    if (blocked) {
      await client
          .from('provider_days_off')
          .upsert(
            {'provider_id': userId, 'day': day},
            onConflict: 'provider_id,day',
            ignoreDuplicates: true,
          );
    } else {
      await client
          .from('provider_days_off')
          .delete()
          .eq('provider_id', userId)
          .eq('day', day);
    }
  }

  Future<List<RecordData>> reviews(String serviceId) async => await client
      .from('service_reviews')
      .select('id,rating,comment,created_at')
      .eq('service_id', serviceId)
      .order('created_at', ascending: false);

  Future<void> publishReview(
    String requestId,
    int stars,
    String comment,
  ) async {
    await client.rpc(
      'publish_service_review',
      params: {'target': requestId, 'stars': stars, 'review_text': comment},
    );
  }
}
