import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/health_reading.dart';
import '../widgets/app_widgets.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    required this.readings,
    required this.profile,
    required this.onAdd,
    required this.onViewHistory,
    super.key,
  });
  final List<HealthReading> readings;
  final SeniorProfile profile;
  final ValueChanged<ReadingType> onAdd;
  final VoidCallback onViewHistory;

  HealthReading? _latest(ReadingType type) {
    for (final reading in readings) {
      if (reading.type == type) return reading;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final name = profile.name.trim().isEmpty ? 'there' : profile.name.trim().split(' ').first;
    final thisWeek = readings.where((reading) {
      final start = DateTime.now().subtract(const Duration(days: 7));
      return reading.measuredAt.isAfter(start);
    }).length;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 15, 20, 28),
          sliver: SliverList.list(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Good day, $name', style: Theme.of(context).textTheme.headlineMedium),
                        const SizedBox(height: 4),
                        const Text('A little check-in goes a long way.', style: TextStyle(color: AppTheme.muted)),
                      ],
                    ),
                  ),
                  ProfileAvatar(profile: profile),
                ],
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  gradient: const LinearGradient(
                    colors: [AppTheme.navy, Color(0xFF1E68A9)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Your health snapshot', style: TextStyle(color: Colors.white70)),
                          const SizedBox(height: 9),
                          Text(
                            '$thisWeek ${thisWeek == 1 ? 'reading' : 'readings'} this week',
                            style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 8),
                          const Text('Your readings are personal. Share them with your care team when you choose.',
                              style: TextStyle(color: Color(0xFFDCEBFA), height: 1.4)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Icon(Icons.favorite_rounded, color: Color(0xFF9BD9FF), size: 42),
                  ],
                ),
              ),
              const SizedBox(height: 25),
              SectionHeading(
                'Quick check-in',
                action: TextButton.icon(
                  onPressed: () => onAdd(ReadingType.bloodPressure),
                  icon: const Icon(Icons.add, size: 19),
                  label: const Text('Add'),
                ),
              ),
              const SizedBox(height: 11),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.35,
                children: [
                  for (final type in ReadingType.values)
                    MetricCard(
                      type: type,
                      reading: _latest(type),
                      onTap: () => onAdd(type),
                    ),
                ],
              ),
              const SizedBox(height: 25),
              SectionHeading(
                'Recent readings',
                action: TextButton(onPressed: onViewHistory, child: const Text('See all')),
              ),
              const SizedBox(height: 10),
              if (readings.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        const Icon(Icons.monitor_heart_outlined, color: AppTheme.blue, size: 35),
                        const SizedBox(height: 9),
                        const Text('Your readings will appear here'),
                        const SizedBox(height: 5),
                        const Text('Add a measurement whenever you’re ready.', style: TextStyle(color: AppTheme.muted)),
                        const SizedBox(height: 13),
                        OutlinedButton.icon(
                          onPressed: () => onAdd(ReadingType.bloodPressure),
                          icon: const Icon(Icons.add),
                          label: const Text('Record first reading'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (final reading in readings.take(3)) ReadingTile(reading: reading),
              const SizedBox(height: 12),
              const Text(
                'BLOODGRID supports personal tracking and does not provide diagnoses or treatment advice.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
