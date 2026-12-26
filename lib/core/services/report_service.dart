import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../domain/health_reading.dart';

class ReportService {
  static Future<void> share(List<HealthReading> readings, SeniorProfile profile) async {
    final document = pw.Document();
    final grouped = <ReadingType, List<HealthReading>>{
      for (final type in ReadingType.values)
        type: readings.where((reading) => reading.type == type).toList()
          ..sort((a, b) => a.measuredAt.compareTo(b.measuredAt)),
    };
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Text(
            'BLOODGRID Health Report',
            style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Text('Profile: ${profile.name.isEmpty ? 'Personal health record' : profile.name}'),
          pw.Text('Generated: ${DateTime.now().toLocal()}'),
          pw.SizedBox(height: 20),
          for (final entry in grouped.entries.where((entry) => entry.value.isNotEmpty))
            for (final unitGroup in _groupByUnit(entry.value).entries) ...[
              pw.Text(
                '${entry.key.label} (${unitGroup.key})',
                style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 8),
              pw.Container(
                height: 46,
                padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    for (final reading in unitGroup.value.take(14))
                      pw.Expanded(
                        child: pw.Container(
                          margin: const pw.EdgeInsets.symmetric(horizontal: 2),
                          height: _chartHeight(unitGroup.value, reading),
                          color: PdfColors.blue300,
                        ),
                      ),
                  ],
                ),
              ),
              pw.SizedBox(height: 8),
              pw.TableHelper.fromTextArray(
                headers: const ['Date and time', 'Reading', 'Unit', 'Note'],
                data: [
                  for (final reading in unitGroup.value.reversed)
                    [
                      reading.measuredAt.toLocal().toString().substring(0, 16),
                      reading.displayValue,
                      reading.unit,
                      reading.note,
                    ],
                ],
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                headerDecoration: const pw.BoxDecoration(color: PdfColors.blue50),
                cellPadding: const pw.EdgeInsets.all(6),
              ),
              pw.SizedBox(height: 16),
            ],
          pw.SizedBox(height: 8),
          pw.Text(
            'For personal tracking only. This report is not a diagnosis or a substitute for professional medical advice.',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ],
      ),
    );
    await Printing.sharePdf(
      bytes: await document.save(),
      filename: 'bloodgrid-health-report.pdf',
      subject: 'BLOODGRID health report',
    );
  }
}

Map<String, List<HealthReading>> _groupByUnit(List<HealthReading> readings) {
  final groups = <String, List<HealthReading>>{};
  for (final reading in readings) {
    groups.putIfAbsent(reading.unit, () => []).add(reading);
  }
  return groups;
}

double _chartHeight(List<HealthReading> readings, HealthReading reading) {
  final values = readings.map((item) => item.value);
  final minimum = values.reduce((a, b) => a < b ? a : b);
  final maximum = values.reduce((a, b) => a > b ? a : b);
  if (minimum == maximum) return 27;
  return 12 + ((reading.value - minimum) / (maximum - minimum) * 30);
}
