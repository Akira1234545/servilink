import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../core/servilink_theme.dart';

import '../models/catalog.dart';
import '../viewmodels/dashboard_model.dart';
import 'service_map.dart';

const statuses = {
  'pending': 'Pendiente',
  'accepted': 'Aceptada',
  'rejected': 'Rechazada',
  'completed': 'Completada',
};

class DashboardView extends StatefulWidget {
  const DashboardView({super.key});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  int section = 0;

  Future<void> editService(DashboardModel model, [Service? service]) async {
    final values = await Navigator.of(context).push<RecordData>(
      MaterialPageRoute(
        builder: (_) =>
            ServiceEditor(categories: model.categories, service: service),
      ),
    );
    if (values != null && mounted) {
      await model.run(() => model.repository.saveService(service?.id, values));
    }
  }

  Future<void> details(DashboardModel model, Service service) async {
    final owned = service.owner == model.repository.userId;
    final selection = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(service.title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${service.category} · ${service.professional}'),
              const SizedBox(height: 12),
              Text(service.description),
              const SizedBox(height: 12),
              Text(
                service.price == null
                    ? 'Precio negociable'
                    : 'Bs ${service.price}',
              ),
              Text(service.row['profiles']['description'] as String? ?? ''),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cerrar'),
          ),
          if (owned) ...[
            TextButton(
              onPressed: () => Navigator.pop(dialog, 'delete'),
              child: const Text('Eliminar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, 'edit'),
              child: const Text('Editar'),
            ),
          ] else
            FilledButton(
              onPressed: () => Navigator.pop(dialog, 'request'),
              child: const Text('Solicitar'),
            ),
        ],
      ),
    );
    if (!mounted) return;
    switch (selection) {
      case 'edit':
        await editService(model, service);
      case 'delete':
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: const Text('¿Eliminar publicación?'),
            content: Text(service.title),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('Eliminar'),
              ),
            ],
          ),
        );
        if (confirmed == true && mounted) {
          await model.run(() => model.repository.deleteService(service.id));
        }
      case 'request':
        final result = await Navigator.of(context).push<List<String>>(
          MaterialPageRoute(
            builder: (_) => const TextEditor(
              title: 'Enviar solicitud',
              label: '¿Qué trabajo necesitas?',
              limit: 1000,
            ),
          ),
        );
        if (result != null && mounted) {
          final sent = await model.run(
            () => model.repository.request(service.id, result.first),
          );
          if (sent && mounted) {
            ScaffoldMessenger.of(
              context,
            ).showSnackBar(const SnackBar(content: Text('Solicitud enviada')));
          }
        }
      default:
        break;
    }
  }

  Future<void> editProfile(DashboardModel model) async {
    final values = await Navigator.of(context).push<List<String>>(
      MaterialPageRoute(
        builder: (_) => TextEditor(
          title: 'Editar perfil',
          label: 'Nombre',
          limit: 100,
          initial: model.profile['full_name'] as String,
          description: model.profile['description'] as String,
        ),
      ),
    );
    if (values != null && mounted) {
      await model.run(
        () => model.repository.saveProfile(values.first, values.last),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<DashboardModel>();
    final wide = MediaQuery.sizeOf(context).width >= 800;
    const labels = [
      'Explorar',
      'Mapa',
      'Mis servicios',
      'Solicitudes',
      'Perfil',
    ];
    const icons = [
      Icons.search,
      Icons.map_outlined,
      Icons.storefront_outlined,
      Icons.inbox_outlined,
      Icons.person_outline,
    ];
    return Scaffold(
      appBar: AppBar(
        title: const ServiLinkWordmark(),
        actions: [
          IconButton(
            onPressed: model.busy ? null : () => model.run(),
            tooltip: 'Actualizar',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: section == 2 && model.ready
          ? FloatingActionButton.extended(
              onPressed: model.busy ? null : () => editService(model),
              icon: const Icon(Icons.add),
              label: const Text('Publicar'),
            )
          : null,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: section,
              onDestinationSelected: (index) => setState(() => section = index),
              labelBehavior:
                  NavigationDestinationLabelBehavior.onlyShowSelected,
              destinations: [
                for (var index = 0; index < labels.length; index++)
                  NavigationDestination(
                    icon: Icon(icons[index]),
                    label: labels[index],
                  ),
              ],
            ),
      body: Row(
        children: [
          if (wide)
            NavigationRail(
              minWidth: 112,
              selectedIndex: section,
              labelType: NavigationRailLabelType.all,
              onDestinationSelected: (index) => setState(() => section = index),
              destinations: [
                for (var index = 0; index < labels.length; index++)
                  NavigationRailDestination(
                    icon: Icon(icons[index]),
                    label: Text(labels[index]),
                  ),
              ],
            ),
          Expanded(
            child: Column(
              children: [
                if (model.busy) const LinearProgressIndicator(),
                if (model.error case final error?)
                  MaterialBanner(
                    content: Text(error),
                    actions: [
                      TextButton(
                        onPressed: model.busy ? null : () => model.run(),
                        child: const Text('Actualizar'),
                      ),
                    ],
                  ),
                Expanded(
                  child: !model.ready
                      ? Center(
                          child: model.busy
                              ? const CircularProgressIndicator()
                              : FilledButton(
                                  onPressed: () => model.run(),
                                  child: const Text('Reintentar'),
                                ),
                        )
                      : switch (section) {
                          0 => explore(model),
                          1 => ServiceMap(
                            services: model.filtered,
                            onService: (service) => details(model, service),
                          ),
                          2 => services(
                            model,
                            model.services
                                .where(
                                  (service) =>
                                      service.owner == model.repository.userId,
                                )
                                .toList(),
                            'Todavía no has publicado servicios.',
                          ),
                          3 => requests(model),
                          _ => profile(model),
                        },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget explore(DashboardModel model) => Column(
    children: [
      Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(16, 18, 16, 0),
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: mint,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 20,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Encuentra un servicio',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Busca por nombre o revisa los servicios en el mapa.',
                ),
              ],
            ),
            FilledButton.tonalIcon(
              onPressed: () => setState(() => section = 1),
              icon: const Icon(Icons.map_outlined),
              label: const Text('Ver mapa'),
            ),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          runSpacing: 12,
          spacing: 12,
          children: [
            SizedBox(
              width: 360,
              child: TextFormField(
                initialValue: model.query,
                onChanged: (value) => model.filter(value, model.categoryId),
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  labelText: 'Buscar por nombre',
                ),
              ),
            ),
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<int>(
                initialValue: model.categoryId ?? 0,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Categoría'),
                items: [
                  const DropdownMenuItem(value: 0, child: Text('Todas')),
                  for (final category in model.categories)
                    DropdownMenuItem(
                      value: category['id'] as int,
                      child: Text(category['name'] as String),
                    ),
                ],
                onChanged: (id) =>
                    model.filter(model.query, id == 0 ? null : id),
              ),
            ),
          ],
        ),
      ),
      Expanded(
        child: services(model, model.filtered, 'No encontramos servicios.'),
      ),
    ],
  );

  Widget services(DashboardModel model, List<Service> items, String empty) {
    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircleAvatar(
                radius: 24,
                backgroundColor: sand,
                foregroundColor: ink,
                child: Icon(Icons.home_repair_service_outlined),
              ),
              const SizedBox(height: 12),
              Text(
                empty,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ),
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final service = items[index];
        return Card(
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            leading: CircleAvatar(
              backgroundColor: mint,
              foregroundColor: lagoon,
              child: Icon(switch (service.category) {
                'Electricidad' => Icons.bolt,
                'Plomería' => Icons.water_drop_outlined,
                'Limpieza' => Icons.cleaning_services_outlined,
                'Jardinería' => Icons.yard_outlined,
                _ => Icons.handyman_outlined,
              }),
            ),
            title: Text(service.title),
            subtitle: Text('${service.category} · ${service.professional}'),
            trailing: Text(
              service.price == null ? 'Negociable' : 'Bs ${service.price}',
              style: const TextStyle(
                color: lagoon,
                fontWeight: FontWeight.w700,
              ),
            ),
            onTap: model.busy ? null : () => details(model, service),
          ),
        );
      },
    );
  }

  Widget requests(DashboardModel model) {
    if (model.requests.isEmpty) {
      return const Center(child: Text('Todavía no tienes solicitudes.'));
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final incoming in [true, false]) ...[
          Text(
            incoming ? 'Recibidas' : 'Enviadas',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (!model.requests.any(
            (row) =>
                (row['services']['professional_id'] ==
                    model.repository.userId) ==
                incoming,
          ))
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('Sin solicitudes'),
            ),
          for (final row in model.requests.where(
            (row) =>
                (row['services']['professional_id'] ==
                    model.repository.userId) ==
                incoming,
          ))
            Card(
              child: ListTile(
                title: Text(row['services']['title'] as String),
                subtitle: Text(
                  '${statuses[row['status']]}\n${row['description']}',
                ),
                trailing:
                    incoming &&
                        !model.busy &&
                        (row['status'] == 'pending' ||
                            row['status'] == 'accepted')
                    ? PopupMenuButton<String>(
                        tooltip: 'Cambiar estado',
                        onSelected: (value) => model.run(
                          () => model.repository.transition(
                            row['id'] as String,
                            value,
                          ),
                        ),
                        itemBuilder: (_) => [
                          if (row['status'] == 'pending') ...[
                            const PopupMenuItem(
                              value: 'accepted',
                              child: Text('Aceptar'),
                            ),
                            const PopupMenuItem(
                              value: 'rejected',
                              child: Text('Rechazar'),
                            ),
                          ] else
                            const PopupMenuItem(
                              value: 'completed',
                              child: Text('Completar'),
                            ),
                        ],
                      )
                    : null,
              ),
            ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  Widget profile(DashboardModel model) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      ListTile(
        leading: const Icon(Icons.account_circle_outlined),
        title: Text(
          (model.profile['full_name'] as String).isEmpty
              ? 'Completa tu perfil'
              : model.profile['full_name'] as String,
        ),
        subtitle: Text(model.repository.auth.currentUser?.email ?? ''),
        trailing: IconButton(
          tooltip: 'Editar perfil',
          onPressed: model.busy ? null : () => editProfile(model),
          icon: const Icon(Icons.edit_outlined),
        ),
      ),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Text(model.profile['description'] as String),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton(
          onPressed: model.busy
              ? null
              : () async {
                  try {
                    await model.repository.auth.signOut();
                  } catch (_) {
                    if (mounted && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('No se pudo cerrar la sesión.'),
                        ),
                      );
                    }
                  }
                },
          child: const Text('Cerrar sesión'),
        ),
      ),
    ],
  );
}

