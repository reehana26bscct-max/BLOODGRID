import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/health_reading.dart';

abstract interface class HealthRepository {
  Future<List<HealthReading>> getReadings();
  Future<void> saveReading(HealthReading reading);
  Future<void> deleteReading(String id);
  Future<SeniorProfile> getProfile();
  Future<void> saveProfile(SeniorProfile profile);
  Future<bool> getOnboardingComplete();
  Future<void> setOnboardingComplete();
  Future<void> sync();
}

class SecureHealthRepository implements HealthRepository {
  SecureHealthRepository({required this.firebaseReady, FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final bool firebaseReady;
  final FlutterSecureStorage _storage;
  static const _onboardingKey = 'onboarding_complete';

  @override
  Future<List<HealthReading>> getReadings() async {
    final stored = await _storage.read(key: _readingsKey);
    if (stored == null || stored.isEmpty) return [];
    final readings = HealthReading.decodeList(stored);
    readings.sort((a, b) => b.measuredAt.compareTo(a.measuredAt));
    return readings;
  }

  @override
  Future<void> saveReading(HealthReading reading) async {
    final readings = await getReadings();
    readings.removeWhere((item) => item.id == reading.id);
    readings.add(reading);
    await _writeReadings(readings);
    final deleted = await _deletedReadingIds();
    deleted.remove(reading.id);
    await _writeDeletedReadingIds(deleted);
  }

  @override
  Future<void> deleteReading(String id) async {
    final readings = await getReadings();
    readings.removeWhere((item) => item.id == id);
    await _writeReadings(readings);
    final deleted = await _deletedReadingIds();
    deleted.add(id);
    await _writeDeletedReadingIds(deleted);
  }

  @override
  Future<SeniorProfile> getProfile() async {
    final stored = await _storage.read(key: _profileKey);
    if (stored == null || stored.isEmpty) return const SeniorProfile();
    return SeniorProfile.fromJson(jsonDecode(stored) as Map<String, Object?>);
  }

  @override
  Future<void> saveProfile(SeniorProfile profile) async {
    await _storage.write(key: _profileKey, value: jsonEncode(profile.toJson()));
  }

  @override
  Future<bool> getOnboardingComplete() async =>
      await _storage.read(key: _onboardingKey) == 'true';

  @override
  Future<void> setOnboardingComplete() async =>
      _storage.write(key: _onboardingKey, value: 'true');

  User? get _currentUser => firebaseReady ? FirebaseAuth.instance.currentUser : null;

  String get _readingsKey => 'health_readings_v1_${_currentUser?.uid ?? 'guest'}';
  String get _profileKey => 'senior_profile_v1_${_currentUser?.uid ?? 'guest'}';
  String get _deletedReadingsKey => 'deleted_readings_v1_${_currentUser?.uid ?? 'guest'}';

  Future<void> _writeReadings(List<HealthReading> readings) => _storage.write(
    key: _readingsKey,
    value: jsonEncode(readings.map((item) => item.toJson()).toList()),
  );

  Future<Set<String>> _deletedReadingIds() async {
    final encoded = await _storage.read(key: _deletedReadingsKey);
    if (encoded == null || encoded.isEmpty) return {};
    return (jsonDecode(encoded) as List<Object?>).cast<String>().toSet();
  }

  Future<void> _writeDeletedReadingIds(Set<String> ids) => _storage.write(
    key: _deletedReadingsKey,
    value: jsonEncode(ids.toList()),
  );

  @override
  Future<void> sync() async {
    final user = _currentUser;
    if (user == null) return;
    final db = FirebaseFirestore.instance;
    final userRef = db.collection('users').doc(user.uid);
    final remoteProfile = await userRef.get(const GetOptions(source: Source.server));
    final localProfile = await getProfile();
    final profile = remoteProfile.exists && _isEmptyProfile(localProfile)
        ? SeniorProfile.fromJson(remoteProfile.data()!)
        : localProfile;
    await _storage.write(key: _profileKey, value: jsonEncode(profile.toJson()));
    await userRef.set(profile.toJson(), SetOptions(merge: true));

    final readingsRef = userRef.collection('readings');
    final remoteReadings = await readingsRef.get(const GetOptions(source: Source.server));
    final merged = <String, HealthReading>{
      for (final document in remoteReadings.docs)
        document.id: HealthReading.fromJson(document.data()),
      for (final reading in await getReadings()) reading.id: reading,
    };
    final deleted = await _deletedReadingIds();
    for (final id in deleted) {
      merged.remove(id);
    }
    await _writeReadings(merged.values.toList());
    final documents = merged.values.toList();
    for (var start = 0; start < documents.length; start += 450) {
      final batch = db.batch();
      for (final reading in documents.skip(start).take(450)) {
        batch.set(readingsRef.doc(reading.id), reading.toJson());
      }
      await batch.commit();
    }
    if (deleted.isNotEmpty) {
      for (var start = 0; start < deleted.length; start += 450) {
        final batch = db.batch();
        for (final id in deleted.skip(start).take(450)) {
          batch.delete(readingsRef.doc(id));
        }
        await batch.commit();
      }
      await _writeDeletedReadingIds({});
    }
  }

  bool _isEmptyProfile(SeniorProfile profile) =>
      profile.name.isEmpty &&
      profile.age.isEmpty &&
      profile.emergencyContact.isEmpty &&
      profile.caregiverName.isEmpty &&
      profile.photoPath.isEmpty &&
      profile.photoUrl.isEmpty &&
      !profile.reminderEnabled;
}

class MemoryHealthRepository implements HealthRepository {
  final List<HealthReading> readings = [];
  SeniorProfile profile = const SeniorProfile();
  bool onboardingComplete = false;

  @override
  Future<List<HealthReading>> getReadings() async =>
      [...readings]..sort((a, b) => b.measuredAt.compareTo(a.measuredAt));

  @override
  Future<void> saveReading(HealthReading reading) async {
    readings.removeWhere((item) => item.id == reading.id);
    readings.add(reading);
  }

  @override
  Future<void> deleteReading(String id) async => readings.removeWhere((item) => item.id == id);

  @override
  Future<SeniorProfile> getProfile() async => profile;

  @override
  Future<void> saveProfile(SeniorProfile value) async => profile = value;

  @override
  Future<bool> getOnboardingComplete() async => onboardingComplete;

  @override
  Future<void> setOnboardingComplete() async => onboardingComplete = true;

  @override
  Future<void> sync() async {}
}

String newReadingId() =>
    '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';

