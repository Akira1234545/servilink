import 'package:material_ui/material_ui.dart';

import '../core/servilink_surfaces.dart';
import '../models/catalog.dart';
import '../viewmodels/dashboard_model.dart';
import 'service_calendar.dart';

class ActivityPanel extends StatelessWidget {
  const ActivityPanel({
    required this.model,
    required this.onService,
    super.key,
  });

  final DashboardModel model;
  final ValueChanged<Service> onService;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      final user = model.repository.userId;
      final received = model.requests.where(
        (row) => row['services']['professional_id'] == user,
      );
      final sent = model.requests.where((row) => row['client_id'] == user);
      final saved = model.services.where(
        (service) =>
            service.isPublished && model.favorites.contains(service.id),
      );
      final now = DateTime.now();
      final today = model.requests
          .where(
            (row) =>
                row['status'] == 'accepted' &&
                DateUtils.isSameDay(scheduledDate(row), now),
          )
          .length;
      final managed = model.services
          .where((service) => service.owner == user && !service.isPublished)
          .length;

      return _PanelScreen(
        title: 'Panel de actividad',
        children: [
          Text('Como proveedor', style: Theme.of(context).textTheme.titleLarge),
          tile(
            context,
            Icons.inbox_outlined,
            'Solicitudes por responder',
            received.where((r) => r['status'] == 'pending').length,
            section: 3,
            filter: 'pending',
          ),
          tile(
            context,
            Icons.handyman_outlined,
            'Trabajos aceptados',
            received.where((r) => r['status'] == 'accepted').length,
            section: 3,
            filter: 'accepted',
          ),
          tile(
            context,
            Icons.storefront_outlined,
            'Publicaciones fuera del catálogo',
            managed,
            section: 2,
          ),
          const SizedBox(height: 16),
          Text('Como cliente', style: Theme.of(context).textTheme.titleLarge),
          tile(
            context,
            Icons.receipt_long_outlined,
            'Solicitudes pendientes',
            sent.where((r) => r['status'] == 'pending').length,
            section: 3,
            incoming: false,
            filter: 'pending',
          ),
          tile(
            context,
            Icons.event_available_outlined,
            'Citas o entregas por confirmar',
            sent
                .where(
                  (r) =>
                      r['status'] == 'accepted' &&
                      (r['proposed_at'] != null || r['delivered_at'] != null),
                )
                .length,
            section: 3,
            incoming: false,
            filter: 'accepted',
          ),
          tile(
            context,
            Icons.today_outlined,
            'Citas de hoy',
            today,
            section: 4,
          ),
          const SizedBox(height: 16),
          Text('Favoritos', style: Theme.of(context).textTheme.titleLarge),
          if (saved.isEmpty)
            const Text(
              'Guarda servicios desde su ficha para encontrarlos aquí.',
            ),
          for (final service in saved)
            Card(
              child: ListTile(
                leading: const Icon(Icons.favorite_outline),
                title: Text(service.title),
                subtitle: Text(service.professional),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onService(service),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'Consultados en este dispositivo',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (model.recentServiceIds.isEmpty)
            const Text('Abre una ficha para añadirla al historial local.'),
          for (final id in model.recentServiceIds)
            if (model.services
                    .where((service) => service.id == id && service.isPublished)
                    .firstOrNull
                case final recent?)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.history),
                  title: Text(recent.title),
                  onTap: () => onService(recent),
                ),
              ),
        ],
      );
    },
  );

  Widget tile(
    BuildContext context,
    IconData icon,
    String label,
    int count, {
    required int section,
    bool incoming = true,
    String? filter,
  }) => Card(
    child: ListTile(
      leading: Icon(icon),
      title: Text(label),
      trailing: Text('$count', style: Theme.of(context).textTheme.titleLarge),
      onTap: () => Navigator.pop(context, (
        section: section,
        incoming: incoming,
        filter: filter,
      )),
    ),
  );
}

class RequestNotifications extends StatelessWidget {
  const RequestNotifications({required this.model, super.key});

  final DashboardModel model;

  @override
  Widget build(BuildContext context) {
    final requests = {for (final row in model.requests) row['id']: row};
    return _PanelScreen(
      title: 'Notificaciones',
      children: [
        if (model.notifications.any((entry) => entry['read_at'] == null))
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.pop(context, <String, dynamic>{}),
              child: const Text('Marcar todas como leídas'),
            ),
          ),
        if (model.notifications.isEmpty)
          const Text('Todavía no tienes notificaciones.'),
        for (final row in model.notifications)
          Card(
            child: ListTile(
              leading: Icon(
                row['read_at'] == null
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_none,
              ),
              title: Text(eventLabel(row['event'] as String)),
              subtitle: Text(
                [
                  if (requests[row['request_id']] case final request?)
                    request['services']['title'] as String,
                  if (DateTime.tryParse(row['created_at'] as String)?.toLocal()
                      case final date?)
                    calendarAppointmentLabel(date),
                ].join(' · '),
              ),
              onTap: requests[row['request_id']] == null
                  ? null
                  : () => Navigator.pop(context, <String, dynamic>{
                      ...requests[row['request_id']]!,
                      'notification_id': row['id'],
                    }),
            ),
          ),
      ],
    );
  }

  String eventLabel(String event) => switch (event) {
    'request' => 'Nueva solicitud',
    'quote' => 'Nueva cotización',
    'quote_rejected' => 'Cotización rechazada',
    'quote_changes' => 'Cambios solicitados a la cotización',
    'accepted' => 'Solicitud aceptada',
    'rejected' => 'Solicitud rechazada',
    'propose' => 'Propuesta de horario',
    'confirm_appointment' => 'Cita confirmada',
    'decline_appointment' => 'Petición de otro horario',
    'start' => 'Trabajo iniciado',
    'deliver' => 'Entrega por confirmar',
    'request_corrections' => 'Ajustes de entrega solicitados',
    'confirm_delivery' => 'Entrega confirmada',
    'message' => 'Nuevo mensaje',
    _ => 'Actualización de la solicitud',
  };
}

class _PanelScreen extends StatelessWidget {
  const _PanelScreen({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ServiLinkBackdrop(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: children,
          ),
        ),
      ),
    ),
  );
}
