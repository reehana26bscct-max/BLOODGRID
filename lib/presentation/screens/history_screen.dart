import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/health_reading.dart';
import '../widgets/app_widgets.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    required this.readings,
    required this.onDelete,
    required this.onAdd,
    super.key,
  });
  final List<HealthReading> readings;
  final ValueChanged<String> onDelete;
  final ValueChanged<ReadingType> onAdd;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  ReadingType? _type;
  DateTimeRange? _range;

  @override
  Widget build(BuildContext context) {
    final filtered = widget.readings.where((reading) {
      if (_type != null && reading.type != _type) return false;
      if (_range != null &&
          (reading.measuredAt.isBefore(_range!.start) ||
              !reading.measuredAt.isBefore(_range!.end))) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.measuredAt.compareTo(a.measuredAt));
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          sliver: SliverList.list(
            children: [
              Text('Reading history', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 6),
              const Text('Review and filter your saved health measurements.', style: TextStyle(color: AppTheme.muted)),
              const SizedBox(height: 20),
              DateRangeSelector(onChanged: (value) => setState(() => _range = value)),
              const SizedBox(height: 13),
              DropdownButtonFormField<ReadingType?>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Measurement type', prefixIcon: Icon(Icons.filter_list)),
                items: [
                  const DropdownMenuItem<ReadingType?>(value: null, child: Text('All measurements')),
                  ...ReadingType.values.map((type) =>
                      DropdownMenuItem<ReadingType?>(value: type, child: Text(type.label))),
                ],
                onChanged: (value) => setState(() => _type = value),
              ),
              const SizedBox(height: 17),
              SectionHeading('Showing ${filtered.length} ${filtered.length == 1 ? 'reading' : 'readings'}'),
              const SizedBox(height: 10),
              if (filtered.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      children: [
                        const Icon(Icons.inbox_outlined, color: AppTheme.muted, size: 36),
                        const SizedBox(height: 8),
                        const Text('No readings in this date range.'),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => widget.onAdd(_type ?? ReadingType.bloodPressure),
                          icon: const Icon(Icons.add),
                          label: const Text('Add a measurement'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (final reading in filtered)
                  ReadingTile(
                    reading: reading,
                    onDelete: () => _confirmDelete(context, reading),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _confirmDelete(BuildContext context, HealthReading reading) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this reading?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirm == true) widget.onDelete(reading.id);
  }
}
