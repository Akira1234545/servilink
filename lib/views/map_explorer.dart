import 'package:material_ui/material_ui.dart';

import '../core/servilink_surfaces.dart';
import '../core/servilink_theme.dart';
import '../models/catalog.dart';
import 'service_map.dart';

class MapExplorer extends StatefulWidget {
  const MapExplorer({
    required this.services,
    required this.openDetails,
    super.key,
  });

  final List<Service> services;
  final ValueChanged<Service> openDetails;

  @override
  State<MapExplorer> createState() => _MapExplorerState();
}

class _MapExplorerState extends State<MapExplorer> {
  String query = '';
  int? category;
  String? mode;
  String? selectedId;
  int focusRevision = 0;

  void focus(Service service) => setState(() {
    selectedId = service.id;
    focusRevision++;
  });

  Widget results(List<Service> services) => GlassPanel(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Servicios en el mapa',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 9),
          TextField(
            onChanged: (text) =>
                setState(() => query = text.trim().toLowerCase()),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Buscar servicio o zona',
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${services.length} ${services.length == 1 ? 'resultado' : 'resultados'}',
                ),
              ),
              IconButton(
                tooltip: 'Filtrar por categoría y modalidad',
                icon: Badge(
                  isLabelVisible: category != null || mode != null,
                  child: const Icon(Icons.tune),
                ),
                onPressed: openFilters,
              ),
            ],
          ),
          Expanded(
            child: services.isEmpty
                ? const Center(
                    child: Text('No hay servicios para esta búsqueda.'),
                  )
                : ListView.separated(
                    itemCount: services.length,
                    separatorBuilder: (_, _) => const Divider(height: 5),
                    itemBuilder: (context, index) {
                      final service = services[index];
                      return ListTile(
                        selected: selectedId == service.id,
                        selectedTileColor: const Color(0x96295954),
                        selectedColor: lagoon,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        leading: const Icon(Icons.place_outlined),
                        title: Text(
                          service.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          service.area.isEmpty
                              ? service.category
                              : service.area,
                        ),
                        trailing: const Icon(Icons.my_location, size: 17),
                        onTap: () => focus(service),
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );

  Future<void> openFilters() async {
    final categories = {
      for (final service in widget.services)
        service.categoryId: service.category,
    };
    var nextCategory = categories.containsKey(category) ? category : null;
    var nextMode = mode;
    final choice = await showDialog<({int? category, String? mode})>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Filtros del mapa'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              initialValue: nextCategory ?? 0,
              decoration: const InputDecoration(labelText: 'Categoría'),
              items: [
                const DropdownMenuItem(value: 0, child: Text('Todas')),
                for (final item in categories.entries)
                  DropdownMenuItem(value: item.key, child: Text(item.value)),
              ],
              onChanged: (selected) =>
                  nextCategory = selected == 0 ? null : selected,
            ),
            DropdownButtonFormField<String>(
              initialValue: nextMode ?? 'all',
              decoration: const InputDecoration(labelText: 'Modalidad'),
              items: [
                const DropdownMenuItem(value: 'all', child: Text('Todas')),
                for (final item in serviceModes.entries)
                  DropdownMenuItem(value: item.key, child: Text(item.value)),
              ],
              onChanged: (selected) =>
                  nextMode = selected == 'all' ? null : selected,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, (
              category: null as int?,
              mode: null as String?,
            )),
            child: const Text('Limpiar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialog, (category: nextCategory, mode: nextMode)),
            child: const Text('Aplicar'),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    setState(() {
      category = choice.category;
      mode = choice.mode;
    });
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services
        .where(
          (service) =>
              (category == null || category == service.categoryId) &&
              (mode == null || mode == service.mode) &&
              '${service.title} ${service.category} ${service.area}'
                  .toLowerCase()
                  .contains(query),
        )
        .toList();
    final selected = services
        .where((service) => service.id == selectedId)
        .firstOrNull;
    final map = ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Stack(
        children: [
          Positioned.fill(
            child: ServiceMap(
              services: services,
              focused: selected,
              focusRevision: focusRevision,
              onService: focus,
            ),
          ),
          if (selected != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 31,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 380),
                  child: GlassPanel(
                    radius: 16,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(13, 7, 6, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  selected.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                Text(
                                  '${selected.category} · ${selected.price == null ? 'Negociable' : 'Bs ${selected.price}'}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (selected.area.isNotEmpty)
                                  Text(
                                    selected.area,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                if (selected.mode != 'unspecified')
                                  Text(serviceModes[selected.mode]!),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Ver ficha del servicio',
                            onPressed: () => widget.openDetails(selected),
                            icon: const Icon(Icons.arrow_outward),
                          ),
                          IconButton(
                            tooltip: 'Cerrar ficha',
                            onPressed: () => setState(() => selectedId = null),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        return Padding(
          padding: EdgeInsets.all(wide ? 20 : 10),
          child: wide
              ? Row(
                  children: [
                    SizedBox(width: 320, child: results(services)),
                    const SizedBox(width: 16),
                    Expanded(child: map),
                  ],
                )
              : Column(
                  children: [
                    Expanded(flex: 3, child: map),
                    const SizedBox(height: 8),
                    Expanded(flex: 2, child: results(services)),
                  ],
                ),
        );
      },
    );
  }
}
