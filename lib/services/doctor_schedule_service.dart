import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:oste/models/doctor_schedule_model.dart';
import 'package:oste/services/user_service.dart';

/// Layanan Real-time Pengelolaan Jadwal Praktik Dokter OsteoCare.
/// Seluruh jadwal diidentifikasi menggunakan Firebase Authentication UID dokter (`users/{uid}`).
class DoctorScheduleService extends ChangeNotifier {
  static final DoctorScheduleService _instance =
      DoctorScheduleService._internal();
  factory DoctorScheduleService() => _instance;

  DoctorScheduleService._internal() {
    startListening();
  }

  final Map<String, DoctorSchedule> _schedules = {};
  StreamSubscription<QuerySnapshot>? _schedulesSubscription;
  StreamSubscription<QuerySnapshot>? _presenceSubscription;
  StreamSubscription<QuerySnapshot>? _usersSubscription;
  bool _isListening = false;

  /// Memulai sinkronisasi real-time seluruh jadwal dokter dari Firestore
  void startListening() {
    if (_isListening) return;
    _isListening = true;

    // 1. Dengarkan dari koleksi 'doctor_presence' (keyed by doctorUid)
    try {
      _presenceSubscription = FirebaseFirestore.instance
          .collection('doctor_presence')
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final rawSchedule = data['schedule'];
          final uid = doc.id;

          if (rawSchedule != null && rawSchedule is Map) {
            final schedule = DoctorSchedule.fromMap(
              rawSchedule,
              defaultId: uid,
            );
            _schedules[uid] = schedule.copyWith(doctorId: uid);
            if (schedule.doctorId.isNotEmpty) {
              _schedules[schedule.doctorId] = schedule;
            }
          }
        }
        notifyListeners();
      }, onError: (e) {
        debugPrint('[DoctorScheduleService] Error listener doctor_presence: $e');
      });
    } catch (e) {
      debugPrint('[DoctorScheduleService] Gagal subscribe doctor_presence: $e');
    }

    // 2. Dengarkan dari koleksi 'doctor_schedules' (keyed by doctorUid)
    try {
      _schedulesSubscription = FirebaseFirestore.instance
          .collection('doctor_schedules')
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
        for (final doc in snapshot.docs) {
          final schedule = DoctorSchedule.fromFirestore(doc);
          _schedules[doc.id] = schedule;
          if (schedule.doctorId.isNotEmpty) {
            _schedules[schedule.doctorId] = schedule;
          }
        }
        notifyListeners();
      }, onError: (e) {
        debugPrint(
            '[DoctorScheduleService] Note: doctor_schedules fallback to presence: $e');
      });
    } catch (e) {
      debugPrint(
          '[DoctorScheduleService] Gagal subscribe doctor_schedules: $e');
    }

    // 3. Dengarkan jadwal dari koleksi 'users' untuk user dengan role == 'doctor'
    try {
      _usersSubscription = FirebaseFirestore.instance
          .collection('users')
          .where('role', isEqualTo: 'doctor')
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final rawSchedule = data['schedule'];
          final uid = doc.id;

          if (rawSchedule != null && rawSchedule is Map) {
            final schedule = DoctorSchedule.fromMap(
              rawSchedule,
              defaultId: uid,
            );
            _schedules[uid] = schedule.copyWith(doctorId: uid);
          } else {
            final bool? isPracticeActive = data['isPracticeActive'] as bool?;
            if (isPracticeActive != null && _schedules.containsKey(uid)) {
              _schedules[uid] = _schedules[uid]!.copyWith(
                isActive: isPracticeActive,
              );
            }
          }
        }
        notifyListeners();
      }, onError: (e) {
        debugPrint('[DoctorScheduleService] users listener note: $e');
      });
    } catch (e) {
      debugPrint('[DoctorScheduleService] Gagal subscribe users: $e');
    }
  }

  /// Mengambil jadwal praktik dokter berdasarkan UID Firebase dokter
  DoctorSchedule getSchedule(String doctorUid, {String? fallbackDoctorName}) {
    if (doctorUid.isNotEmpty && _schedules.containsKey(doctorUid)) {
      return _schedules[doctorUid]!;
    }

    final currentUser = UserService().currentUser;
    if (doctorUid.isEmpty &&
        currentUser != null &&
        currentUser.uid.isNotEmpty &&
        _schedules.containsKey(currentUser.uid)) {
      return _schedules[currentUser.uid]!;
    }

    return DoctorSchedule.defaultSchedule(
      doctorUid,
      doctorName: fallbackDoctorName ?? currentUser?.name,
    );
  }

  /// Stream jadwal dokter tertentu untuk widget reaktif berdasarkan UID
  Stream<DoctorSchedule> getScheduleStream(String doctorUid,
      {String? fallbackDoctorName}) {
    return FirebaseFirestore.instance
        .collection('doctor_presence')
        .snapshots(includeMetadataChanges: true)
        .map((_) =>
            getSchedule(doctorUid, fallbackDoctorName: fallbackDoctorName))
        .handleError((_) {
      return getSchedule(doctorUid, fallbackDoctorName: fallbackDoctorName);
    });
  }

  /// Menyimpan dan menyinkronkan jadwal praktik dokter ke Firestore.
  /// Hanya dokter yang sedang login yang boleh mengubah jadwal miliknya sendiri.
  Future<void> saveSchedule(DoctorSchedule schedule) async {
    User? authUser;
    try {
      authUser = FirebaseAuth.instance.currentUser;
    } catch (_) {}
    final currentUser = UserService().currentUser;

    final doctorUid = (authUser != null && authUser.uid.isNotEmpty)
        ? authUser.uid
        : (currentUser?.uid ?? '');

    if (doctorUid.isEmpty || (currentUser != null && !currentUser.isDoctor)) {
      throw Exception(
          'Hanya dokter yang sedang login yang dapat mengubah jadwal praktik.');
    }

    if (schedule.doctorId.isNotEmpty && schedule.doctorId != doctorUid) {
      throw Exception(
          'Anda tidak memiliki izin untuk mengubah jadwal dokter lain.');
    }

    final normalizedSchedule = schedule.copyWith(doctorId: doctorUid);

    // 1. Update cache lokal seketika agar UI langsung responsif
    _schedules[doctorUid] = normalizedSchedule;
    notifyListeners();

    // 2. Saluran 1: Simpan ke 'doctor_presence/{doctorUid}'
    try {
      await FirebaseFirestore.instance
          .collection('doctor_presence')
          .doc(doctorUid)
          .set({
        'schedule': normalizedSchedule.toMap(),
        'doctorId': doctorUid,
        'doctorUid': doctorUid,
        'isPracticeActive': normalizedSchedule.isActive,
        'lastSeen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint(
          '[DoctorScheduleService] Note: doctor_presence write error: $e');
    }

    // 3. Saluran 2: Simpan ke 'users/{doctorUid}'
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(doctorUid)
          .set({
        'schedule': normalizedSchedule.toMap(),
        'schedules':
            '${normalizedSchedule.getRepeatDaysFormatted()}, ${normalizedSchedule.getFormattedTimeRange()}',
        'isPracticeActive': normalizedSchedule.isActive,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[DoctorScheduleService] Note: users write error: $e');
    }

    // 4. Saluran 3: Simpan ke 'doctor_schedules/{doctorUid}'
    try {
      await FirebaseFirestore.instance
          .collection('doctor_schedules')
          .doc(doctorUid)
          .set(normalizedSchedule.toMap(), SetOptions(merge: true));
    } catch (e) {
      debugPrint(
          '[DoctorScheduleService] Note: doctor_schedules write error: $e');
    }

    notifyListeners();
  }

  @override
  void dispose() {
    _schedulesSubscription?.cancel();
    _presenceSubscription?.cancel();
    _usersSubscription?.cancel();
    super.dispose();
  }
}
