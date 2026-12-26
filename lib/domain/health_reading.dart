import 'dart:convert';

enum ReadingType { bloodPressure, glucose, heartRate, spo2, temperature, weight }

extension ReadingTypeDetails on ReadingType {
  String get label => switch (this) {
    ReadingType.bloodPressure => 'Blood pressure',
    ReadingType.glucose => 'Blood glucose',
    ReadingType.heartRate => 'Heart rate',
    ReadingType.spo2 => 'Blood oxygen',
    ReadingType.temperature => 'Temperature',
    ReadingType.weight => 'Weight',
  };

  String get unit => switch (this) {
    ReadingType.bloodPressure => 'mmHg',
    ReadingType.glucose => 'mg/dL',
    ReadingType.heartRate => 'BPM',
    ReadingType.spo2 => '%',
    ReadingType.temperature => '°C',
    ReadingType.weight => 'kg',
  };

  String get shortLabel => switch (this) {
    ReadingType.bloodPressure => 'Pressure',
    ReadingType.glucose => 'Glucose',
    ReadingType.heartRate => 'Heart rate',
    ReadingType.spo2 => 'SpO₂',
    ReadingType.temperature => 'Temp.',
    ReadingType.weight => 'Weight',
  };

  String get iconName => switch (this) {
    ReadingType.bloodPressure => 'favorite',
    ReadingType.glucose => 'water_drop',
    ReadingType.heartRate => 'monitor_heart',
    ReadingType.spo2 => 'air',
    ReadingType.temperature => 'device_thermostat',
    ReadingType.weight => 'scale',
  };
}

class HealthReading {
  const HealthReading({
    required this.id,
    required this.type,
    required this.value,
    this.secondaryValue,
    required this.unit,
    required this.measuredAt,
    this.note = '',
  });

  final String id;
  final ReadingType type;
  final double value;
  final double? secondaryValue;
  final String unit;
  final DateTime measuredAt;
  final String note;

  String get displayValue => type == ReadingType.bloodPressure
      ? '${value.toStringAsFixed(0)}/${(secondaryValue ?? 0).toStringAsFixed(0)}'
      : value.toStringAsFixed(type == ReadingType.weight || type == ReadingType.temperature ? 1 : 0);

  Map<String, Object?> toJson() => {
    'id': id,
    'type': type.name,
    'value': value,
    'secondaryValue': secondaryValue,
    'unit': unit,
    'measuredAt': measuredAt.toIso8601String(),
    'note': note,
  };

  factory HealthReading.fromJson(Map<String, Object?> json) => HealthReading(
    id: json['id']! as String,
    type: ReadingType.values.byName(json['type']! as String),
    value: (json['value']! as num).toDouble(),
    secondaryValue: (json['secondaryValue'] as num?)?.toDouble(),
    unit: json['unit']! as String,
    measuredAt: DateTime.parse(json['measuredAt']! as String),
    note: (json['note'] as String?) ?? '',
  );

  static List<HealthReading> decodeList(String source) =>
      (jsonDecode(source) as List<Object?>)
          .map((item) => HealthReading.fromJson(item! as Map<String, Object?>))
          .toList();
}

class SeniorProfile {
  const SeniorProfile({
    this.name = '',
    this.age = '',
    this.emergencyContact = '',
    this.caregiverName = '',
    this.photoPath = '',
    this.photoUrl = '',
    this.reminderEnabled = false,
    this.reminderTime = '08:00',
  });

  final String name;
  final String age;
  final String emergencyContact;
  final String caregiverName;
  final String photoPath;
  final String photoUrl;
  final bool reminderEnabled;
  final String reminderTime;

  Map<String, Object?> toJson() => {
    'name': name,
    'age': age,
    'emergencyContact': emergencyContact,
    'caregiverName': caregiverName,
    'photoPath': photoPath,
    'photoUrl': photoUrl,
    'reminderEnabled': reminderEnabled,
    'reminderTime': reminderTime,
  };

  factory SeniorProfile.fromJson(Map<String, Object?> json) => SeniorProfile(
    name: (json['name'] as String?) ?? '',
    age: (json['age'] as String?) ?? '',
    emergencyContact: (json['emergencyContact'] as String?) ?? '',
    caregiverName: (json['caregiverName'] as String?) ?? '',
    photoPath: (json['photoPath'] as String?) ?? '',
    photoUrl: (json['photoUrl'] as String?) ?? '',
    reminderEnabled: (json['reminderEnabled'] as bool?) ?? false,
    reminderTime: (json['reminderTime'] as String?) ?? '08:00',
  );
}
