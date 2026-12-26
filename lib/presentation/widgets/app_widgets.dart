import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/health_reading.dart';

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {this.action, super.key});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      ?action,
    ],
  );
}

class MetricCard extends StatelessWidget {
  const MetricCard({
    required this.type,
    required this.reading,
    required this.onTap,
    super.key,
  });
  final ReadingType type;
  final HealthReading? reading;
  final VoidCallback onTap;

  IconData get _icon => switch (type) {
    ReadingType.bloodPressure => Icons.favorite_rounded,
    ReadingType.glucose => Icons.water_drop_rounded,
    ReadingType.heartRate => Icons.monitor_heart_rounded,
    ReadingType.spo2 => Icons.air_rounded,
    ReadingType.temperature => Icons.thermostat_rounded,
    ReadingType.weight => Icons.monitor_weight_rounded,
  };

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(22),
    onTap: onTap,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(color: AppTheme.paleBlue, shape: BoxShape.circle),
                  child: Icon(_icon, color: AppTheme.blue, size: 21),
                ),
                const Spacer(),
                const Icon(Icons.add_circle_outline, color: AppTheme.muted, size: 20),
              ],
            ),
            const SizedBox(height: 12),
            Text(type.shortLabel, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted)),
            const SizedBox(height: 3),
            Text(
              reading == null ? '--' : '${reading!.displayValue} ${reading!.unit}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 17),
            ),
          ],
        ),
      ),
    ),
  );
}

class ReadingTile extends StatelessWidget {
  const ReadingTile({required this.reading, this.onDelete, super.key});
  final HealthReading reading;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      leading: CircleAvatar(
        backgroundColor: AppTheme.paleBlue,
        child: Icon(_iconFor(reading.type), color: AppTheme.blue),
      ),
      title: Text(reading.type.label, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(
        '${_formatDate(reading.measuredAt)}${reading.note.isEmpty ? '' : '  ·  ${reading.note}'}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${reading.displayValue} ${reading.unit}',
            style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.navy),
          ),
          if (onDelete != null)
            IconButton(
              tooltip: 'Delete reading',
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, color: AppTheme.muted),
            ),
        ],
      ),
    ),
  );
}

IconData _iconFor(ReadingType type) => switch (type) {
  ReadingType.bloodPressure => Icons.favorite_rounded,
  ReadingType.glucose => Icons.water_drop_rounded,
  ReadingType.heartRate => Icons.monitor_heart_rounded,
  ReadingType.spo2 => Icons.air_rounded,
  ReadingType.temperature => Icons.thermostat_rounded,
  ReadingType.weight => Icons.monitor_weight_rounded,
};

String _formatDate(DateTime date) {
  final local = date.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final suffix = local.hour < 12 ? 'AM' : 'PM';
  return '${local.day}/${local.month}/${local.year} · $hour:$minute $suffix';
}

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({required this.profile, this.size = 46, super.key});
  final SeniorProfile profile;
  final double size;

  @override
  Widget build(BuildContext context) {
    final path = profile.photoPath;
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: AppTheme.paleBlue,
      foregroundImage: profile.photoUrl.isNotEmpty
          ? NetworkImage(profile.photoUrl)
          : path.isNotEmpty && File(path).existsSync()
          ? FileImage(File(path))
          : null,
      child: Icon(Icons.person_rounded, color: AppTheme.blue, size: size * .58),
    );
  }
}

class DateRangeSelector extends StatefulWidget {
  const DateRangeSelector({required this.onChanged, super.key});
  final ValueChanged<DateTimeRange> onChanged;

  @override
  State<DateRangeSelector> createState() => _DateRangeSelectorState();
}

class _DateRangeSelectorState extends State<DateRangeSelector> {
  String _selected = 'Week';
  DateTimeRange? _customRange;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _emit();
    });
  }

  void _emit() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final range = switch (_selected) {
      'Today' => DateTimeRange(start: today, end: today.add(const Duration(days: 1))),
      'Month' => DateTimeRange(start: today.subtract(const Duration(days: 29)), end: today.add(const Duration(days: 1))),
      'Custom' => DateTimeRange(
        start: DateTime(_customRange!.start.year, _customRange!.start.month, _customRange!.start.day),
        end: DateTime(_customRange!.end.year, _customRange!.end.month, _customRange!.end.day).add(const Duration(days: 1)),
      ),
      _ => DateTimeRange(start: today.subtract(const Duration(days: 6)), end: today.add(const Duration(days: 1))),
    };
    widget.onChanged(range);
  }

  Future<void> _selectCustomRange() async {
    final today = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: today,
      initialDateRange: _customRange ?? DateTimeRange(start: today.subtract(const Duration(days: 6)), end: today),
    );
    if (range == null) return;
    setState(() {
      _selected = 'Custom';
      _customRange = range;
    });
    _emit();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final option in const ['Today', 'Week', 'Month'])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(option),
              selected: _selected == option,
              onSelected: (_) => setState(() {
                _selected = option;
                _emit();
              }),
            ),
          ),
        ActionChip(
          avatar: const Icon(Icons.date_range, size: 18),
          label: Text(_selected == 'Custom' ? 'Custom ✓' : 'Custom'),
          onPressed: _selectCustomRange,
        ),
      ],
    ),
  );
}

List<HealthReading> filterReadingsByRange(
  List<HealthReading> readings,
  DateTimeRange range,
) =>
    readings
        .where((reading) =>
            !reading.measuredAt.isBefore(range.start) &&
            reading.measuredAt.isBefore(range.end))
        .toList()
      ..sort((a, b) => b.measuredAt.compareTo(a.measuredAt));
