import 'package:material_ui/material_ui.dart';

import '../core/servilink_surfaces.dart';
import '../models/catalog.dart';

const _months = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

DateTime? scheduledDate(RecordData row) =>
    DateTime.tryParse(row['scheduled_at'] as String? ?? '')?.toLocal();

String calendarAppointmentLabel(DateTime date) {
  final hour = date.hour.toString().padLeft(2, '0');
  final minute = date.minute.toString().padLeft(2, '0');
  return '${date.day} de ${_months[date.month - 1]} de ${date.year}, $hour:$minute';
}

class ServiceCalendar extends StatefulWidget {
  const ServiceCalendar({
    required this.requests,
    required this.userId,
    required this.onSchedule,
    super.key,
  });

  final List<RecordData> requests;
  final String userId;
  final ValueChanged<RecordData>? onSchedule;

  @override
  State<ServiceCalendar> createState() => _ServiceCalendarState();
}

class _ServiceCalendarState extends State<ServiceCalendar> {
  DateTime month = DateUtils.dateOnly(DateTime.now());
  DateTime? selected;

  void changeMonth(int offset) {
    setState(() {
      month = DateTime(month.year, month.month + offset);
      selected = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = DateUtils.dateOnly(DateTime.now());
    final scheduled = <({DateTime date, RecordData row})>[];
    final unscheduled = <RecordData>[];
    for (final row in widget.requests) {
      final status = row['status'];
      if (status != 'accepted' && status != 'completed') continue;
      final date = scheduledDate(row);
      if (date != null) {
        if (date.year == month.year && date.month == month.month) {
          scheduled.add((date: date, row: row));
        }
      } else if (status == 'accepted') {
        unscheduled.add(row);
      }
    }
    scheduled.sort((first, second) => first.date.compareTo(second.date));
    final datesWithServices = scheduled.map((entry) => entry.date.day).toSet();
    final visible = scheduled
        .where(
          (entry) =>
              selected == null || DateUtils.isSameDay(entry.date, selected),
        )
        .toList();
    final firstWeekday = DateTime(month.year, month.month).weekday;
    final dayCount = DateUtils.getDaysInMonth(month.year, month.month);
    final cellCount = ((firstWeekday - 1 + dayCount + 6) ~/ 7) * 7;
    final monthLabel = '${_months[month.month - 1]} de ${month.year}';

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 940),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
          children: [
            Text('Calendario', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 12),
            GlassPanel(
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Mes anterior',
                          onPressed: () => changeMonth(-1),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Expanded(
                          child: Text(
                            monthLabel,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Mes siguiente',
                          onPressed: () => changeMonth(1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        for (final weekday in const [
                          'L',
                          'M',
                          'X',
                          'J',
                          'V',
                          'S',
                          'D',
                        ])
                          Expanded(child: Center(child: Text(weekday))),
                      ],
                    ),
                    for (var start = 0; start < cellCount; start += 7)
                      Row(
                        children: [
                          for (var offset = 0; offset < 7; offset++)
                            Expanded(
                              child: dayCell(
                                start + offset + 2 - firstWeekday,
                                dayCount,
                                today,
                                datesWithServices,
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(
                    selected == null
                        ? 'Servicios del mes'
                        : 'Servicios del ${selected!.day}',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                if (selected != null)
                  TextButton(
                    onPressed: () => setState(() => selected = null),
                    child: const Text('Ver mes'),
                  ),
              ],
            ),
            if (visible.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('No hay servicios programados para este período.'),
              ),
            for (final entry in visible) appointment(entry.row, entry.date),
            const SizedBox(height: 16),
            Text('Por programar', style: theme.textTheme.titleLarge),
            if (unscheduled.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('No hay solicitudes aceptadas sin horario.'),
              ),
            for (final row in unscheduled) appointment(row, null),
          ],
        ),
      ),
    );
  }

  Widget dayCell(
    int day,
    int dayCount,
    DateTime today,
    Set<int> datesWithServices,
  ) {
    if (day < 1 || day > dayCount) return const SizedBox(height: 42);
    final date = DateTime(month.year, month.month, day);
    final active = DateUtils.isSameDay(date, selected);
    final hasServices = datesWithServices.contains(day);
    return SizedBox(
      height: 46,
      child: TextButton(
        style: TextButton.styleFrom(
          padding: EdgeInsets.zero,
          foregroundColor: active
              ? Theme.of(context).colorScheme.onPrimary
              : null,
          backgroundColor: active
              ? Theme.of(context).colorScheme.primary
              : null,
        ),
        onPressed: () => setState(() => selected = active ? null : date),
        child: Semantics(
          selected: active,
          label:
              '$day de ${_months[month.month - 1]}${hasServices ? ', con servicios' : ''}',
          excludeSemantics: true,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$day',
                style: DateUtils.isSameDay(date, today)
                    ? const TextStyle(fontWeight: FontWeight.bold)
                    : null,
              ),
              Icon(hasServices ? Icons.circle : null, size: 5),
            ],
          ),
        ),
      ),
    );
  }

  Widget appointment(RecordData row, DateTime? date) {
    final service = row['services'] as Map;
    final incoming = service['professional_id'] == widget.userId;
    final completed = row['status'] == 'completed';
    final preferred = row['preferred_time'] as String? ?? '';
    final proposed = DateTime.tryParse(row['proposed_at'] as String? ?? '')
        ?.toLocal();
    return Card(
      child: ExpansionTile(
        key: ValueKey(row['id']),
        leading: Icon(
          date == null ? Icons.event_outlined : Icons.event_available_outlined,
        ),
        title: Text(service['title'] as String),
        subtitle: Text(
          [
            incoming ? 'Como proveedor' : 'Como cliente',
            if (date != null) calendarAppointmentLabel(date),
            if (completed) 'Completada',
          ].join(' · '),
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          Text(row['description'] as String),
          if (preferred.isNotEmpty) Text('Horario preferido: $preferred'),
          if (proposed != null)
            Text('Por confirmar: ${calendarAppointmentLabel(proposed)}'),
          if (incoming && !completed && row['started_at'] == null)
            TextButton(
              onPressed: widget.onSchedule == null
                  ? null
                  : () => widget.onSchedule!(row),
              child: Text(date == null ? 'Programar' : 'Reprogramar'),
            ),
        ],
      ),
    );
  }
}