class TextEditor extends StatefulWidget {
  const TextEditor({
    required this.title,
    required this.label,
    required this.limit,
    this.initial = '',
    this.description,
    super.key,
  });
  final String title;
  final String label;
  final int limit;
  final String initial;
  final String? description;

  @override
  State<TextEditor> createState() => _TextEditorState();
}

class _TextEditorState extends State<TextEditor> {
  final form = GlobalKey<FormState>();
  late final text = TextEditingController(text: widget.initial);
  late final description = TextEditingController(text: widget.description);

  @override
  void dispose() {
    text.dispose();
    description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 580),
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                controller: text,
                maxLength: widget.limit,
                maxLines: widget.description == null ? 5 : 1,
                decoration: InputDecoration(labelText: widget.label),
                validator: (value) =>
                    value!.trim().isEmpty ? 'Completa este campo' : null,
              ),
              if (widget.description != null)
                TextFormField(
                  controller: description,
                  maxLength: 1000,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Descripción profesional',
                  ),
                ),
              FilledButton(
                onPressed: () {
                  if (form.currentState!.validate()) {
                    Navigator.pop(context, [
                      text.text.trim(),
                      description.text.trim(),
                    ]);
                  }
                },
                child: Text(widget.description == null ? 'Enviar' : 'Guardar'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class ServiceEditor extends StatefulWidget {
  const ServiceEditor({required this.categories, this.service, super.key});
  final List<RecordData> categories;
  final Service? service;

  @override
  State<ServiceEditor> createState() => _ServiceEditorState();
}

class _ServiceEditorState extends State<ServiceEditor> {
  final form = GlobalKey<FormState>();
  late final title = TextEditingController(text: widget.service?.title);
  late final description = TextEditingController(
    text: widget.service?.description,
  );
  late final price = TextEditingController(
    text: widget.service?.price?.toString(),
  );
  late int? category = widget.service?.categoryId;
  late LatLng? point = widget.service?.location;

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    price.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.service == null ? 'Publicar servicio' : 'Editar servicio',
      ),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                controller: title,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Nombre del servicio',
                ),
                validator: (value) =>
                    value!.trim().isEmpty ? 'Ingresa un nombre' : null,
              ),
              TextFormField(
                controller: description,
                maxLength: 1500,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Descripción'),
                validator: (value) =>
                    value!.trim().isEmpty ? 'Describe el servicio' : null,
              ),
              DropdownButtonFormField<int>(
                initialValue: category,
                decoration: const InputDecoration(labelText: 'Categoría'),
                items: [
                  for (final row in widget.categories)
                    DropdownMenuItem(
                      value: row['id'] as int,
                      child: Text(row['name'] as String),
                    ),
                ],
                onChanged: (value) => category = value,
                validator: (value) =>
                    value == null ? 'Selecciona una categoría' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: price,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Precio en Bs',
                  helperText: 'Vacío si es negociable',
                ),
                validator: (value) {
                  final amount = value!.trim().replaceAll(',', '.');
                  return amount.isNotEmpty &&
                          !RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(amount)
                      ? 'Ingresa un importe válido'
                      : null;
                },
              ),
              const SizedBox(height: 12),
              const Text('Toca el mapa para elegir dónde ofreces el servicio.'),
              const SizedBox(height: 8),
              SizedBox(
                height: 280,
                child: ServiceMap(
                  selected: point,
                  onSelect: (value) => setState(() => point = value),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  if (!form.currentState!.validate()) return;
                  final location = point;
                  if (location == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Selecciona una ubicación en el mapa.'),
                      ),
                    );
                    return;
                  }
                  Navigator.pop(context, <String, dynamic>{
                    'title': title.text.trim(),
                    'description': description.text.trim(),
                    'category_id': category,
                    'price': double.tryParse(
                      price.text.trim().replaceAll(',', '.'),
                    ),
                    'latitude': location.latitude,
                    'longitude': location.longitude,
                  });
                },
                child: const Text('Guardar servicio'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
