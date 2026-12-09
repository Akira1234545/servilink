import 'package:material_ui/material_ui.dart';

import '../core/servilink_surfaces.dart';
import '../models/catalog.dart';
import '../repositories/servilink_repository.dart';

class ProviderAvailability extends StatefulWidget {
  const ProviderAvailability({required this.repository, super.key});

  final ServiLinkRepository repository;

  @override
  State<ProviderAvailability> createState() => _ProviderAvailabilityState();
}

class _ProviderAvailabilityState extends State<ProviderAvailability> {
  static const weekdays = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
    'Sábado',
    'Domingo',
  ];
  late Future<List<List<RecordData>>> entries = load();
  bool busy = false;

  Future<List<List<RecordData>>> load() => Future.wait([
    widget.repository.providerHours(),
    widget.repository.daysOff(),
  ]);

  String timeLabel(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

  TimeOfDay timeOf(int minutes) =>
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);
  int minutesOf(TimeOfDay time) => time.hour * 60 + time.minute;

  Future<void> save(Future<void> Function() operation) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await operation();
      if (mounted) setState(() => entries = load());
    } catch (_) {
      if (mounted) notify('No se pudo guardar la disponibilidad.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void notify(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> editHours(int weekday, RecordData? current) async {
    final opens = await showTimePicker(
      context: context,
      helpText: 'Hora de inicio · ${weekdays[weekday - 1]}',
      initialTime: timeOf(current?['opens_minute'] as int? ?? 480),
    );
    if (opens == null || !mounted) return;
    final closes = await showTimePicker(
      context: context,
      helpText: 'Hora de cierre · ${weekdays[weekday - 1]}',
      initialTime: timeOf(
        (current?['closes_minute'] as int? ?? 1080).clamp(1, 1439),
      ),
    );
    if (closes == null || !mounted) return;
    if (minutesOf(closes) <= minutesOf(opens)) {
      notify('La hora de cierre debe ser posterior a la de inicio.');
      return;
    }
    await save(
      () => widget.repository.saveHours(
        weekday,
        minutesOf(opens),
        minutesOf(closes),
      ),
    );
  }

  Future<void> blockDay() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(today.year + 5, 12, 31),
      initialDate: today,
      helpText: 'Elegir día no laborable',
    );
    if (date == null || !mounted) return;
    await save(
      () => widget.repository.setDayOff(
        date.toIso8601String().split('T').first,
        blocked: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ServiLinkBackdrop(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('Disponibilidad')),
      body: FutureBuilder(
        future: entries,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: FilledButton(
                onPressed: () => setState(() => entries = load()),
                child: const Text('Reintentar'),
              ),
            );
          }
          final data = snapshot.data;
          if (data == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final byDay = {for (final row in data[0]) row['weekday'] as int: row};
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 740),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (busy) const LinearProgressIndicator(),
                  Text(
                    'Horario semanal',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Text(
                    'Hora de Bolivia. Al configurar un horario, los demás días quedan cerrados.',
                  ),
                  for (var day = 1; day <= 7; day++)
                    weekdayTile(day, byDay[day], byDay.isEmpty),
                  const SizedBox(height: 20),
                  Text(
                    'Días bloqueados',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Text(
                    'Afectan las nuevas propuestas y confirmaciones. Las citas ya confirmadas siguen en el calendario.',
                  ),
                  for (final row in data[1])
                    Card(
                      child: ListTile(
                        title: Text(row['day'] as String),
                        trailing: IconButton(
                          tooltip: 'Quitar bloqueo',
                          onPressed: busy
                              ? null
                              : () => save(
                                  () => widget.repository.setDayOff(
                                    row['day'] as String,
                                    blocked: false,
                                  ),
                                ),
                          icon: const Icon(Icons.event_available_outlined),
                        ),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: busy ? null : blockDay,
                    icon: const Icon(Icons.event_busy_outlined),
                    label: const Text('Bloquear día'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget weekdayTile(int day, RecordData? row, bool unrestricted) => Card(
    child: ListTile(
      title: Text(weekdays[day - 1]),
      subtitle: Text(
        row == null
            ? (unrestricted ? 'Sin restricción semanal' : 'Cerrado')
            : '${timeLabel(row['opens_minute'] as int)} a ${timeLabel(row['closes_minute'] as int)}',
      ),
      onTap: busy ? null : () => editHours(day, row),
      trailing: row == null
          ? const Icon(Icons.edit_calendar_outlined)
          : IconButton(
              tooltip: 'Quitar horario',
              onPressed: busy
                  ? null
                  : () => save(() => widget.repository.removeHours(day)),
              icon: const Icon(Icons.close),
            ),
    ),
  );
}
