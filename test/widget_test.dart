import 'package:flutter_test/flutter_test.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:bloodgrid/app/bloodgrid_app.dart';
import 'package:bloodgrid/core/services/health_repository.dart';
import 'package:bloodgrid/core/theme/app_theme.dart';
import 'package:bloodgrid/domain/health_reading.dart';
import 'package:bloodgrid/presentation/screens/reading_entry_screen.dart';
import 'package:bloodgrid/presentation/screens/auth_screen.dart';
import 'package:bloodgrid/presentation/screens/history_screen.dart';
import 'package:bloodgrid/presentation/screens/profile_screen.dart';
import 'package:bloodgrid/presentation/screens/trends_screen.dart';
import 'package:bloodgrid/presentation/widgets/app_widgets.dart';

void main() {
  test('health readings survive JSON serialization with units and time', () {
    final reading = HealthReading(
      id: 'reading-1',
      type: ReadingType.bloodPressure,
      value: 128,
      secondaryValue: 79,
      unit: 'mmHg',
      measuredAt: DateTime(2026, 12, 26, 8, 30),
      note: 'Before breakfast',
    );

    final decoded = HealthReading.fromJson(reading.toJson());

    expect(decoded.displayValue, '128/79');
    expect(decoded.unit, 'mmHg');
    expect(decoded.measuredAt, reading.measuredAt);
    expect(decoded.note, 'Before breakfast');
  });

  test('date filters exclude readings outside the selected period', () {
    final now = DateTime.now();
    final recent = HealthReading(
      id: 'recent',
      type: ReadingType.heartRate,
      value: 72,
      unit: 'BPM',
      measuredAt: now.subtract(const Duration(days: 2)),
    );
    final old = HealthReading(
      id: 'old',
      type: ReadingType.heartRate,
      value: 70,
      unit: 'BPM',
      measuredAt: now.subtract(const Duration(days: 20)),
    );
    final range = DateTimeRange(
      start: DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)),
      end: DateTime(now.year, now.month, now.day).add(const Duration(days: 1)),
    );

    expect(filterReadingsByRange([old, recent], range).map((item) => item.id).toList(), ['recent']);
  });

  testWidgets('blood pressure entry validates both values', (tester) async {
    final repository = MemoryHealthRepository();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: ReadingEntryScreen(
        type: ReadingType.bloodPressure,
        repository: repository,
      ),
    ));

    await tester.tap(find.text('Save reading'));
    await tester.pump();

    expect(find.text('Enter a number greater than zero.'), findsOneWidget);
    expect(await repository.getReadings(), isEmpty);
  });

  testWidgets('a valid blood pressure reading is saved with both values', (tester) async {
    final repository = MemoryHealthRepository();
    await tester.pumpWidget(MaterialApp(
      home: ReadingEntryScreen(
        type: ReadingType.bloodPressure,
        repository: repository,
      ),
    ));

    await tester.enterText(find.byType(TextFormField).at(0), '120');
    await tester.enterText(find.byType(TextFormField).at(1), '80');
    await tester.tap(find.text('Save reading'));
    await tester.pump();

    final saved = await repository.getReadings();
    expect(saved, hasLength(1));
    expect(saved.single.displayValue, '120/80');
  });

  testWidgets('sign-in form validates missing credentials before calling Firebase', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: AuthScreen(
        firebaseReady: false,
        onGuest: () {},
        onAuthenticated: () async {},
      ),
    ));

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();

    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
  });

  testWidgets('trends view renders an interactive chart for recorded readings', (tester) async {
    final now = DateTime.now();
    final readings = [
      HealthReading(
        id: 'one',
        type: ReadingType.bloodPressure,
        value: 118,
        secondaryValue: 76,
        unit: 'mmHg',
        measuredAt: now.subtract(const Duration(days: 1)),
      ),
      HealthReading(
        id: 'two',
        type: ReadingType.bloodPressure,
        value: 126,
        secondaryValue: 80,
        unit: 'mmHg',
        measuredAt: now,
      ),
    ];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: TrendsScreen(readings: readings)),
    ));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byType(LineChart));
    expect(find.byType(LineChart), findsOneWidget);
    expect(find.text('2 readings · mmHg'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('history and profile screens render local health information', (tester) async {
    final reading = HealthReading(
      id: 'history-1',
      type: ReadingType.glucose,
      value: 104,
      unit: 'mg/dL',
      measuredAt: DateTime.now(),
    );
    final repository = MemoryHealthRepository()..readings.add(reading);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HistoryScreen(
          readings: [reading],
          onDelete: (_) {},
          onAdd: (_) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Reading history'), findsOneWidget);
    expect(find.text('104 mg/dL'), findsOneWidget);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ProfileScreen(
          profile: const SeniorProfile(name: 'Sam'),
          readings: [reading],
          guest: true,
          firebaseReady: false,
          repository: repository,
          onProfileChanged: () async {},
          onCloudSyncRequested: () {},
          onLogout: () {},
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Your profile'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Caregiver access'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Caregiver access'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('new users can continue in local mode and open the dashboard', (tester) async {
    final repository = MemoryHealthRepository();
    await tester.pumpWidget(BloodgridApp(
      repository: repository,
      firebaseReady: false,
    ));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();

    expect(find.text('Your daily health, together'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Welcome back'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue on this device'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue on this device'));
    await tester.pump();
    await tester.pump();

    expect(find.textContaining('Good day,'), findsOneWidget);
    expect(find.text('Quick check-in'), findsOneWidget);

    await tester.tap(find.text('Readings'));
    await tester.pumpAndSettle();
    expect(find.text('Reading history'), findsOneWidget);

    await tester.tap(find.text('Trends'));
    await tester.pumpAndSettle();
    expect(find.text('Health trends'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Your profile'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Exit local mode'),
      300,
      scrollable: find.descendant(
        of: find.byType(ProfileScreen),
        matching: find.byType(Scrollable),
      ).first,
    );
    await tester.tap(find.text('Exit local mode'));
    await tester.pumpAndSettle();
    expect(find.text('Welcome back'), findsOneWidget);
  });
}
