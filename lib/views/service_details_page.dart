import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/servilink_surfaces.dart';
import '../core/servilink_theme.dart';
import '../models/catalog.dart';
import 'service_map.dart';

enum ServicePageAction { edit, delete, request, publication, favorite }

class ServiceDetailsPage extends StatelessWidget {
  const ServiceDetailsPage({
    required this.service,
    required this.owned,
    this.reviews,
    this.favorite,
    super.key,
  });

  final Service service;
  final bool owned;
  final Future<List<RecordData>>? reviews;
  final bool? favorite;

  void openLocation(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(service.title)),
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: ServiceMap(services: [service], focused: service),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final directoryUrl = service.directoryUrl;

    final overview = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (service.photoUrls.isNotEmpty) ...[
          _ServiceGallery(urls: service.photoUrls),
          const SizedBox(height: 16),
        ],
        _DetailsSection(
          title: 'Descripción del servicio',
          child: Text(service.description),
        ),
        if (service.features.isNotEmpty) ...[
          const SizedBox(height: 14),
          _DetailsSection(
            title: 'Características',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final feature
                    in service.features
                        .split('\n')
                        .map((line) => line.trim())
                        .where((line) => line.isNotEmpty))
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.check_circle_outline,
                          color: lagoon,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(child: Text(feature)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
        if (reviews != null) ...[
          const SizedBox(height: 14),
          _DetailsSection(
            title: 'Reseñas de trabajos completados',
            child: FutureBuilder(
              future: reviews,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text(
                    'Las reseñas no están disponibles en este momento.',
                  );
                }
                final entries = snapshot.data;
                if (entries == null) return const LinearProgressIndicator();
                if (entries.isEmpty) {
                  return const Text('Este servicio todavía no tiene reseñas.');
                }
                final average =
                    entries.fold<int>(
                      0,
                      (total, row) => total + (row['rating'] as int),
                    ) /
                    entries.length;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${average.toStringAsFixed(1)} de 5 · ${entries.length} ${entries.length == 1 ? 'reseña' : 'reseñas'}',
                      style: theme.textTheme.titleMedium,
                    ),
                    for (final row in entries) ...[
                      const Divider(),
                      Text('${row['rating']} de 5'),
                      if ((row['comment'] as String).isNotEmpty)
                        Text(row['comment'] as String),
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ],
    );

    final facts = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DetailsSection(
          title: 'Encargado del servicio',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: mint,
                    foregroundColor: ink,
                    child: Text(
                      service.professional.characters.first.toUpperCase(),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          service.professional,
                          style: theme.textTheme.titleMedium,
                        ),
                        if (service.specialty.isNotEmpty)
                          Text(service.specialty),
                      ],
                    ),
                  ),
                ],
              ),
              if (service.professionalBio.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(service.professionalBio),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        _DetailsSection(
          title: 'Precio y disponibilidad',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                directoryUrl != null
                    ? 'Consultar tarifa'
                    : service.price == null
                    ? 'Precio negociable'
                    : 'Bs ${service.price}',
                style: theme.textTheme.headlineSmall?.copyWith(color: lagoon),
              ),
              if (service.availability.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(service.availability),
              ],
              const SizedBox(height: 14),
              if (service.area.isNotEmpty) Text(service.area),
              if (service.mode != 'unspecified')
                Text(serviceModes[service.mode]!),
              if (directoryUrl == null)
                OutlinedButton.icon(
                  onPressed: () => openLocation(context),
                  icon: const Icon(Icons.location_on_outlined),
                  label: const Text('Ver ubicación'),
                ),
              const SizedBox(height: 8),
              if (directoryUrl != null) ...[
                const Text(
                  'Ficha de directorio basada en información pública del negocio.',
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () async {
                    if (!await launchUrl(
                          directoryUrl,
                          mode: LaunchMode.externalApplication,
                        ) &&
                        context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('No se pudo abrir el sitio oficial.'),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Sitio oficial y contacto'),
                ),
              ] else if (owned) ...[
                Text(switch (service.publicationState) {
                  'draft' => 'Borrador',
                  'paused' => 'En pausa',
                  'archived' => 'Archivada',
                  _ => 'Publicada',
                }),
                OutlinedButton(
                  onPressed: () =>
                      Navigator.pop(context, ServicePageAction.publication),
                  child: const Text('Cambiar visibilidad'),
                ),
                FilledButton.icon(
                  onPressed: () =>
                      Navigator.pop(context, ServicePageAction.edit),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Editar publicación'),
                ),
                TextButton(
                  onPressed: () =>
                      Navigator.pop(context, ServicePageAction.delete),
                  child: const Text('Eliminar publicación'),
                ),
              ] else if (service.isPublished)
                FilledButton.icon(
                  onPressed: () =>
                      Navigator.pop(context, ServicePageAction.request),
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Solicitar'),
                ),
            ],
          ),
        ),
      ],
    );

    return ServiLinkBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Servicio'),
          actions: [
            if (favorite case final saved?)
              IconButton(
                tooltip: saved ? 'Quitar de favoritos' : 'Guardar en favoritos',
                onPressed: () =>
                    Navigator.pop(context, ServicePageAction.favorite),
                icon: Icon(saved ? Icons.favorite : Icons.favorite_border),
              ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
              children: [
                GlassPanel(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          service.category,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: lagoon,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          service.title,
                          style: theme.textTheme.headlineLarge,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    if (constraints.maxWidth < 760) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [overview, const SizedBox(height: 14), facts],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: overview),
                        const SizedBox(width: 16),
                        Expanded(flex: 2, child: facts),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailsSection extends StatelessWidget {
  const _DetailsSection({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => GlassPanel(
    radius: 18,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 10),
          child,
        ],
      ),
    ),
  );
}

class _ServiceGallery extends StatefulWidget {
  const _ServiceGallery({required this.urls});
  final List<String> urls;

  @override
  State<_ServiceGallery> createState() => _ServiceGalleryState();
}

class _ServiceGalleryState extends State<_ServiceGallery> {
  int index = 0;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(20),
    child: AspectRatio(
      aspectRatio: 16 / 10,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: petrolGlass,
            child: Image.network(
              widget.urls[index],
              key: ValueKey(widget.urls[index]),
              fit: BoxFit.cover,
              webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
              semanticLabel: 'Foto ${index + 1} del servicio',
              errorBuilder: (_, _, _) =>
                  const Center(child: Text('No se pudo cargar la foto')),
            ),
          ),
          if (widget.urls.length > 1)
            Positioned(
              right: 12,
              bottom: 12,
              child: GlassPanel(
                radius: 14,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Foto anterior',
                      icon: const Icon(Icons.chevron_left),
                      onPressed: index == 0
                          ? null
                          : () => setState(() => index--),
                    ),
                    Text('${index + 1} / ${widget.urls.length}'),
                    IconButton(
                      tooltip: 'Foto siguiente',
                      icon: const Icon(Icons.chevron_right),
                      onPressed: index + 1 == widget.urls.length
                          ? null
                          : () => setState(() => index++),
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
