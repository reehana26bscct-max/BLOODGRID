import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../domain/health_reading.dart';

class CaregiverService {
  CaregiverService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  String get _uid {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('Sign in before managing caregiver access.');
    return uid;
  }

  Future<String> createInvite({required String ownerName}) async {
    final ownerUid = _uid;
    final code = List<int>.generate(32, (_) => Random.secure().nextInt(256))
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    await _firestore.collection('caregiver_invites').doc(code).set({
      'ownerUid': ownerUid,
      'ownerName': ownerName,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return code;
  }

  Future<void> acceptInvite(String code) async {
    final caregiverUid = _uid;
    final inviteRef = _firestore.collection('caregiver_invites').doc(code.trim());
    final invite = await inviteRef.get();
    final data = invite.data();
    if (!invite.exists || data == null || data['status'] != 'pending') {
      throw StateError('This invitation is invalid or has already been used.');
    }
    final ownerUid = data['ownerUid'] as String;
    if (ownerUid == caregiverUid) {
      throw StateError('You cannot link your own account as a caregiver.');
    }
    final linkRef = _firestore.collection('caregiver_links').doc('${ownerUid}_$caregiverUid');
    final batch = _firestore.batch();
    batch.update(inviteRef, {'caregiverUid': caregiverUid, 'status': 'accepted'});
    batch.set(linkRef, {
      'ownerUid': ownerUid,
      'caregiverUid': caregiverUid,
      'inviteToken': code.trim(),
      'canViewReadings': true,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<List<CaregiverLink>> getLinks() async {
    final uid = _uid;
    final results = await Future.wait([
      _firestore.collection('caregiver_links').where('caregiverUid', isEqualTo: uid).get(),
      _firestore.collection('caregiver_links').where('ownerUid', isEqualTo: uid).get(),
    ]);
    final links = <String, CaregiverLink>{};
    for (final query in results) {
      for (final document in query.docs) {
        links[document.id] = CaregiverLink.fromDocument(document);
      }
    }
    return links.values.toList();
  }

  Future<SharedHealthRecord> readSenior(String ownerUid) async {
    final userRef = _firestore.collection('users').doc(ownerUid);
    final profile = await userRef.get();
    final readingDocuments = await userRef.collection('readings').get();
    final seniorProfile = profile.exists
        ? SeniorProfile.fromJson(profile.data()!)
        : const SeniorProfile();
    final readings = readingDocuments.docs
        .map((document) => HealthReading.fromJson(document.data()))
        .toList()
      ..sort((a, b) => b.measuredAt.compareTo(a.measuredAt));
    return SharedHealthRecord(profile: seniorProfile, readings: readings);
  }

  Future<void> revoke(CaregiverLink link) async {
    if (link.ownerUid != _uid) {
      throw StateError('Only the senior can change this caregiver’s reading access.');
    }
    await _firestore.collection('caregiver_links').doc(link.id).delete();
  }

  Future<void> unlink(CaregiverLink link) async {
    if (link.caregiverUid != _uid) {
      throw StateError('Only the linked caregiver can unlink this senior.');
    }
    await _firestore.collection('caregiver_links').doc(link.id).delete();
  }
}

class SharedHealthRecord {
  const SharedHealthRecord({required this.profile, required this.readings});
  final SeniorProfile profile;
  final List<HealthReading> readings;
}

class CaregiverLink {
  const CaregiverLink({
    required this.id,
    required this.ownerUid,
    required this.caregiverUid,
    required this.canViewReadings,
  });

  final String id;
  final String ownerUid;
  final String caregiverUid;
  final bool canViewReadings;

  factory CaregiverLink.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    return CaregiverLink(
      id: document.id,
      ownerUid: data['ownerUid'] as String,
      caregiverUid: data['caregiverUid'] as String,
      canViewReadings: data['canViewReadings'] as bool? ?? false,
    );
  }
}
