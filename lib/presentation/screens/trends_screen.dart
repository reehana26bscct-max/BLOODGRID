import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../domain/health_reading.dart';
import '../widgets/app_widgets.dart';

class TrendsScreen extends StatefulWidget {
  const TrendsScreen({required this.readings, super.key});
  final List<HealthReading> readings;

  @override
  State<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends State<TrendsScreen> {
  ReadingType _type = ReadingType.bloodPressure;
  DateTimeRange? _range;

  @override
  Widget build(BuildContext context) {
    final selected = widget.readings.where((reading) {
      if (reading.type != _type) return false;
      if (_range != null &&
          (reading.measuredAt.isBefore(_range!.start) ||
              !reading.measuredAt.isBefore(_range!.end))) {
        return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));
    final chartReadings = selected.isEmpty
        ? selected
        : selected.where((reading) => reading.unit == selected.last.unit).toList();
    final values = chartReadings.map((reading) => reading.value).toList();
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          sliver: SliverList.list(
            children: [
              Text('Health trends', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 6),
              const Text('Notice patterns in your measurements over time.', style: TextStyle(color: AppTheme.muted)),
              const SizedBox(height: 19),
              DropdownButtonFormField<ReadingType>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Measurement', prefixIcon: Icon(Icons.insights)),
                items: ReadingType.values
                    .map((type) => DropdownMenuItem(value: type, child: Text(type.label)))
                    .toList(),
                onChanged: (value) => setState(() => _type = value!),
              ),
              const SizedBox(height: 14),
              DateRangeSelector(onChanged: (value) => setState(() => _range = value)),
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_type.label, style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text(
                        '${chartReadings.length} readings · ${chartReadings.isEmpty ? _type.unit : chartReadings.last.unit}'
                        '${chartReadings.length < selected.length ? ' · same unit only' : ''}',
                        style: const TextStyle(color: AppTheme.muted),
                      ),
                      const SizedBox(height: 16),
                      if (chartReadings.length < 2)
                        const SizedBox(
                          height: 220,
                          child: Center(child: Text('Add at least two readings to see a trend.')),
                        )
                      else
                        SizedBox(
                          height: 220,
                          child: LineChart(
                            LineChartData(
                              minX: 0,
                              maxX: (chartReadings.length - 1).toDouble(),
                              minY: _minY(chartReadings, values),
                              maxY: _maxY(chartReadings, values),
                              gridData: FlGridData(
                                show: true,
                                drawVerticalLine: false,
                                getDrawingHorizontalLine: (_) =>
                                    const FlLine(color: Color(0xFFE9EFF5), strokeWidth: 1),
                              ),
                              borderData: FlBorderData(show: false),
                              titlesData: FlTitlesData(
                                topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(showTitles: true, reservedSize: 36),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 32,
                                    interval: (chartReadings.length / 3)
                                        .clamp(1, chartReadings.length)
                                        .toDouble(),
                                    getTitlesWidget: (value, meta) {
                                      final index = value.round();
                                      if (index < 0 || index >= chartReadings.length) {
                                        return const SizedBox.shrink();
                                      }
                                      final measuredAt = chartReadings[index].measuredAt.toLocal();
                                      return SideTitleWidget(
                                        meta: meta,
                                        child: Text(
                                          '${measuredAt.day}/${measuredAt.month}',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            color: AppTheme.muted,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              lineBarsData: [
                                LineChartBarData(
                                  spots: [
                                    for (var index = 0; index < chartReadings.length; index++)
                                      FlSpot(index.toDouble(), chartReadings[index].value),
                                  ],
                                  isCurved: true,
                                  color: AppTheme.blue,
                                  barWidth: 3,
                                  dotData: const FlDotData(show: true),
                                  belowBarData: BarAreaData(
                                    show: true,
                                    color: AppTheme.blue.withValues(alpha: .10),
                                  ),
                                ),
                                if (_type == ReadingType.bloodPressure &&
                                    chartReadings.any((reading) => reading.secondaryValue != null))
                                  LineChartBarData(
                                    spots: [
                                      for (var index = 0; index < chartReadings.length; index++)
                                        FlSpot(index.toDouble(), chartReadings[index].secondaryValue ?? 0),
                                    ],
                                    isCurved: true,
                                    color: AppTheme.mint,
                                    barWidth: 2.5,
                                    dotData: const FlDotData(show: true),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      if (selected.isNotEmpty) ...[
                        const SizedBox(height: 13),
                        Row(
                          children: [
                            const Icon(Icons.circle, size: 10, color: AppTheme.blue),
                            const SizedBox(width: 6),
                            Text(_type == ReadingType.bloodPressure ? 'Systolic' : 'Reading'),
                            if (_type == ReadingType.bloodPressure) ...[
                              const SizedBox(width: 16),
                              const Icon(Icons.circle, size: 10, color: AppTheme.mint),
                              const SizedBox(width: 6),
                              const Text('Diastolic'),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (values.isNotEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(
                      children: [
                        _Stat(label: 'Latest', value: '${selected.last.displayValue} ${selected.last.unit}'),
                        _Stat(label: 'Average', value: '${_average(values)} ${_type.unit}'),
                        _Stat(label: 'Records', value: '${selected.length}'),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              const Text(
                'Charts show recorded values only. Consult a healthcare professional to interpret them.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppTheme.muted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }

  double _minY(List<HealthReading> readings, List<double> values) {
    var minimum = values.reduce((a, b) => a < b ? a : b);
    if (_type == ReadingType.bloodPressure) {
      for (final reading in readings) {
        final lower = reading.secondaryValue;
        if (lower != null && lower < minimum) minimum = lower;
      }
    }
    return (minimum * .85).floorToDouble();
  }

  double _maxY(List<HealthReading> readings, List<double> values) {
    var maximum = values.reduce((a, b) => a > b ? a : b);
    if (_type == ReadingType.bloodPressure) {
      for (final reading in readings) {
        if (reading.secondaryValue != null && reading.secondaryValue! > maximum) {
          maximum = reading.secondaryValue!;
        }
      }
    }
    return (maximum * 1.15).ceilToDouble();
  }

  String _average(List<double> values) {
    final average = values.reduce((a, b) => a + b) / values.length;
    return average.toStringAsFixed(_type == ReadingType.weight || _type == ReadingType.temperature ? 1 : 0);
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
        const SizedBox(height: 5),
        Text(value, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
      ],
    ),
  );
}
