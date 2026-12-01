import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../models/doctor_model.dart';
import '../models/doctor_schedule_model.dart';
import 'doctor_schedule_service.dart';
import 'user_service.dart';

/// Single source of truth untuk manajemen data dokter Osteo.
/// Digunakan bersama oleh POV Admin (CRUD dokter) dan POV Pasien (daftar, profil, jadwal, konsultasi).
/// Menggunakan Cloud Firestore koleksi `users` (filter `role == 'doctor'`)
/// dan Firebase Authentication UID sebagai identitas dokter.
class DoctorRepository extends ChangeNotifier {
  static final DoctorRepository _instance = DoctorRepository._internal();
  factory DoctorRepository() => _instance;

  DoctorRepository._internal() {
    _initFirestoreListener();
  }

  FirebaseFirestore? get _firestore {
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  CollectionReference<Map<String, dynamic>>? get _usersRef =>
      _firestore?.collection('users');

  final List<DoctorModel> _doctors = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;

  // ===========================================================================
  // GETTERS UNTUK ADMIN & PASIEN
  // ===========================================================================

  /// Semua dokter (Admin: mencakup dokter aktif dan nonaktif)
  List<DoctorModel> get allDoctors => List.unmodifiable(_doctors);

  /// Kompatibilitas untuk kode yang memanggil `.doctors`
  List<DoctorModel> get doctors => allDoctors;

  /// Dokter aktif (Pasien: hanya menampilkan dokter dengan role == "doctor" dan isActive == true)
  List<DoctorModel> get activeDoctors =>
      List.unmodifiable(_doctors.where((d) => d.isActive).toList());

  /// Metrik dokter untuk Dashboard Admin
  int get totalCount => _doctors.length;
  int get activeCount => activeDoctors.length;
  int get inactiveCount => _doctors.where((d) => !d.isActive).length;

  // ===========================================================================
  // INISIALISASI & SINKRONISASI
  // ===========================================================================

  /// Memastikan listener Firestore aktif untuk sinkronisasi realtime
  void ensureListener() {
    if (_subscription == null && _usersRef != null) {
      _initFirestoreListener();
    }
  }

  /// Mendengarkan perubahan koleksi `users` dengan `role == 'doctor'` secara realtime.
  void _initFirestoreListener() {
    _subscription?.cancel();
    final ref = _usersRef;
    if (ref == null) return;

    try {
      _subscription =
          ref.where('role', isEqualTo: 'doctor').snapshots().listen((snapshot) {
        final List<DoctorModel> remoteDoctors = [];
        for (final doc in snapshot.docs) {
          remoteDoctors.add(DoctorModel.fromFirestore(doc));
        }
        _doctors
          ..clear()
          ..addAll(remoteDoctors);
        notifyListeners();
      }, onError: (e) {
        debugPrint('[DoctorRepository] Firestore snapshot error: $e');
        _subscription?.cancel();
        _subscription = null;
      });
    } catch (e) {
      debugPrint('[DoctorRepository] Error starting listener: $e');
    }
  }

  // ===========================================================================
  // FIREBASE AUTH ACCOUNT CREATION (SECONDARY APP AGAR ADMIN TETAP LOGIN)
  // ===========================================================================

  /// Membuat akun Firebase Authentication untuk dokter baru menggunakan secondary FirebaseApp
  /// agar sesi Admin yang sedang login tidak tergantikan.
  Future<String> _createDoctorAuthAccount(String email, String password) async {
    FirebaseApp? secondaryApp;
    try {
      secondaryApp = await Firebase.initializeApp(
        name: 'DoctorAuthCreator_${DateTime.now().millisecondsSinceEpoch}',
        options: Firebase.app().options,
      );
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final cred = await secondaryAuth
          .createUserWithEmailAndPassword(
            email: email.trim(),
            password: password,
          )
          .timeout(
            const Duration(seconds: 20),
            onTimeout: () {
              throw TimeoutException(
                  'Batas waktu pembuatan akun autentikasi dokter (timeout).');
            },
          );
      final uid = cred.user?.uid ?? '';
      await secondaryAuth.signOut();
      if (uid.isEmpty) {
        throw Exception('Gagal mendapatkan UID dari Firebase Authentication.');
      }
      return uid;
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'email-already-in-use':
          throw Exception('Email sudah terdaftar di Firebase Authentication.');
        case 'invalid-email':
          throw Exception('Format email tidak valid.');
        case 'weak-password':
          throw Exception('Password terlalu lemah (minimal 6 karakter).');
        default:
          throw Exception(e.message ?? 'Gagal membuat akun Firebase Auth.');
      }
    } finally {
      if (secondaryApp != null) {
        try {
          await secondaryApp.delete();
        } catch (_) {}
      }
    }
  }

