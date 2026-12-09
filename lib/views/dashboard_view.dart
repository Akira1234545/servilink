import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../core/servilink_theme.dart';
import '../core/servilink_surfaces.dart';

import '../models/catalog.dart';
import '../models/public_directory.dart';
import '../repositories/servilink_repository.dart';
import '../viewmodels/dashboard_model.dart';
import 'service_map.dart';
import 'map_explorer.dart';
import 'service_details_page.dart';
import 'service_calendar.dart';
import 'request_workspace.dart';
import 'provider_availability.dart';
import 'activity_panel.dart';

const statuses = {
  'pending': 'Pendiente',
  'accepted': 'Aceptada',
  'rejected': 'Rechazada',
  'completed': 'Completada',
};

class DashboardView extends StatefulWidget {
  const DashboardView({
    this.initialSection = 0,
    this.onSectionChanged,
    super.key,
  });

  final int initialSection;
  final ValueChanged<int>? onSectionChanged;

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  late int section = widget.initialSection;

  @override
  void didUpdateWidget(covariant DashboardView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSection != widget.initialSection) {
      section = widget.initialSection;
    }
  }

  void goSection(int index) {
    setState(() => section = index);
    widget.onSectionChanged?.call(index);
  }

  bool incomingRequests = true;
  String? requestFilter;
  String? requestFocus;

  Future<void> editService(DashboardModel model, [Service? service]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => ServiceEditor(
          categories: model.categories,
          service: service,
          repository: model.repository,
        ),
      ),
    );
    if (saved == true && mounted) await model.run();
  }

  Future<void> details(DashboardModel model, Service service) async {
    await model.recordVisit(service.id);
    if (!mounted) return;
    final owned = service.owner == model.repository.userId;
    final selection = await Navigator.of(context).push<ServicePageAction>(
      MaterialPageRoute(
        settings: RouteSettings(name: '/servicios/${service.id}'),
        builder: (_) => ServiceDetailsPage(
          service: service,
          owned: owned,
          reviews: model.repository.reviews(service.id),
          favorite: !owned && service.isPublished
              ? model.favorites.contains(service.id)
              : null,
        ),
      ),
    );
    if (!mounted) return;
    switch (selection) {
      case ServicePageAction.favorite:
        await model.run(
          () => model.repository.setFavorite(
            service.id,
            !model.favorites.contains(service.id),
          ),
        );
      case ServicePageAction.edit:
        await editService(model, service);
      case ServicePageAction.delete:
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
      case ServicePageAction.publication:
        final state = await showDialog<String>(
          context: context,
          builder: (dialog) => SimpleDialog(
            title: const Text('Visibilidad de la publicación'),
            children: [
              for (final option in const {
                'published': 'Publicar',
                'paused': 'Pausar',
                'archived': 'Archivar',
                'draft': 'Guardar como borrador',
              }.entries)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(dialog, option.key),
                  child: Text(option.value),
                ),
            ],
          ),
        );
        if (state != null && state != service.publicationState && mounted) {
          await model.run(
            () => model.repository.saveService(service.id, {
              'publication_state': state,
            }),
          );
        }
      case ServicePageAction.request:
        final result = await Navigator.of(context).push<RecordData>(
          MaterialPageRoute(builder: (_) => const WorkspaceEditor.request()),
        );
        if (result != null && mounted) {
          final sent = await model.run(
            () => model.repository.request(service.id, result),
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
    final values = await Navigator.of(context).push<RecordData>(
      MaterialPageRoute(builder: (_) => WorkspaceEditor.profile(model.profile)),
    );
    if (values != null && mounted) {
      await model.run(() => model.repository.saveProfile(values));
    }
  }

  @override
  Widget build(BuildContext context) {
    final model = context.watch<DashboardModel>();
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final extended = MediaQuery.sizeOf(context).width >= 1060;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);
    const labels = [
      'Explorar',
      'Mapa',
      'Mis servicios',
      'Solicitudes',
      'Calendario',
      'Perfil',
    ];
    const icons = [
      Icons.search,
      Icons.map_outlined,
      Icons.storefront_outlined,
      Icons.inbox_outlined,
      Icons.calendar_month_outlined,
      Icons.person_outline,
    ];
    return ServiLinkBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const ServiLinkWordmark(),
          actions: [
            IconButton(
              tooltip: 'Panel de actividad',
              onPressed: model.ready ? () => openActivity(model) : null,
              icon: const Icon(Icons.dashboard_outlined),
            ),
            IconButton(
              tooltip: 'Notificaciones',
              onPressed: model.ready ? () => openNotifications(model) : null,
              icon: Badge(
                isLabelVisible: model.notifications.any(
                  (row) => row['read_at'] == null,
                ),
                child: const Icon(Icons.notifications_outlined),
              ),
            ),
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
                onDestinationSelected: goSection,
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
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 14, 0, 14),
                child: GlassPanel(
                  radius: 20,
                  child: NavigationRail(
                    minWidth: 82,
                    minExtendedWidth: 194,
                    extended: extended,
                    selectedIndex: section,
                    labelType: extended
                        ? NavigationRailLabelType.none
                        : NavigationRailLabelType.all,
                    onDestinationSelected: goSection,
                    destinations: [
                      for (var index = 0; index < labels.length; index++)
                        NavigationRailDestination(
                          icon: Icon(icons[index]),
                          label: Text(labels[index]),
                        ),
                    ],
                  ),
                ),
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
                        : AnimatedSwitcher(
                            duration: motion,
                            child: SizedBox.expand(
                              key: ValueKey(section),
                              child: switch (section) {
                                0 => explore(model),
                                1 => MapExplorer(
                                  services: model.services
                                      .where((service) => service.isPublished)
                                      .toList(),
                                  openDetails: (service) =>
                                      details(model, service),
                                ),
                                2 => services(
                                  model,
                                  model.services
                                      .where(
                                        (service) =>
                                            service.owner ==
                                            model.repository.userId,
                                      )
                                      .toList(),
                                  'Todavía no has publicado servicios.',
                                ),
                                3 => requests(model),
                                4 => ServiceCalendar(
                                  requests: model.requests,
                                  userId: model.repository.userId,
                                  onSchedule: model.busy
                                      ? null
                                      : (row) => scheduleRequest(model, row),
                                ),
                                _ => profile(model),
                              },
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> openActivity(DashboardModel model) async {
    final selected = await Navigator.of(context)
        .push<({int section, bool incoming, String? filter})>(
          MaterialPageRoute(
            builder: (_) => ActivityPanel(
              model: model,
              onService: (service) => details(model, service),
            ),
          ),
        );
    if (selected != null && mounted) {
      setState(() {
        section = selected.section;
        incomingRequests = selected.incoming;
        requestFilter = selected.filter;
        requestFocus = null;
      });
      widget.onSectionChanged?.call(selected.section);
    }
  }

  Future<void> openNotifications(DashboardModel model) async {
    await model.run();
    if (!mounted) return;
    final selected = await Navigator.of(context).push<RecordData>(
      MaterialPageRoute(builder: (_) => RequestNotifications(model: model)),
    );
    if (!mounted || selected == null) return;
    if (selected.isEmpty) {
      final marked = await model.run(model.repository.markNotificationsRead);
      if (marked && mounted) await openNotifications(model);
      return;
    }
    await model.run(
      () => model.repository.markNotificationRead(
        selected['notification_id'] as String,
      ),
    );
    if (!mounted) return;
    final provider =
        selected['services']['professional_id'] == model.repository.userId;
    setState(() {
      section = 3;
      incomingRequests = provider;
      requestFilter = null;
      requestFocus = selected['id'] as String;
    });
    widget.onSectionChanged?.call(3);
  }

  Widget explore(DashboardModel model) {
    final items = model.filtered;
    return LayoutBuilder(
      builder: (context, constraints) {
        final desktop = constraints.maxWidth >= 760;
        final inset = desktop ? 32.0 : 16.0;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1320),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 22, inset, 16),
                  sliver: SliverToBoxAdapter(
                    child: RouteSurface(
                      child: Padding(
                        padding: EdgeInsets.all(desktop ? 34 : 22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Servicios cerca de ti',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: desktop ? 52 : 34,
                                height: 1.03,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -1.4,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'Encuentra profesionales y explora dónde trabajan.',
                              style: TextStyle(color: mint, fontSize: 15),
                            ),
                            const SizedBox(height: 20),
                            FilledButton.tonalIcon(
                              onPressed: () => goSection(1),
                              icon: const Icon(Icons.map_outlined),
                              label: const Text('Ver mapa'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.symmetric(horizontal: inset),
                  sliver: SliverToBoxAdapter(
                    child: GlassPanel(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: desktop
                            ? Row(
                                children: [
                                  Expanded(child: searchField(model)),
                                  const SizedBox(width: 12),
                                  SizedBox(
                                    width: 230,
                                    child: categoryField(model),
                                  ),
                                ],
                              )
                            : Column(
                                children: [
                                  searchField(model),
                                  const SizedBox(height: 10),
                                  categoryField(model),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 24, inset, 12),
                  sliver: SliverToBoxAdapter(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Servicios disponibles',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ),
                        Text(
                          '${items.length} ${items.length == 1 ? 'resultado' : 'resultados'}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
                if (items.isEmpty)
                  const SliverToBoxAdapter(
                    child: _CatalogEmpty('No encontramos servicios.'),
                  )
                else
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(inset, 0, inset, 32),
                    sliver: desktop
                        ? SliverGrid.builder(
                            gridDelegate:
                                SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent:
                                      constraints.maxWidth >= 1150 ? 420 : 550,
                                  mainAxisExtent: 205,
                                  mainAxisSpacing: 14,
                                  crossAxisSpacing: 14,
                                ),
                            itemCount: items.length,
                            itemBuilder: (context, index) =>
                                serviceCard(model, items[index]),
                          )
                        : SliverList.builder(
                            itemCount: items.length,
                            itemBuilder: (context, index) => Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: serviceCard(model, items[index]),
                            ),
                          ),
                  ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 12, inset, 32),
                  sliver: SliverToBoxAdapter(
                    child: GlassPanel(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Directorio de Cochabamba',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            for (final service in publicDirectory)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.storefront_outlined),
                                title: Text(service.title),
                                subtitle: Text(service.professional),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () => Navigator.of(context).push<void>(
                                  MaterialPageRoute(
                                    builder: (_) => ServiceDetailsPage(
                                      service: service,
                                      owned: false,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget searchField(DashboardModel model) => TextFormField(
    initialValue: model.query,
    onChanged: (value) => model.filter(value, model.categoryId),
    decoration: const InputDecoration(
      prefixIcon: Icon(Icons.search),
      labelText: 'Buscar por nombre',
    ),
  );

  Widget categoryField(DashboardModel model) => DropdownButtonFormField<int>(
    key: ValueKey(model.categoryId),
    initialValue: model.categoryId ?? 0,
    isExpanded: true,
    decoration: const InputDecoration(
      prefixIcon: Icon(Icons.tune),
      labelText: 'Categoría',
    ),
    items: [
      const DropdownMenuItem(value: 0, child: Text('Todas')),
      for (final category in model.categories)
        DropdownMenuItem(
          value: category['id'] as int,
          child: Text(category['name'] as String),
        ),
    ],
    onChanged: (id) => model.filter(model.query, id == 0 ? null : id),
  );

  Widget services(DashboardModel model, List<Service> items, String empty) {
    if (items.isEmpty) return Center(child: _CatalogEmpty(empty));
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 90),
      itemCount: items.length,
      itemBuilder: (context, index) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: serviceCard(model, items[index]),
          ),
        ),
      ),
    );
  }

  Widget serviceCard(DashboardModel model, Service service) => GlassPanel(
    radius: 18,
    child: Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: model.busy ? null : () => details(model, service),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: mint,
                    foregroundColor: ink,
                    child: Icon(switch (service.category) {
                      'Electricidad' => Icons.bolt,
                      'Plomería' => Icons.water_drop_outlined,
                      'Limpieza' => Icons.cleaning_services_outlined,
                      'Jardinería' => Icons.yard_outlined,
                      _ => Icons.handyman_outlined,
                    }),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      service.category,
                      style: const TextStyle(
                        color: lagoon,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(Icons.arrow_outward, size: 18, color: lagoon),
                ],
              ),
              const SizedBox(height: 11),
              Text(
                service.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                service.professional,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 10),
              Text(
                service.price == null ? 'Negociable' : 'Bs ${service.price}',
                style: const TextStyle(
                  color: lagoon,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget requests(DashboardModel model) {
    final entries = model.requests.where((row) {
      final received =
          row['services']['professional_id'] == model.repository.userId;
      return received == incomingRequests &&
          (requestFocus == null || row['id'] == requestFocus) &&
          (requestFilter == null || row['status'] == requestFilter);
    }).toList();
    final localizations = MaterialLocalizations.of(context);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Solicitudes',
              style: Theme.of(context).textTheme.headlineLarge,
            ),
            const SizedBox(height: 12),
            GlassPanel(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, label: Text('Recibidas')),
                        ButtonSegment(value: false, label: Text('Enviadas')),
                      ],
                      selected: {incomingRequests},
                      onSelectionChanged: (selection) => setState(() {
                        incomingRequests = selection.first;
                        requestFocus = null;
                      }),
                    ),
                    SizedBox(
                      width: 195,
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(requestFilter),
                        initialValue: requestFilter ?? 'all',
                        decoration: const InputDecoration(labelText: 'Estado'),
                        items: [
                          const DropdownMenuItem(
                            value: 'all',
                            child: Text('Todos'),
                          ),
                          for (final state in statuses.entries)
                            DropdownMenuItem(
                              value: state.key,
                              child: Text(state.value),
                            ),
                        ],
                        onChanged: (value) => setState(
                          () => requestFilter = value == 'all' ? null : value,
                        ),
                      ),
                    ),
                    if (requestFocus != null)
                      TextButton(
                        onPressed: () => setState(() => requestFocus = null),
                        child: const Text('Ver todas las solicitudes'),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (entries.isEmpty)
              const _CatalogEmpty('No hay solicitudes con estos filtros.'),
            for (final row in entries)
              Card(
                child: ExpansionTile(
                  key: ValueKey((row['id'], requestFocus)),
                  initiallyExpanded: requestFocus == row['id'],
                  leading: Icon(
                    row['priority'] == 'urgent'
                        ? Icons.priority_high
                        : Icons.assignment_outlined,
                    color: row['priority'] == 'urgent' ? terracotta : lagoon,
                  ),
                  title: Text(row['services']['title'] as String),
                  subtitle: Align(
                    alignment: Alignment.centerLeft,
                    child: _RequestStatus(row['status'] as String),
                  ),
                  childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (incomingRequests &&
                        (row['profiles']?['full_name'] as String? ?? '')
                            .isNotEmpty)
                      Text('Cliente: ${row['profiles']['full_name']}'),
                    Text(row['description'] as String),
                    if ((row['preferred_time'] as String? ?? '').isNotEmpty)
                      Text('Horario preferido: ${row['preferred_time']}'),
                    if (scheduledDate(row) case final date?)
                      Text('Programada: ${calendarAppointmentLabel(date)}'),
                    if (row['priority'] == 'urgent')
                      const Text('Prioridad urgente'),
                    const SizedBox(height: 10),
                    _RequestTimeline(row: row, localizations: localizations),
                    workProgress(model, row, incomingRequests),
                    if (!incomingRequests &&
                        !model.busy &&
                        row['status'] == 'completed' &&
                        row['delivered_at'] != null)
                      OutlinedButton.icon(
                        onPressed: () => reviewService(model, row),
                        icon: const Icon(Icons.star_outline),
                        label: const Text('Escribir o actualizar reseña'),
                      ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.folder_open_outlined),
                      label: const Text('Abrir expediente'),
                      onPressed: () async {
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => RequestWorkspace(
                              repository: model.repository,
                              request: row,
                            ),
                          ),
                        );
                        if (mounted) await model.run();
                      },
                    ),
                    if (incomingRequests && !model.busy) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (row['status'] == 'pending') ...[
                            OutlinedButton(
                              onPressed: () =>
                                  changeRequest(model, row, 'rejected'),
                              child: const Text('Rechazar'),
                            ),
                            FilledButton(
                              onPressed: () =>
                                  changeRequest(model, row, 'accepted'),
                              child: const Text('Aceptar'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> reviewService(DashboardModel model, RecordData row) async {
    int stars = 5;
    var review = '';
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Reseña del servicio'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: stars,
                decoration: const InputDecoration(labelText: 'Calificación'),
                items: [
                  for (var score = 1; score <= 5; score++)
                    DropdownMenuItem(value: score, child: Text('$score de 5')),
                ],
                onChanged: (value) => stars = value ?? 5,
              ),
              TextField(
                maxLength: 1000,
                maxLines: 4,
                onChanged: (value) => review = value,
                decoration: const InputDecoration(
                  labelText: 'Comentario público',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Publicar reseña'),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      final ok = await model.run(
        () =>
            model.repository.publishReview(row['id'] as String, stars, review),
      );
      if (ok && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Reseña guardada.')));
      }
    }
  }

  Widget workProgress(DashboardModel model, RecordData row, bool provider) {
    final proposed = DateTime.tryParse(row['proposed_at'] as String? ?? '')
        ?.toLocal();
    final started = row['started_at'] != null;
    final delivered = row['delivered_at'] != null;
    final open = row['status'] == 'accepted' && !model.busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (proposed != null)
          Text('Horario propuesto: ${calendarAppointmentLabel(proposed)}'),
        if (started) const Text('Trabajo iniciado'),
        if (row['delivery_summary'] case final String summary)
          Text('Informe de entrega: $summary'),
        if (row['delivery_feedback'] case final String feedback)
          Text('Ajustes solicitados: $feedback'),
        for (final event
            in (row['work_history'] as List? ?? const []).whereType<Map>())
          if (DateTime.tryParse(event['at'] as String? ?? '')?.toLocal()
              case final time?)
            Text(
              '${switch (event['action']) {
                'propose' => 'Horario propuesto',
                'confirm_appointment' => 'Cita confirmada',
                'decline_appointment' => 'Cambio de horario solicitado',
                'start' => 'Trabajo iniciado',
                'deliver' => 'Entrega registrada',
                'request_corrections' => 'Ajustes de entrega solicitados',
                'confirm_delivery' => 'Entrega confirmada',
                _ => 'Actividad',
              }} · ${calendarAppointmentLabel(time)}',
            ),
        if (open)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (provider && !started)
                OutlinedButton(
                  onPressed: () => scheduleRequest(model, row),
                  child: const Text('Proponer horario'),
                ),
              if (!provider && proposed != null) ...[
                FilledButton(
                  onPressed: () => advanceWork(
                    model,
                    row,
                    'confirm_appointment',
                    date: proposed,
                  ),
                  child: const Text('Confirmar cita'),
                ),
                OutlinedButton(
                  onPressed: () => advanceWork(
                    model,
                    row,
                    'decline_appointment',
                    date: proposed,
                  ),
                  child: const Text('Pedir otro horario'),
                ),
              ],
              if (provider &&
                  !started &&
                  scheduledDate(row) != null &&
                  proposed == null)
                FilledButton(
                  onPressed: () => advanceWork(model, row, 'start'),
                  child: const Text('Iniciar trabajo'),
                ),
              if (provider && started && !delivered)
                FilledButton(
                  onPressed: () => advanceWork(
                    model,
                    row,
                    'deliver',
                    prompt: 'Describir el trabajo entregado',
                  ),
                  child: const Text('Registrar entrega'),
                ),
              if (!provider && delivered) ...[
                FilledButton(
                  onPressed: () => advanceWork(
                    model,
                    row,
                    'confirm_delivery',
                    prompt: 'Confirmar entrega',
                  ),
                  child: const Text('Confirmar entrega'),
                ),
                OutlinedButton(
                  onPressed: () => advanceWork(
                    model,
                    row,
                    'request_corrections',
                    prompt: 'Describir los ajustes pendientes',
                  ),
                  child: const Text('Pedir ajustes de entrega'),
                ),
              ],
            ],
          ),
      ],
    );
  }

  Future<void> advanceWork(
    DashboardModel model,
    RecordData row,
    String action, {
    DateTime? date,
    String? prompt,
  }) async {
    String? note;
    if (prompt != null) {
      var text = '';
      final needsNote = action != 'confirm_delivery';
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(prompt),
          content: needsNote
              ? TextField(
                  maxLength: 1500,
                  maxLines: 4,
                  onChanged: (value) => text = value.trim(),
                )
              : const Text('Al confirmar, la solicitud quedará completada.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Volver'),
            ),
            FilledButton(
              onPressed: () {
                if (!needsNote || text.isNotEmpty) Navigator.pop(dialog, true);
              },
              child: const Text('Confirmar'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      note = text;
    }
    await model.run(
      () => model.repository.advanceRequest(
        row['id'] as String,
        action,
        date: date,
        note: note,
      ),
    );
  }

  Future<void> scheduleRequest(DashboardModel model, RecordData row) async {
    final now = DateTime.now();
    final current = scheduledDate(row);
    final initial = current != null && current.isAfter(now) ? current : now;
    final limit = DateTime(now.year + 5, 12, 31);
    final day = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(limit) ? limit : initial,
      firstDate: DateUtils.dateOnly(now),
      lastDate: limit,
      helpText: 'Elegir fecha del servicio',
      cancelText: 'Volver',
      confirmText: 'Continuar',
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: 'Elegir hora del servicio',
      cancelText: 'Volver',
      confirmText: 'Guardar',
    );
    if (time == null || !mounted) return;
    final date = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    if (!date.isAfter(DateTime.now())) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Elige una fecha y hora futuras.')),
      );
      return;
    }
    if (date == current) return;
    final saved = await model.run(
      () => model.repository.advanceRequest(
        row['id'] as String,
        'propose',
        date: date,
      ),
    );
    if (saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Propuesta enviada para el ${calendarAppointmentLabel(date)}.',
          ),
        ),
      );
    }
  }

  Future<void> changeRequest(
    DashboardModel model,
    RecordData row,
    String status,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text('Cambiar a ${statuses[status]?.toLowerCase()}'),
        content: Text(row['services']['title'] as String),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await model.run(
        () => model.repository.transition(row['id'] as String, status),
      );
    }
  }

  Widget profile(DashboardModel model) {
    final name = (model.profile['full_name'] as String? ?? '').trim();
    final bio = model.profile['description'] as String? ?? '';
    final specialty = model.profile['specialty'] as String? ?? '';
    final area = model.profile['coverage_area'] as String? ?? '';
    final published = model.services
        .where((service) => service.owner == model.repository.userId)
        .length;
    final received = model.requests
        .where(
          (row) =>
              row['services']['professional_id'] == model.repository.userId,
        )
        .length;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            RouteSurface(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 29,
                      backgroundColor: mint,
                      foregroundColor: ink,
                      child: name.isEmpty
                          ? const Icon(Icons.person_outline)
                          : Text(
                              name.characters.first.toUpperCase(),
                              style: const TextStyle(fontSize: 24),
                            ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      name.isEmpty ? 'Completa tu perfil' : name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (specialty.isNotEmpty)
                      Text(
                        specialty,
                        style: const TextStyle(color: mint, fontSize: 16),
                      ),
                    const SizedBox(height: 16),
                    FilledButton.tonalIcon(
                      onPressed: model.busy ? null : () => editProfile(model),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Editar perfil'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => ProviderAvailability(
                            repository: model.repository,
                          ),
                        ),
                      ),
                      icon: const Icon(Icons.access_time),
                      label: const Text('Disponibilidad'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            GlassPanel(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Perfil público',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      bio.isEmpty
                          ? 'Añade una presentación para que otros conozcan tu trabajo.'
                          : bio,
                    ),
                    if (area.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text('Zona de atención: $area'),
                    ],
                    const Divider(height: 26),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        ActionChip(
                          label: Text('$published publicados'),
                          avatar: const Icon(Icons.storefront_outlined),
                          onPressed: () => goSection(2),
                        ),
                        ActionChip(
                          label: Text('$received recibidas'),
                          avatar: const Icon(Icons.inbox_outlined),
                          onPressed: () {
                            incomingRequests = true;
                            requestFocus = null;
                            requestFilter = null;
                            goSection(3);
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Cuenta',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(model.repository.auth.currentUser?.email ?? ''),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => model.repository.auth.signOut(),
                      icon: const Icon(Icons.logout),
                      label: const Text('Cerrar sesión'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestTimeline extends StatelessWidget {
  const _RequestTimeline({required this.row, required this.localizations});
  final RecordData row;
  final MaterialLocalizations localizations;

  @override
  Widget build(BuildContext context) {
    final saved = (row['status_history'] as List<dynamic>? ?? const [])
        .whereType<RecordData>()
        .toList();
    final current = row['status'] as String;
    final events = [
      {'status': 'pending', 'at': row['created_at']},
      ...saved,
      if (saved.isEmpty && current != 'pending')
        {'status': current, 'at': row['status_changed_at']},
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Historial de estados',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        for (final event in events)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.fiber_manual_record, size: 13, color: lagoon),
                const SizedBox(width: 8),
                Expanded(child: Text(_label(event))),
              ],
            ),
          ),
      ],
    );
  }

  String _label(RecordData event) {
    final status = statuses[event['status']] ?? 'Estado registrado';
    final time = DateTime.tryParse(event['at'] as String? ?? '')?.toLocal();
    if (time == null) return '$status · Sin fecha registrada';
    final date = localizations.formatMediumDate(time);
    final hour = localizations.formatTimeOfDay(TimeOfDay.fromDateTime(time));
    return '$status · $date · $hour';
  }
}

class _RequestStatus extends StatelessWidget {
  const _RequestStatus(this.status);
  final String status;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, icon) = switch (status) {
      'accepted' => (const Color(0xff264440), lagoon, Icons.check),
      'completed' => (const Color(0xffe1eaf9), ink, Icons.task_alt),
      'rejected' => (const Color(0xff502b3c), terracotta, Icons.close),
      _ => (sand, ink, Icons.schedule),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: foreground),
            const SizedBox(width: 5),
            Text(
              statuses[status] ?? status,
              style: TextStyle(
                color: foreground,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CatalogEmpty extends StatelessWidget {
  const _CatalogEmpty(this.message);
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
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
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ],
    ),
  );
}

class WorkspaceEditor extends StatefulWidget {
  const WorkspaceEditor.profile(this.initial, {super.key}) : isProfile = true;
  const WorkspaceEditor.request({super.key})
    : initial = const {},
      isProfile = false;

  final RecordData initial;
  final bool isProfile;

  @override
  State<WorkspaceEditor> createState() => _WorkspaceEditorState();
}

class _WorkspaceEditorState extends State<WorkspaceEditor> {
  final form = GlobalKey<FormState>();
  final values = <String, dynamic>{};

  Widget field(
    String name,
    String label,
    int limit, {
    bool required = false,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: TextFormField(
      initialValue: widget.initial[name] as String?,
      maxLength: limit,
      maxLines: lines,
      decoration: InputDecoration(labelText: label),
      validator: (text) => required && (text ?? '').trim().isEmpty
          ? 'Completa este campo'
          : null,
      onSaved: (text) => values[name] = (text ?? '').trim(),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.isProfile ? 'Editar perfil' : 'Enviar solicitud'),
    ),
    body: ServiLinkBackdrop(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 650),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              GlassPanel(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Form(
                    key: form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (widget.isProfile) ...[
                          field(
                            'full_name',
                            'Nombre público',
                            100,
                            required: true,
                          ),
                          field('specialty', 'Especialidad profesional', 90),
                          field('coverage_area', 'Zona de atención', 120),
                          field('description', 'Sobre mí', 1000, lines: 4),
                        ] else ...[
                          field(
                            'description',
                            '¿Qué trabajo necesitas?',
                            1000,
                            required: true,
                            lines: 4,
                          ),
                          field(
                            'preferred_time',
                            'Día u horario preferido',
                            120,
                          ),
                          DropdownButtonFormField<String>(
                            initialValue: 'normal',
                            decoration: const InputDecoration(
                              labelText: 'Prioridad',
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'normal',
                                child: Text('Normal'),
                              ),
                              DropdownMenuItem(
                                value: 'urgent',
                                child: Text('Urgente'),
                              ),
                            ],
                            onChanged: (_) {},
                            onSaved: (value) =>
                                values['priority'] = value ?? 'normal',
                          ),
                        ],
                        const SizedBox(height: 16),
                        FilledButton(
                          onPressed: () {
                            if (!form.currentState!.validate()) return;
                            form.currentState!.save();
                            Navigator.pop(context, values);
                          },
                          child: Text(
                            widget.isProfile
                                ? 'Guardar perfil'
                                : 'Enviar solicitud',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class ServiceEditor extends StatefulWidget {
  const ServiceEditor({
    required this.categories,
    required this.repository,
    this.service,
    super.key,
  });
  final List<RecordData> categories;
  final ServiLinkRepository repository;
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
  late final area = TextEditingController(text: widget.service?.area);
  late final availability = TextEditingController(
    text: widget.service?.availability,
  );
  late final features = TextEditingController(text: widget.service?.features);
  late final photos = [
    for (final url in widget.service?.photoUrls ?? const <String>[])
      _PortfolioPhoto(url: url),
  ];
  late String mode = widget.service?.mode ?? 'unspecified';
  bool saving = false;
  bool picking = false;
  late int? category = widget.service?.categoryId;
  bool saveDraft = false;
  late LatLng? point = widget.service?.location;

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    price.dispose();
    area.dispose();
    availability.dispose();
    features.dispose();
    super.dispose();
  }

  void message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> pickPhotos() async {
    setState(() => picking = true);
    try {
      final picker = ImagePicker();
      final remaining = 5 - photos.length;
      final List<XFile> files;
      if (remaining == 1) {
        final file = await picker.pickImage(
          source: ImageSource.gallery,
          requestFullMetadata: false,
        );
        files = [?file];
      } else {
        files = await picker.pickMultiImage(
          limit: remaining,
          requestFullMetadata: false,
        );
      }
      for (final file in files) {
        if (!mounted || photos.length == 5) break;
        if (await file.length() > 5 * 1024 * 1024) {
          if (mounted) message('Cada foto puede pesar hasta 5 MB.');
          continue;
        }
        final bytes = await file.readAsBytes();
        if (!mounted) return;
        final type = _PortfolioPhoto.detectType(bytes);
        if (type == null) {
          message('Elige una imagen JPEG, PNG o WebP.');
          continue;
        }
        setState(() => photos.add(_PortfolioPhoto(bytes: bytes, type: type)));
      }
    } catch (_) {
      if (mounted) message('No se pudo abrir o leer la foto.');
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  Future<void> addPhotoLink() async {
    var value = '';
    final url = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Añadir enlace de foto'),
        content: TextField(
          maxLength: 5000,
          keyboardType: TextInputType.url,
          onChanged: (text) => value = text.trim(),
          decoration: const InputDecoration(labelText: 'Enlace HTTPS'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, value),
            child: const Text('Añadir'),
          ),
        ],
      ),
    );
    if (!mounted || url == null) return;
    if (!isServicePhotoUrl(url)) {
      message('Ingresa un enlace HTTPS válido.');
      return;
    }
    if (!photos.any((photo) => photo.url == url)) {
      setState(() => photos.add(_PortfolioPhoto(url: url)));
    }
  }

  Widget gallery() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Portafolio del servicio',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const Text(
        'Hasta cinco imágenes propias o autorizadas. La primera es la portada.',
      ),
      for (var index = 0; index < photos.length; index++)
        Card(
          child: ListTile(
            leading: SizedBox(
              width: 48,
              height: 48,
              child: photos[index].thumbnail(),
            ),
            title: Text(index == 0 ? 'Portada' : 'Foto ${index + 1}'),
            trailing: Wrap(
              children: [
                if (index > 0)
                  IconButton(
                    tooltip: 'Subir foto',
                    icon: const Icon(Icons.arrow_upward),
                    onPressed: saving || picking
                        ? null
                        : () => setState(() {
                            final photo = photos.removeAt(index);
                            photos.insert(index - 1, photo);
                          }),
                  ),
                IconButton(
                  tooltip: 'Quitar foto',
                  icon: const Icon(Icons.close),
                  onPressed: saving || picking
                      ? null
                      : () => setState(() => photos.removeAt(index)),
                ),
              ],
            ),
          ),
        ),
      if (photos.length < 5)
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: saving || picking ? null : pickPhotos,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Elegir fotos'),
            ),
            TextButton(
              onPressed: saving || picking ? null : addPhotoLink,
              child: const Text('Añadir enlace'),
            ),
          ],
        ),
    ],
  );

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final location = point;
    if (location == null) {
      message('Selecciona una ubicación en el mapa.');
      return;
    }
    setState(() => saving = true);
    try {
      for (var index = 0; index < photos.length; index++) {
        final photo = photos[index];
        if (photo.url != null) continue;
        final url = await widget.repository.uploadServicePhoto(
          photo.bytes!,
          photo.type!,
        );
        photos[index] = _PortfolioPhoto(url: url);
      }
      final urls = photos.map((photo) => photo.url!).toList();
      if (urls.join().length > 5000) {
        if (mounted) {
          message(
            'Los enlaces de fotos no pueden superar 5000 caracteres en total.',
          );
        }
        return;
      }
      await widget.repository.saveService(widget.service?.id, {
        if (widget.service == null)
          'publication_state': saveDraft ? 'draft' : 'published',
        'title': title.text.trim(),
        'description': description.text.trim(),
        'service_area': area.text.trim(),
        'availability': availability.text.trim(),
        'features': features.text.trim(),
        'photo_urls': urls,
        'service_mode': mode,
        'category_id': category,
        'price': double.tryParse(price.text.trim().replaceAll(',', '.')),
        'latitude': location.latitude,
        'longitude': location.longitude,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        message(
          'No se pudo guardar el servicio. Revisa la conexión e inténtalo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving && !picking,
    child: Scaffold(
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
                TextFormField(
                  controller: area,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    labelText: 'Zona donde atiendes',
                  ),
                ),
                TextFormField(
                  controller: availability,
                  maxLength: 160,
                  decoration: const InputDecoration(
                    labelText: 'Horarios o disponibilidad',
                  ),
                ),
                TextFormField(
                  controller: features,
                  maxLength: 1200,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Características',
                    helperText: 'Escribe una por línea. Por ejemplo, incluye materiales.',
                  ),
                ),
                DropdownButtonFormField<String>(
                  initialValue: mode,
                  decoration: const InputDecoration(labelText: 'Modalidad'),
                  items: [
                    for (final item in serviceModes.entries)
                      DropdownMenuItem(
                        value: item.key,
                        child: Text(item.value),
                      ),
                  ],
                  onChanged: (value) => mode = value ?? 'unspecified',
                ),
                const SizedBox(height: 16),
                gallery(),
                const SizedBox(height: 12),
                const Text(
                  'Toca el mapa para elegir dónde ofreces el servicio.',
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 280,
                  child: ServiceMap(
                    selected: point,
                    onSelect: (value) => setState(() => point = value),
                  ),
                ),
                const SizedBox(height: 16),
                if (widget.service == null)
                  SwitchListTile(
                    title: const Text('Guardar como borrador'),
                    value: saveDraft,
                    onChanged: (value) => setState(() => saveDraft = value),
                  ),
                FilledButton(
                  onPressed: saving || picking ? null : save,
                  child: const Text('Guardar servicio'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _PortfolioPhoto {
  const _PortfolioPhoto({this.url, this.bytes, this.type});

  final String? url;
  final Uint8List? bytes;
  final String? type;

  Widget thumbnail() => bytes == null
      ? Image.network(
          url!,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
        )
      : Image.memory(bytes!, fit: BoxFit.cover);

  static String? detectType(Uint8List bytes) {
    bool matches(int offset, List<int> signature) =>
        bytes.length >= offset + signature.length &&
        List.generate(
          signature.length,
          (index) => bytes[offset + index] == signature[index],
        ).every((match) => match);
    if (matches(0, const [255, 216, 255])) return 'image/jpeg';
    if (matches(0, const [137, 80, 78, 71, 13, 10, 26, 10])) return 'image/png';
    if (matches(0, const [82, 73, 70, 70]) &&
        matches(8, const [87, 69, 66, 80])) {
      return 'image/webp';
    }
    return null;
  }
}
