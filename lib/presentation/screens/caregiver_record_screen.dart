import 'package:material_ui/material_ui.dart';

import '../../core/services/caregiver_service.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/health_reading.dart';
import '../widgets/app_widgets.dart';
import 'trends_screen.dart';

class CaregiverRecordScreen extends StatefulWidget {
  const CaregiverRecordScreen({required this.ownerUid, super.key});
  final String ownerUid;

  @override
  State<CaregiverRecordScreen> createState() => _CaregiverRecordScreenState();
}

class _CaregiverRecordScreenState extends State<CaregiverRecordScreen> {
  SharedHealthRecord? _record;
  Object? _error;
  bool _loading = true;
  int _tab = 0;
  DateTimeRange? _range;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final record = await CaregiverService().readSenior(widget.ownerUid);
      if (mounted) setState(() => _record = record);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _record?.profile ?? const SeniorProfile();
    final readings = _record?.readings ?? const <HealthReading>[];
    final filtered = _range == null
        ? readings
        : filterReadingsByRange(readings, _range!);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(profile.name.isEmpty ? 'Shared health record' : profile.name),
          bottom: TabBar(
            onTap: (index) => setState(() => _tab = index),
            tabs: const [
              Tab(text: 'Readings'),
              Tab(text: 'Trends'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? _loadError(context)
            : _tab == 0
            ? _readingHistory(filtered)
            : TrendsScreen(readings: readings),
      ),
    );
  }

  Widget _loadError(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_outlined, color: AppTheme.blue, size: 42),
          const SizedBox(height: 12),
          const Text('Could not load this shared health record.', textAlign: TextAlign.center),
          const SizedBox(height: 6),
          Text('$_error', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted)),
          const SizedBox(height: 12),
          FilledButton(onPressed: _load, child: const Text('Try again')),
        ],
      ),
    ),
  );

  Widget _readingHistory(List<HealthReading> readings) => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      const Text(
        'Read-only caregiver access',
        style: TextStyle(color: AppTheme.muted),
      ),
      const SizedBox(height: 12),
      DateRangeSelector(onChanged: (range) => setState(() => _range = range)),
      const SizedBox(height: 12),
      Text(
        '${readings.length} shared ${readings.length == 1 ? 'reading' : 'readings'}',
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 9),
      if (readings.isEmpty)
        const Card(
          child: Padding(
            padding: EdgeInsets.all(18),
            child: Text('No shared readings in this period.'),
          ),
        )
      else
        for (final reading in readings) ReadingTile(reading: reading),
    ],
  );
}