  // ===========================================================================
  // OPERASI CRUD ADMIN (TERHUBUNG KE FIREBASE AUTH & FIRESTORE `users/{uid}`)
  // ===========================================================================

  /// Menambah dokter baru (Admin):
  /// 1. Membuat akun Firebase Authentication dengan email & password.
  /// 2. Mengambil UID hasil Firebase Auth.
  /// 3. Menyimpan profil dokter ke `users/{uid}` dengan `role = "doctor"`, `isActive = true`, `isOnline = false`.
  /// Password TIDAK disimpan di Firestore.
  Future<String> createDoctorWithAuth({
    required DoctorModel doctor,
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim();
    if (cleanEmail.isEmpty) {
      throw Exception('Email dokter wajib diisi.');
    }
    if (password.length < 6) {
      throw Exception('Password minimal 6 karakter.');
    }

    final uid = await _createDoctorAuthAccount(cleanEmail, password);
    final toSave = doctor.copyWith(
      uid: uid,
      id: uid,
      email: cleanEmail,
      role: 'doctor',
      isActive: true,
      isOnline: false,
    );

    _doctors.removeWhere((d) => d.uid == uid);
    _doctors.insert(0, toSave);
    notifyListeners();

    final initialSchedule = _buildScheduleForDoctor(toSave, preserveActive: true);

    final ref = _usersRef;
    if (ref != null) {
      debugPrint('[DoctorRepository] Menyimpan data dokter baru ke Firestore: users/$uid');
      await ref.doc(uid).set({
        ...toSave.toMap(),
        'uid': uid,
        'email': cleanEmail,
        'role': 'doctor',
        'isActive': true,
        'isOnline': false,
        'schedule': initialSchedule.toMap(),
        'isPracticeActive': initialSchedule.isActive,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }).timeout(
        const Duration(seconds: 60),
        onTimeout: () {
          debugPrint(
              '[DoctorRepository] Firestore set server sync delayed, cached locally.');
        },
      );
      debugPrint('[DoctorRepository] Firestore simpan berhasil.');
    }
    await _syncScheduleToService(initialSchedule);
    return uid;
  }

  /// Menyimpan objek dokter yang sudah memiliki UID Firebase ke koleksi `users/{uid}`.
  Future<String> addDoctor(DoctorModel doctor) async {
    final uid = doctor.uid.isNotEmpty ? doctor.uid : doctor.id;
    if (uid.isEmpty) {
      throw Exception('Doctor UID wajib ada untuk menyimpan ke users/{uid}.');
    }

    final toSave = doctor.copyWith(uid: uid, id: uid, role: 'doctor');
    _doctors.removeWhere((d) => d.uid == uid);
    _doctors.insert(0, toSave);
    notifyListeners();

    final initialSchedule = _buildScheduleForDoctor(toSave, preserveActive: true);

    final ref = _usersRef;
    if (ref != null) {
      try {
        await ref.doc(uid).set({
          ...toSave.toMap(),
          'uid': uid,
          'role': 'doctor',
          'schedule': initialSchedule.toMap(),
          'isPracticeActive': initialSchedule.isActive,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }).timeout(
          const Duration(seconds: 15),
          onTimeout: () {
            debugPrint(
                '[DoctorRepository] Firestore set server sync delayed, cached locally.');
          },
        );
      } catch (e) {
        debugPrint('[DoctorRepository] Error saving doctor to Firestore: $e');
      }
    }
    await _syncScheduleToService(initialSchedule);
    return uid;
  }

  DoctorSchedule _buildScheduleForDoctor(
    DoctorModel doctor, {
    bool? preserveActive,
  }) {
    final uid = doctor.uid.isNotEmpty ? doctor.uid : doctor.id;
    final scheduleService = DoctorScheduleService();
    final hasExisting = scheduleService.hasSchedule(uid);
    final existing = hasExisting
        ? scheduleService.getSchedule(uid, fallbackDoctorName: doctor.name)
        : DoctorSchedule.defaultSchedule(uid, doctorName: doctor.name);

    return existing.copyWith(
      doctorId: uid,
      doctorName: doctor.name.isNotEmpty ? doctor.name : existing.doctorName,
      isActive: preserveActive ?? existing.isActive,
      startTime: DoctorScheduleService.toColonTime(doctor.jamMulai),
      endTime: DoctorScheduleService.toColonTime(
        doctor.jamSelesai,
        fallback: '16:00',
      ),
      repeatDays: DoctorScheduleService.repeatDaysFromNames(doctor.availableDays),
      updatedAt: DateTime.now(),
    );
  }

  Future<void> _syncScheduleToService(DoctorSchedule schedule) async {
    final currentUser = UserService().currentUser;
    if (currentUser != null && (currentUser.isAdmin || currentUser.isDoctor)) {
      await DoctorScheduleService().saveSchedule(schedule);
      return;
    }

    DoctorScheduleService().syncScheduleCache(schedule);
    final fs = _firestore;
    if (fs != null && schedule.doctorId.isNotEmpty) {
      try {
        await fs
            .collection('doctor_schedules')
            .doc(schedule.doctorId)
            .set(schedule.toMap(), SetOptions(merge: true));
      } catch (e) {
        debugPrint('[DoctorRepository] Error syncing doctor_schedules: $e');
      }
    }
  }

  /// Memperbarui profil profesional dokter oleh Admin.
  /// Jika [includeSchedule] bernilai true, jadwal praktik juga disinkronkan melalui [DoctorScheduleService].
  Future<void> updateDoctorProfile(
    DoctorModel updated, {
    bool includeSchedule = false,
  }) async {
    final uid = updated.uid.isNotEmpty ? updated.uid : updated.id;
    if (uid.isEmpty) return;

    final index = _doctors.indexWhere((d) => d.uid == uid || d.id == uid);
    if (index != -1) {
      final existing = _doctors[index];
      _doctors[index] = existing.copyWith(
        name: updated.name,
        imageUrl: updated.imageUrl,
        specialist: updated.specialist,
        hospital: updated.hospital,
        nomorStr: updated.nomorStr,
        nomorSip: updated.nomorSip,
        experienceYears: updated.experienceYears,
        biography: updated.biography,
        availableDays: includeSchedule ? updated.availableDays : null,
        jamMulai: includeSchedule ? updated.jamMulai : null,
        jamSelesai: includeSchedule ? updated.jamSelesai : null,
        schedules: includeSchedule ? updated.schedules : null,
        todaySchedule: includeSchedule ? updated.todaySchedule : null,
      );
    } else {
      _doctors.insert(0, updated);
    }
    notifyListeners();

    final ref = _usersRef;
    if (ref != null) {
      try {
        await ref.doc(uid).update({
          'name': updated.name,
          'nama': updated.name,
          'photoUrl': updated.imageUrl,
          'foto': updated.imageUrl,
          'imageUrl': updated.imageUrl,
          'photo': updated.imageUrl,
          'specialist': updated.specialist,
          'spesialis': updated.specialist,
          'speciality': updated.specialist,
          'hospital': updated.hospital,
          'rumah_sakit': updated.hospital,
          'practicePlace': updated.hospital,
          'nomorSTR': updated.nomorStr,
          'nomor_str': updated.nomorStr,
          'nomorStr': updated.nomorStr,
          'nomorSIP': updated.nomorSip,
          'nomor_sip': updated.nomorSip,
          'nomorSip': updated.nomorSip,
          'experienceYears': updated.experienceYears,
          'pengalaman': updated.experienceYears,
          'experience': updated.experienceYears,
          'biography': updated.biography,
          'deskripsi': updated.biography,
          'about': updated.biography,
          'updatedAt': FieldValue.serverTimestamp(),
        }).timeout(
          const Duration(seconds: 60),
          onTimeout: () {
            debugPrint(
                '[DoctorRepository] Firestore update server sync delayed, cached locally.');
          },
        );
        debugPrint('[DoctorRepository] Firestore update berhasil.');
      } catch (e) {
        debugPrint('[DoctorRepository] Error updating doctor profile: $e');
      }
    }

    if (includeSchedule) {
      final syncedSchedule = _buildScheduleForDoctor(updated);
      await _syncScheduleToService(syncedSchedule);
    }
  }

  /// Memperbarui data dokter beserta jadwal praktiknya (digunakan Admin saat edit dokter)
  Future<void> updateDoctor(DoctorModel updated) async {
    await updateDoctorProfile(updated, includeSchedule: true);
  }

  /// Soft delete dokter (Admin): mengubah `isActive = false` di Firestore dan
  /// langsung menghapus dari list lokal agar UI ter-refresh seketika.
  Future<void> deleteDoctor(String uid) async {
    if (uid.isEmpty) return;

    // Hapus dari cache lokal terlebih dahulu agar UI langsung ter-refresh
    _doctors.removeWhere((d) => d.uid == uid || d.id == uid);
    notifyListeners();

    final ref = _usersRef;
    if (ref != null) {
      try {
        await ref.doc(uid).update({
          'isActive': false,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } catch (e) {
        debugPrint('[DoctorRepository] Error soft deleting doctor: $e');
      }
    }
  }

  /// Mengaktifkan atau menonaktifkan dokter (Admin)
  Future<void> toggleDoctorActiveStatus(String uid) async {
    final index = _doctors.indexWhere((d) => d.uid == uid || d.id == uid);
    if (index != -1) {
      final newActive = !_doctors[index].isActive;
      _doctors[index] = _doctors[index].copyWith(isActive: newActive);
      notifyListeners();

      final ref = _usersRef;
      if (ref != null) {
        try {
          await ref.doc(uid).update({
            'isActive': newActive,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        } catch (e) {
          debugPrint('[DoctorRepository] Error toggling active status: $e');
        }
      }
    }
  }

  /// Mencari dokter berdasarkan UID
  DoctorModel? getDoctorById(String uid) {
    final target = uid.trim();
    if (target.isEmpty) return null;
    try {
      return _doctors.firstWhere(
        (d) => d.uid.trim() == target || d.id.trim() == target,
      );
    } catch (_) {
      return null;
    }
  }

  /// Deprecated: Dokter tidak lagi di-seed dari data dummy.
  Future<void> seedDefaultDoctorsIfEmpty() async {
    // No-op: Semua dokter dikelola melalui Firebase Auth dan koleksi `users`.
  }

  /// Stream daftar dokter aktif untuk POV Pasien dari koleksi `users`
  /// dengan filter `role == "doctor"` dan `isActive == true`.
  Stream<List<DoctorModel>> streamActiveDoctors() {
    final ref = _usersRef;
    if (ref == null) {
      return Stream.value(activeDoctors);
    }
    return ref
        .where('role', isEqualTo: 'doctor')
        .where('isActive', isEqualTo: true)
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => DoctorModel.fromFirestore(doc)).toList())
        .handleError((_) => activeDoctors);
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}
