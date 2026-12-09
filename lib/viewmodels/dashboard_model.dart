import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/catalog.dart';
import '../repositories/servilink_repository.dart';

class DashboardModel extends ChangeNotifier {
  DashboardModel(this.repository);
  final ServiLinkRepository repository;
  RecordData profile = {};
  List<RecordData> categories = [];
  List<RecordData> requests = [];
  List<Service> services = [];
  Set<String> favorites = {};
  List<RecordData> notifications = [];
  bool busy = false;
  bool ready = false;
  bool _disposed = false;
  String? error;

  String query = '';
  int? categoryId;

  List<Service> get filtered => services
      .where(
        (service) =>
            service.isPublished &&
            (categoryId == null || service.categoryId == categoryId) &&
            service.title.toLowerCase().contains(query.trim().toLowerCase()),
      )
      .toList();

  void filter(String text, int? category) {
    query = text;
    categoryId = category;
    notifyListeners();
  }

  Future<void> _load() async {
    await repository.ensureProfile();
    profile = await repository.profile();
    categories = await repository.categories();
    services = await repository.services();
    requests = await repository.requests();
    favorites = await repository.favorites();
    notifications = await repository.notifications();
    ready = true;
  }

  Future<bool> run([Future<void> Function()? action]) async {
    if (busy || _disposed) return false;
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action?.call();
      await _load();
      return true;
    } catch (exception) {
      error = switch (exception) {
        PostgrestException(message: 'El cliente debe aceptar la cotización') =>
          'El cliente debe aceptar la cotización desde el expediente.',
        PostgrestException(
          message: 'El horario está fuera de la disponibilidad del proveedor',
        ) =>
          'El horario está fuera de la disponibilidad del proveedor.',
        PostgrestException(code: '23001' || '23503') =>
          'Este servicio tiene solicitudes asociadas.',
        _ => 'La operación falló. Comprueba tu conexión e inténtalo de nuevo.',
      };
      if (kDebugMode) debugPrint(exception.toString());
      return false;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
