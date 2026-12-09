import 'package:material_ui/material_ui.dart';

import '../core/servilink_surfaces.dart';
import '../models/catalog.dart';
import '../repositories/servilink_repository.dart';
import 'service_calendar.dart';

class RequestWorkspace extends StatefulWidget {
  const RequestWorkspace({
    required this.repository,
    required this.request,
    super.key,
  });

  final ServiLinkRepository repository;
  final RecordData request;

  @override
  State<RequestWorkspace> createState() => _RequestWorkspaceState();
}

class _RequestWorkspaceState extends State<RequestWorkspace> {
  final message = TextEditingController();
  late Future<List<List<RecordData>>> data = load();
  bool busy = false;
  bool accepted = false;

  String get id => widget.request['id'] as String;
  bool get provider =>
      widget.request['services']['professional_id'] == widget.repository.userId;
  bool get pending => !accepted && widget.request['status'] == 'pending';

  Future<List<List<RecordData>>> load() => Future.wait([
    widget.repository.quotes(id),
    widget.repository.messages(id),
  ]);

  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  Future<void> save(
    Future<void> Function() action, {
    VoidCallback? onSaved,
  }) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
      if (mounted) {
        setState(() {
          onSaved?.call();
          data = load();
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No se pudo guardar. Actualiza el expediente e inténtalo de nuevo.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> quote() async {
    final fields = await Navigator.of(
      context,
    ).push<RecordData>(MaterialPageRoute(builder: (_) => const _QuoteEditor()));
    if (fields != null && mounted) {
      await save(() => widget.repository.offerQuote(id, fields));
    }
  }

  Future<void> reply(RecordData quote, String answer, String label) async {
    var note = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(label),
        content: TextField(
          maxLength: 1000,
          maxLines: 3,
          onChanged: (value) => note = value.trim(),
          decoration: const InputDecoration(labelText: 'Comentario'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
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
      await save(
        () =>
            widget.repository.answerQuote(quote['id'] as String, answer, note),
        onSaved: () => accepted = answer == 'accepted',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ServiLinkBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Expediente del servicio'),
          actions: [
            IconButton(
              tooltip: 'Actualizar',
              onPressed: busy ? null : () => setState(() => data = load()),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: FutureBuilder(
          future: data,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: FilledButton(
                  onPressed: () => setState(() => data = load()),
                  child: const Text('Reintentar cargar el expediente'),
                ),
              );
            }
            final entries = snapshot.data;
            if (entries == null) {
              return const Center(child: CircularProgressIndicator());
            }
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      widget.request['services']['title'] as String,
                      style: theme.textTheme.headlineMedium,
                    ),
                    Text(widget.request['description'] as String),
                    const SizedBox(height: 20),
                    Text('Cotizaciones', style: theme.textTheme.titleLarge),
                    if (entries[0].isEmpty)
                      const Text('Todavía no hay cotizaciones.'),
                    for (final entry in entries[0]) quoteCard(entry),
                    if (provider && pending)
                      OutlinedButton(
                        onPressed: busy ? null : quote,
                        child: const Text('Nueva cotización'),
                      ),
                    const SizedBox(height: 20),
                    Text('Mensajes', style: theme.textTheme.titleLarge),
                    if (entries[1].isEmpty)
                      const Text('Todavía no hay mensajes.'),
                    for (final entry in entries[1])
                      Card(
                        child: ListTile(
                          title: Text(entry['body'] as String),
                          subtitle: Text(
                            entry['author_id'] == widget.repository.userId
                                ? 'Tú'
                                : (provider ? 'Cliente' : 'Proveedor'),
                          ),
                        ),
                      ),
                    if (pending ||
                        accepted ||
                        widget.request['status'] == 'accepted') ...[
                      TextField(
                        controller: message,
                        maxLength: 1500,
                        decoration: const InputDecoration(
                          labelText: 'Escribir mensaje',
                        ),
                      ),
                      FilledButton(
                        onPressed: busy
                            ? null
                            : () {
                                final body = message.text.trim();
                                if (body.isNotEmpty) {
                                  save(
                                    () =>
                                        widget.repository.sendMessage(id, body),
                                    onSaved: message.clear,
                                  );
                                }
                              },
                        child: const Text('Enviar mensaje'),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget quoteCard(RecordData entry) {
    final labor = entry['labor'] as num;
    final materials = entry['materials'] as num;
    final expiry = DateTime.parse(entry['valid_until'] as String).toLocal();
    final response = entry['response'];
    final active = response == 'offered' && expiry.isAfter(DateTime.now());
    final status = switch (response) {
      'accepted' => 'Aceptada',
      'rejected' => 'Rechazada',
      'changes' => 'Cambios solicitados',
      'superseded' => 'Reemplazada',
      _ => active ? 'Vigente' : 'Vencida',
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Bs ${(labor + materials).toStringAsFixed(2)} · $status'),
            Text('Mano de obra Bs $labor · Materiales Bs $materials'),
            Text(entry['scope'] as String),
            Text('Plazo estimado: ${entry['duration']}'),
            Text('Vigencia: ${calendarAppointmentLabel(expiry)}'),
            if (entry['feedback'] case final String feedback) Text(feedback),
            if (!provider && pending && active)
              Wrap(
                spacing: 8,
                children: [
                  for (final option in const {
                    'accepted': 'Aceptar cotización',
                    'changes': 'Pedir ajustes',
                    'rejected': 'Rechazar cotización',
                  }.entries)
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => reply(entry, option.key, option.value),
                      child: Text(option.value),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _QuoteEditor extends StatefulWidget {
  const _QuoteEditor();

  @override
  State<_QuoteEditor> createState() => _QuoteEditorState();
}

class _QuoteEditorState extends State<_QuoteEditor> {
  final form = GlobalKey<FormState>();
  final fields = <String, String>{};

  num? amount(String? value) =>
      num.tryParse(value?.trim().replaceAll(',', '.') ?? '');

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Nueva cotización')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Form(
          key: form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              for (final item in const {
                'labor_amount': 'Mano de obra en Bs',
                'material_amount': 'Materiales en Bs',
              }.entries)
                TextFormField(
                  initialValue: '0',
                  decoration: InputDecoration(labelText: item.value),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    final parsed = amount(value);
                    return parsed != null &&
                            parsed.isFinite &&
                            parsed >= 0 &&
                            parsed < 100000000
                        ? null
                        : 'Ingresa un monto válido';
                  },
                  onSaved: (value) => fields[item.key] = value!,
                ),
              for (final item in const {
                'work_scope': 'Alcance del trabajo',
                'estimated_duration': 'Plazo estimado',
                'days': 'Vigencia en días',
              }.entries)
                TextFormField(
                  initialValue: item.key == 'days' ? '7' : null,
                  decoration: InputDecoration(labelText: item.value),
                  maxLength: item.key == 'work_scope'
                      ? 1500
                      : (item.key == 'days' ? 2 : 120),
                  maxLines: item.key == 'work_scope' ? 3 : 1,
                  validator: (value) {
                    if (item.key == 'days') {
                      final days = int.tryParse(value ?? '');
                      return days != null && days >= 1 && days <= 90
                          ? null
                          : 'Elige entre 1 y 90 días';
                    }
                    return (value ?? '').trim().isNotEmpty
                        ? null
                        : 'Completa este campo';
                  },
                  onSaved: (value) => fields[item.key] = value!.trim(),
                ),
              FilledButton(
                onPressed: () {
                  if (!form.currentState!.validate()) return;
                  form.currentState!.save();
                  Navigator.pop(context, <String, dynamic>{
                    'labor_amount': amount(fields['labor_amount']),
                    'material_amount': amount(fields['material_amount']),
                    'work_scope': fields['work_scope'],
                    'estimated_duration': fields['estimated_duration'],
                    'expiry': DateTime.now()
                        .toUtc()
                        .add(Duration(days: int.parse(fields['days']!)))
                        .toIso8601String(),
                  });
                },
                child: const Text('Enviar cotización'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
