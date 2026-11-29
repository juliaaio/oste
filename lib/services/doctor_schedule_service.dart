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
    _initAuthListener();
    startListening();
  }

  final Map<String, DoctorSchedule> _schedules = {};
  final Map<String, DateTime> _scheduleUpdatedAt = {};
  final Map<String, String> _scheduleSource = {};
  StreamSubscription<QuerySnapshot>? _schedulesSubscription;
  StreamSubscription<QuerySnapshot>? _presenceSubscription;
  StreamSubscription<QuerySnapshot>? _usersSubscription;
  StreamSubscription<User?>? _authSubscription;

  static const Map<String, int> _sourcePriority = {
    'doctor_presence': 0,
    'users_fields': 1,
    'users': 2,
    'doctor_schedules': 3,
    'local': 4,
  };

  /// Konversi daftar nama hari ('Senin', 'Selasa', ...) ke repeatDays (1..7)
  static List<int> repeatDaysFromNames(List<String> dayNames) {
    final days = <int>{};
    for (final rawName in dayNames) {
      final clean = rawName.trim().toLowerCase();
      for (int i = 0; i < DoctorSchedule.dayNames.length; i++) {
        if (DoctorSchedule.dayNames[i].toLowerCase() == clean) {
          days.add(i + 1);
          break;
        }
      }
    }
    final sorted = days.toList()..sort();
    return sorted.isNotEmpty ? sorted : [1, 2, 3, 4, 5];
  }

  /// Konversi repeatDays (1..7) ke daftar nama hari ('Senin', 'Selasa', ...)
  static List<String> dayNamesFromRepeatDays(List<int> repeatDays) {
    final sorted = repeatDays.where((d) => d >= 1 && d <= 7).toSet().toList()
      ..sort();
    return sorted.map((d) => DoctorSchedule.getDayName(d)).toList();
  }

  /// Normalisasi format jam ke 'HH:mm' (dipakai DoctorSchedule)
  static String toColonTime(String timeStr, {String fallback = '08:00'}) {
    final parts = timeStr.trim().replaceAll('.', ':').split(':');
    if (parts.length >= 2) {
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null && h >= 0 && h < 24 && m >= 0 && m < 60) {
        return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
      }
    }
    return fallback;
  }

  /// Normalisasi format jam ke 'HH.mm' (dipakai DoctorModel)
  static String toDotTime(String timeStr, {String fallback = '08.00'}) {
    return toColonTime(timeStr, fallback: fallback.replaceAll('.', ':'))
        .replaceAll(':', '.');
  }

  /// Cek apakah sudah ada jadwal tersinkron untuk UID dokter tertentu
  bool hasSchedule(String doctorUid) =>
      doctorUid.isNotEmpty && _schedules.containsKey(doctorUid);

  void _initAuthListener() {
    if (_authSubscription != null) return;
    try {
      _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user == null) {
          _stopStreamSubscriptions();
        } else {
          startListening();
        }
      });
    } catch (_) {}
  }

  void _stopStreamSubscriptions() {
    _schedulesSubscription?.cancel();
    _schedulesSubscription = null;
    _presenceSubscription?.cancel();
    _presenceSubscription = null;
    _usersSubscription?.cancel();
    _usersSubscription = null;
  }

  DateTime? _parseTimestamp(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  bool _shouldAcceptIncoming(
    String key, {
    required String source,
    DateTime? incomingTime,
    bool hasPendingWrites = false,
  }) {
    if (!_schedules.containsKey(key)) return true;
    if (hasPendingWrites && source != 'doctor_presence') return true;

    final existingTime = _scheduleUpdatedAt[key];
    final existingSource = _scheduleSource[key] ?? 'doctor_presence';
    final incomingPrio = _sourcePriority[source] ?? 0;
    final existingPrio = _sourcePriority[existingSource] ?? 0;

    if (incomingTime != null && existingTime != null) {
      if (incomingTime.isAfter(existingTime)) return true;
      if (incomingTime.isBefore(existingTime)) return false;
      return incomingPrio >= existingPrio;
    }
    if (incomingTime != null && existingTime == null) {
      return true;
    }
    if (incomingTime == null && existingTime != null) {
      return false;
    }
    return incomingPrio >= existingPrio;
  }

  void _applyScheduleUpdate(
    String uid,
    DoctorSchedule schedule, {
    required String source,
    DateTime? docUpdatedAt,
    bool hasPendingWrites = false,
  }) {
    final normalized = schedule.copyWith(doctorId: uid);
    final effectiveTime = normalized.updatedAt ?? docUpdatedAt;

    void writeKey(String key, DoctorSchedule value) {
      if (key.isEmpty) return;
      if (_shouldAcceptIncoming(
        key,
        source: source,
        incomingTime: effectiveTime,
        hasPendingWrites: hasPendingWrites,
      )) {
        _schedules[key] = value;
        _scheduleSource[key] = source;
        if (effectiveTime != null) {
          _scheduleUpdatedAt[key] = effectiveTime;
        }
      }
    }

    writeKey(uid, normalized);
    if (schedule.doctorId.isNotEmpty && schedule.doctorId != uid) {
      writeKey(schedule.doctorId, schedule);
    }
  }

  @visibleForTesting
  void applyRemoteScheduleForTesting(
    String uid,
    DoctorSchedule schedule, {
    required String source,
    DateTime? docUpdatedAt,
    bool hasPendingWrites = false,
  }) {
    _applyScheduleUpdate(
      uid,
      schedule,
      source: source,
      docUpdatedAt: docUpdatedAt,
      hasPendingWrites: hasPendingWrites,
    );
    notifyListeners();
  }

  @visibleForTesting
  void clearForTesting() {
    _schedules.clear();
    _scheduleUpdatedAt.clear();
    _scheduleSource.clear();
  }

  /// Memulai sinkronisasi real-time seluruh jadwal dokter dari Firestore
  void startListening() {
    _initAuthListener();
    try {
      if (FirebaseAuth.instance.currentUser == null) return;
    } catch (_) {}

    // 1. Dengarkan dari koleksi 'doctor_presence' (keyed by doctorUid)
    if (_presenceSubscription == null) {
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
              _applyScheduleUpdate(
                uid,
                schedule,
                source: 'doctor_presence',
                hasPendingWrites: doc.metadata.hasPendingWrites,
              );
            }
          }
          notifyListeners();
        }, onError: (e) {
          debugPrint('[DoctorScheduleService] Error listener doctor_presence: $e');
          _presenceSubscription?.cancel();
          _presenceSubscription = null;
        });
      } catch (e) {
        debugPrint('[DoctorScheduleService] Gagal subscribe doctor_presence: $e');
      }
    }

    // 2. Dengarkan dari koleksi 'doctor_schedules' (keyed by doctorUid)
    if (_schedulesSubscription == null) {
      try {
        _schedulesSubscription = FirebaseFirestore.instance
            .collection('doctor_schedules')
            .snapshots(includeMetadataChanges: true)
            .listen((snapshot) {
          for (final doc in snapshot.docs) {
            final schedule = DoctorSchedule.fromFirestore(doc);
            _applyScheduleUpdate(
              doc.id,
              schedule,
              source: 'doctor_schedules',
              hasPendingWrites: doc.metadata.hasPendingWrites,
            );
          }
          notifyListeners();
        }, onError: (e) {
          debugPrint(
              '[DoctorScheduleService] Note: doctor_schedules fallback to presence: $e');
          _schedulesSubscription?.cancel();
          _schedulesSubscription = null;
        });
      } catch (e) {
        debugPrint(
            '[DoctorScheduleService] Gagal subscribe doctor_schedules: $e');
      }
    }

    // 3. Dengarkan jadwal dari koleksi 'users' untuk dokter aktif (patuh Firestore Rules)
    if (_usersSubscription == null) {
      try {
        _usersSubscription = FirebaseFirestore.instance
            .collection('users')
            .where('role', isEqualTo: 'doctor')
            .where('isActive', isEqualTo: true)
            .snapshots(includeMetadataChanges: true)
            .listen((snapshot) {
          for (final doc in snapshot.docs) {
            final data = doc.data();
            final rawSchedule = data['schedule'];
            final uid = doc.id;
            final docUpdatedAt = _parseTimestamp(data['updatedAt']);

            if (rawSchedule != null && rawSchedule is Map) {
              final schedule = DoctorSchedule.fromMap(
                rawSchedule,
                defaultId: uid,
              );
              _applyScheduleUpdate(
                uid,
                schedule,
                source: 'users',
                docUpdatedAt: docUpdatedAt,
                hasPendingWrites: doc.metadata.hasPendingWrites,
              );
            } else {
              final rawDays = data['hari_praktik'] ?? data['availableDays'];
              final rawStart = data['jam_mulai'] ?? data['jamMulai'];
              final rawEnd = data['jam_selesai'] ?? data['jamSelesai'];
              final bool? isPracticeActive = data['isPracticeActive'] as bool?;

              if (rawDays is List || rawStart != null || rawEnd != null) {
                final dayNames = rawDays is List
                    ? rawDays.map((e) => e.toString()).toList()
                    : const <String>[];
                final fallbackSchedule = DoctorSchedule(
                  doctorId: uid,
                  doctorName: (data['nama'] ?? data['name'] ?? '').toString(),
                  isActive: isPracticeActive ?? true,
                  date: DoctorSchedule.defaultSchedule(uid).date,
                  startTime: toColonTime((rawStart ?? '08:00').toString()),
                  endTime: toColonTime(
                    (rawEnd ?? '16:00').toString(),
                    fallback: '16:00',
                  ),
                  repeatDays: repeatDaysFromNames(dayNames),
                  updatedAt: docUpdatedAt,
                );
                _applyScheduleUpdate(
                  uid,
                  fallbackSchedule,
                  source: 'users_fields',
                  docUpdatedAt: docUpdatedAt,
                  hasPendingWrites: doc.metadata.hasPendingWrites,
                );
              } else if (isPracticeActive != null &&
                  _schedules.containsKey(uid)) {
                _schedules[uid] = _schedules[uid]!.copyWith(
                  isActive: isPracticeActive,
                );
              }
            }
          }
          notifyListeners();
        }, onError: (e) {
          debugPrint('[DoctorScheduleService] users listener note: $e');
          _usersSubscription?.cancel();
          _usersSubscription = null;
        });
      } catch (e) {
        debugPrint('[DoctorScheduleService] Gagal subscribe users: $e');
      }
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
    startListening();
    late StreamController<DoctorSchedule> controller;
    void listener() {
      if (!controller.isClosed) {
        controller.add(
          getSchedule(doctorUid, fallbackDoctorName: fallbackDoctorName),
        );
      }
    }

    controller = StreamController<DoctorSchedule>(
      onListen: () {
        controller.add(
          getSchedule(doctorUid, fallbackDoctorName: fallbackDoctorName),
        );
        addListener(listener);
      },
      onCancel: () {
        removeListener(listener);
        controller.close();
      },
    );
    return controller.stream;
  }

  /// Sinkronkan cache lokal jadwal tanpa menulis ke Firestore (untuk fallback / test)
  void syncScheduleCache(DoctorSchedule schedule) {
    final uid = schedule.doctorId.trim();
    if (uid.isEmpty) return;
    final now = schedule.updatedAt ?? DateTime.now();
    _schedules[uid] = schedule.copyWith(doctorId: uid, updatedAt: now);
    _scheduleUpdatedAt[uid] = now;
    _scheduleSource[uid] = 'local';
    notifyListeners();
  }

  /// Menyimpan dan menyinkronkan jadwal praktik dokter ke Firestore.
  /// Dapat dipanggil oleh dokter untuk jadwalnya sendiri, atau oleh admin untuk dokter mana pun.
  Future<void> saveSchedule(DoctorSchedule schedule) async {
    User? authUser;
    try {
      authUser = FirebaseAuth.instance.currentUser;
    } catch (_) {}
    final currentUser = UserService().currentUser;

    final authUid = (authUser != null && authUser.uid.isNotEmpty)
        ? authUser.uid
        : (currentUser?.uid ?? '');
    final bool isAdmin = currentUser?.isAdmin ?? false;
    final bool isDoctor = currentUser?.isDoctor ?? false;

    if (authUid.isEmpty || (currentUser != null && !isDoctor && !isAdmin)) {
      throw Exception(
          'Hanya dokter yang sedang login atau admin yang dapat mengubah jadwal praktik.');
    }

    final String targetDoctorUid;
    if (isAdmin) {
      targetDoctorUid = schedule.doctorId.trim();
      if (targetDoctorUid.isEmpty) {
        throw Exception('ID dokter wajib diisi untuk memperbarui jadwal.');
      }
    } else {
      if (schedule.doctorId.isNotEmpty && schedule.doctorId != authUid) {
        throw Exception(
            'Anda tidak memiliki izin untuk mengubah jadwal dokter lain.');
      }
      targetDoctorUid = authUid;
    }

    final now = schedule.updatedAt ?? DateTime.now();
    final normalizedSchedule = schedule.copyWith(
      doctorId: targetDoctorUid,
      startTime: toColonTime(schedule.startTime),
      endTime: toColonTime(schedule.endTime, fallback: '16:00'),
      updatedAt: now,
    );

    final availableDays = dayNamesFromRepeatDays(normalizedSchedule.repeatDays);
    final jamMulaiDot = toDotTime(normalizedSchedule.startTime);
    final jamSelesaiDot = toDotTime(normalizedSchedule.endTime, fallback: '16.00');
    final schedulesFormatted =
        '${normalizedSchedule.getRepeatDaysFormatted()}, ${normalizedSchedule.getFormattedTimeRange()}';

    // 1. Update cache lokal seketika agar UI langsung responsif
    _schedules[targetDoctorUid] = normalizedSchedule;
    _scheduleUpdatedAt[targetDoctorUid] = now;
    _scheduleSource[targetDoctorUid] = 'local';
    notifyListeners();

    final bool isOwner = authUid == targetDoctorUid;

    // 2. Saluran 1: Simpan ke 'doctor_presence/{targetDoctorUid}' (khusus pemilik dokter sesuai Firestore Rules)
    if (isOwner) {
      try {
        await FirebaseFirestore.instance
            .collection('doctor_presence')
            .doc(targetDoctorUid)
            .set({
          'schedule': normalizedSchedule.toMap(),
          'doctorId': targetDoctorUid,
          'doctorUid': targetDoctorUid,
          'isPracticeActive': normalizedSchedule.isActive,
          'lastSeen': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint(
            '[DoctorScheduleService] Note: doctor_presence write error: $e');
      }
    }

    // 3. Saluran 2: Simpan ke 'users/{targetDoctorUid}' (Sinkron untuk Admin, Dokter & Pasien)
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(targetDoctorUid)
          .set({
        'schedule': normalizedSchedule.toMap(),
        'schedules': schedulesFormatted,
        'hari_praktik': availableDays,
        'availableDays': availableDays,
        'jam_mulai': jamMulaiDot,
        'jamMulai': jamMulaiDot,
        'jam_selesai': jamSelesaiDot,
        'jamSelesai': jamSelesaiDot,
        'todaySchedule': [jamMulaiDot, jamSelesaiDot],
        'availableHours': [jamMulaiDot, jamSelesaiDot],
        'isPracticeActive': normalizedSchedule.isActive,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[DoctorScheduleService] Note: users write error: $e');
    }

    // 4. Saluran 3: Simpan ke 'doctor_schedules/{targetDoctorUid}'
    try {
      await FirebaseFirestore.instance
          .collection('doctor_schedules')
          .doc(targetDoctorUid)
          .set(normalizedSchedule.toMap(), SetOptions(merge: true));
    } catch (e) {
      debugPrint(
          '[DoctorScheduleService] Note: doctor_schedules write error: $e');
    }

    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _stopStreamSubscriptions();
    super.dispose();
  }
}
