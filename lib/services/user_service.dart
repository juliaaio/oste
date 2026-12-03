import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:oste/features/daily_target/services/daily_target_service.dart';
import 'package:oste/models/user_model.dart';
import 'package:oste/services/chat_service.dart';
import 'package:oste/services/consultation_history_service.dart';
import 'package:oste/services/doctor_presence_service.dart';
import 'package:oste/services/history_service.dart';
import 'package:oste/services/patient_presence_service.dart';
import 'package:oste/services/satusehat_service.dart';

// ---------------------------------------------------------------------------
// Konstanta nama koleksi Firestore
// ---------------------------------------------------------------------------
const _kUsersCollection = 'users';
const _kAdminsCollection = 'admins';
const _kCountersCollection = 'counters';

// ---------------------------------------------------------------------------
// Helper: terjemahkan Firebase error code ke pesan ramah pengguna
// ---------------------------------------------------------------------------
String _friendlyAuthError(FirebaseAuthException e) {
  switch (e.code) {
    case 'email-already-in-use':
      return 'Email sudah digunakan. Gunakan email lain atau masuk ke akun Anda.';
    case 'invalid-email':
      return 'Format email tidak valid. Contoh: user@gmail.com';
    case 'weak-password':
      return 'Password terlalu lemah. Gunakan minimal 6 karakter.';
    case 'user-not-found':
      return 'Email belum terdaftar. Silakan daftar terlebih dahulu.';
    case 'wrong-password':
    case 'invalid-credential':
      return 'Email atau password salah. Silakan periksa kembali.';
    case 'user-disabled':
      return 'Akun Anda telah dinonaktifkan. Hubungi dukungan.';
    case 'too-many-requests':
      return 'Terlalu banyak percobaan. Silakan coba beberapa saat lagi.';
    case 'network-request-failed':
      return 'Koneksi jaringan gagal. Periksa koneksi internet Anda.';
    case 'operation-not-allowed':
      return 'Metode login ini tidak diizinkan. Hubungi dukungan.';
    case 'requires-recent-login':
      return 'Sesi telah kedaluwarsa. Silakan login kembali.';
    case 'account-exists-with-different-credential':
      return 'Akun dengan email ini sudah ada dengan metode login berbeda.';
    default:
      return e.message ?? 'Terjadi kesalahan. Silakan coba lagi.';
  }
}

/// Layanan singleton untuk otentikasi dan manajemen profil pengguna.
///
/// Secara internal menggunakan Firebase Authentication dan Cloud Firestore.
/// Identitas dokumen pengguna berbasis UID Firebase Authentication.
class UserService extends ChangeNotifier {
  static final UserService _instance = UserService._internal();

  factory UserService() => _instance;

  UserService._internal() {
    // Pantau perubahan sesi Firebase secara real-time (abaikan jika belum diinisialisasi seperti saat testing)
    try {
      FirebaseAuth.instance.authStateChanges().listen(_onAuthStateChanged);
    } catch (_) {}
  }

  // ── State ─────────────────────────────────────────────────────────────────

  UserModel? _currentUser;
  bool _isRegistering = false;
  bool _isSyncingSatuSehat = false;
  Future<UserModel?>? _activeLoadFuture;
  String? _activeLoadingUid;

  /// Apakah proses sinkronisasi SATUSEHAT sedang berjalan
  bool get isSyncingSatuSehat => _isSyncingSatuSehat;

  /// User yang sedang login. Null jika belum login.
  UserModel? get currentUser => _currentUser;

  /// Apakah ada user yang sedang login.
  bool get isLoggedIn => _currentUser != null;

  /// Apakah sedang dalam proses memuat profil pengguna dari Firestore
  bool get isLoadingUser => _activeLoadFuture != null;

  /// Menyetel _currentUser untuk keperluan testing tanpa jaringan/Firebase.
  @visibleForTesting
  void setCurrentUserForTesting(UserModel? user) {
    _currentUser = user;
    notifyListeners();
  }

  // ── NORM (Nomor Rekam Medis) Helpers ─────────────────────────────────────

  /// Membentuk format NORM standar `RM-YYYY-NNNNN` (misal `RM-2026-00001`).
  static String formatNorm(int year, int sequence) {
    final seqStr = sequence.toString().padLeft(5, '0');
    return 'RM-$year-$seqStr';
  }

  /// Memvalidasi format NORM `RM-YYYY-NNNNN`.
  static bool isValidNorm(String norm) {
    return RegExp(r'^RM-\d{4}-\d{5,}$').hasMatch(norm.trim());
  }

  /// ID dokumen counter tahunan pada koleksi `counters`.
  static String counterDocIdForYear(int year) => 'patient_norm_$year';

  /// Menetapkan NORM secara atomik melalui Firestore Transaction.
  ///
  /// - Jika `users/{uid}` sudah memiliki `norm`, mengembalikan `norm` tersebut
  ///   tanpa menaikkan counter (idempoten & tidak berubah saat edit/login ulang).
  /// - Jika belum memiliki `norm`, membaca & menaikkan `counters/patient_norm_{year}`
  ///   lalu menulis `norm` ke `users/{uid}` dalam satu transaksi atomik agar
  ///   aman terhadap race condition ketika banyak pasien mendaftar bersamaan.
  Future<String> _assignPatientNormTransaction({
    required String uid,
    Map<String, dynamic>? initialProfileData,
    DateTime? now,
  }) async {
    final firestore = FirebaseFirestore.instance;
    final userRef = firestore.collection(_kUsersCollection).doc(uid);
    final currentYear = (now ?? DateTime.now()).year;
    final counterRef = firestore
        .collection(_kCountersCollection)
        .doc(counterDocIdForYear(currentYear));

    return firestore.runTransaction<String>((tx) async {
      final userSnap = await tx.get(userRef);
      final existingNorm =
          userSnap.data()?['norm']?.toString().trim() ?? '';

      if (existingNorm.isNotEmpty) {
        if (initialProfileData != null && initialProfileData.isNotEmpty) {
          final safeData = Map<String, dynamic>.from(initialProfileData)
            ..remove('norm');
          if (safeData.isNotEmpty) {
            tx.set(userRef, safeData, SetOptions(merge: true));
          }
        }
        return existingNorm;
      }

      final counterSnap = await tx.get(counterRef);
      final currentSeq =
          (counterSnap.data()?['lastSequence'] as num?)?.toInt() ?? 0;
      final nextSeq = currentSeq + 1;
      final assignedNorm = formatNorm(currentYear, nextSeq);

      tx.set(
        counterRef,
        {
          'lastSequence': nextSeq,
          'year': currentYear,
          'updated_at': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );

      final payload = <String, dynamic>{
        if (initialProfileData != null) ...initialProfileData,
        'norm': assignedNorm,
      };
      tx.set(userRef, payload, SetOptions(merge: true));

      return assignedNorm;
    });
  }

  /// Migrasi aman (on-demand) untuk pasien lama yang belum memiliki NORM.
  /// Tidak mengubah UID, ID dokumen, maupun riwayat pasien.
  Future<String> _assignNormIfMissing(String uid) async {
    try {
      return await _assignPatientNormTransaction(uid: uid);
    } catch (e) {
      debugPrint('[AUTH-TRACE] Gagal migrasi NORM on-demand untuk $uid: $e');
      return '';
    }
  }

  // ── Auth State Listener ───────────────────────────────────────────────────

  Future<void> _onAuthStateChanged(User? firebaseUser) async {
    if (_isRegistering) return;
    if (firebaseUser == null) {
      _currentUser = null;
      notifyListeners();
    } else {
      // Selalu muat profil dari Firestore berdasarkan UID
      await _loadUserFromFirestore(firebaseUser.uid);
    }
  }

  /// Muat dokumen Firestore berdasarkan UID dan simpan ke _currentUser.
  Future<UserModel?> loadUserFromFirestore(String uid) async {
    return _loadUserFromFirestore(uid);
  }

  /// Memuat ulang data pengguna dari Firestore untuk memastikan data role terkini
  Future<UserModel?> refreshUser() async {
    final uid = _currentUser?.uid ?? FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return null;
    return _loadUserFromFirestore(uid);
  }

  /// Muat dokumen Firestore internal berdasarkan UID dan simpan ke _currentUser.
  ///
  /// Verifikasi role dilakukan secara ketat berdasarkan data dokumen Firestore:
  /// 1. Prioritas 1: Memeriksa dokumen di koleksi 'admins/{uid}' (ID dokumen = UID).
  /// 2. Prioritas 1b: Pencarian cadangan jika ID dokumen di 'admins' belum disesuaikan dengan UID.
  /// 3. Prioritas 2: Memeriksa dokumen di koleksi 'users/{uid}' (Pasien, Dokter, atau Admin cadangan).
  /// 4. Jika role tidak ditemukan, mengembalikan null tanpa membuat data dummy.
  Future<UserModel?> _loadUserFromFirestore(String uid) async {
    // Mencegah multiple concurrent fetch untuk UID yang sama
    if (_activeLoadFuture != null && _activeLoadingUid == uid) {
      return _activeLoadFuture;
    }
    _activeLoadingUid = uid;
    _activeLoadFuture = _doLoadUserFromFirestore(uid);
    try {
      return await _activeLoadFuture;
    } finally {
      _activeLoadFuture = null;
      _activeLoadingUid = null;
    }
  }

  Future<UserModel?> _doLoadUserFromFirestore(String uid) async {
    debugPrint('[AUTH-TRACE] Memulai verifikasi role untuk UID: $uid');
    try {
      final fbUser = FirebaseAuth.instance.currentUser;

      // 0. Sinkronisasi token otentikasi Firebase Auth & periksa Custom Claims
      if (fbUser != null && fbUser.uid == uid) {
        try {
          // Paksa refresh token ID agar Firestore client memiliki token valid terkini
          await fbUser.getIdToken(true);
        } catch (e) {
          debugPrint('[AUTH-TRACE] Peringatan refresh token auth: $e');
        }

        try {
          final tokenResult = await fbUser.getIdTokenResult();
          final claims = tokenResult.claims;
          if (claims != null) {
            final claimRole = claims['role']?.toString().toLowerCase().trim() ?? '';
            final isAdminClaim = claimRole == 'admin' ||
                claimRole == 'administrator' ||
                claims['admin'] == true ||
                claims['isAdmin'] == true;

            if (isAdminClaim) {
              final adminName = fbUser.displayName?.isNotEmpty == true
                  ? fbUser.displayName!
                  : 'Admin Osteo';
              final adminEmail = fbUser.email ?? '';

              _currentUser = UserModel(
                uid: uid,
                name: adminName,
                email: adminEmail,
                role: 'admin',
              );
              debugPrint('[AUTH-TRACE] Berhasil diverifikasi sebagai ADMIN via Firebase Auth Custom Claims!');
              notifyListeners();
              return _currentUser;
            }
          }
        } catch (e) {
          debugPrint('[AUTH-TRACE] Pengecekan custom claims dilewati: $e');
        }
      }

      bool adminCheckCompleted = false;
      bool userCheckCompletedFromServer = false;

      // 1. Prioritas 1: Periksa koleksi 'admins/{uid}'
      try {
        debugPrint('[AUTH-TRACE] Memeriksa dokumen di koleksi "$_kAdminsCollection/$uid" ...');
        var adminDoc = await FirebaseFirestore.instance
            .collection(_kAdminsCollection)
            .doc(uid)
            .get();
        adminCheckCompleted = !adminDoc.metadata.isFromCache || adminDoc.exists;

        debugPrint('[AUTH-TRACE] Hasil $_kAdminsCollection/$uid: exists=${adminDoc.exists}');
        if (adminDoc.exists && adminDoc.data() != null) {
          final adminData = adminDoc.data()!;
          final roleVal = adminData['role']?.toString().toLowerCase().trim() ?? '';
          debugPrint('[AUTH-TRACE] Data $_kAdminsCollection/$uid ditemukan: role="$roleVal"');

          final isDocAdmin = roleVal == 'admin' ||
              roleVal == 'administrator' ||
              roleVal.isEmpty ||
              adminData['isAdmin'] == true ||
              adminData['is_admin'] == true ||
              adminData['admin'] == true;

          if (isDocAdmin) {
            final adminName = (adminData['name'] != null && adminData['name'].toString().isNotEmpty)
                ? adminData['name'].toString()
                : (fbUser?.displayName ?? 'Admin Osteo');
            final adminEmail = (adminData['email'] != null && adminData['email'].toString().isNotEmpty)
                ? adminData['email'].toString()
                : (fbUser?.email ?? '');

            _currentUser = UserModel(
              uid: uid,
              name: adminName,
              email: adminEmail,
              role: 'admin',
            );
            debugPrint('[AUTH-TRACE] Berhasil diverifikasi sebagai ADMIN dari koleksi $_kAdminsCollection!');
            notifyListeners();
            return _currentUser;
          }
        }
      } on FirebaseException catch (e) {
        if (e.code == 'permission-denied') {
          debugPrint(
            '[AUTH-TRACE] ⚠️ PERMISSION-DENIED saat mengakses "$_kAdminsCollection/$uid". '
            'Mencoba refresh token auth dan mengulang sekali lagi...',
          );
          try {
            await Future.delayed(const Duration(milliseconds: 200));
            await fbUser?.getIdToken(true);
            final retryDoc = await FirebaseFirestore.instance
                .collection(_kAdminsCollection)
                .doc(uid)
                .get();
            adminCheckCompleted = !retryDoc.metadata.isFromCache || retryDoc.exists;
            if (retryDoc.exists && retryDoc.data() != null) {
              final adminData = retryDoc.data()!;
              final roleVal = adminData['role']?.toString().toLowerCase().trim() ?? '';
              final isDocAdmin = roleVal == 'admin' ||
                  roleVal == 'administrator' ||
                  roleVal.isEmpty ||
                  adminData['isAdmin'] == true;

              if (isDocAdmin) {
                final adminName = (adminData['name'] != null && adminData['name'].toString().isNotEmpty)
                    ? adminData['name'].toString()
                    : (fbUser?.displayName ?? 'Admin Osteo');
                final adminEmail = (adminData['email'] != null && adminData['email'].toString().isNotEmpty)
                    ? adminData['email'].toString()
                    : (fbUser?.email ?? '');

                _currentUser = UserModel(
                  uid: uid,
                  name: adminName,
                  email: adminEmail,
                  role: 'admin',
                );
                debugPrint('[AUTH-TRACE] Berhasil diverifikasi sebagai ADMIN pada percobaan ulang!');
                notifyListeners();
                return _currentUser;
              }
            }
          } catch (retryErr) {
            debugPrint('[AUTH-TRACE] Percobaan ulang ke $_kAdminsCollection/$uid selesai: $retryErr');
          }
        } else {
          debugPrint('[AUTH-TRACE] FirebaseException pada $_kAdminsCollection/$uid: ${e.code} - ${e.message}');
        }
      } catch (e) {
        debugPrint('[AUTH-TRACE] Error lain saat memeriksa $_kAdminsCollection/$uid: $e');
      }

      // 2. Prioritas 2: Periksa koleksi 'users/{uid}'
      try {
        debugPrint('[AUTH-TRACE] Memeriksa koleksi "$_kUsersCollection/$uid" ...');
        final userDoc = await FirebaseFirestore.instance
            .collection(_kUsersCollection)
            .doc(uid)
            .get();
        userCheckCompletedFromServer = !userDoc.metadata.isFromCache;

        debugPrint('[AUTH-TRACE] Hasil users/$uid: exists=${userDoc.exists} (fromCache=${userDoc.metadata.isFromCache})');
        if (userDoc.exists && userDoc.data() != null) {
          final rawData = userDoc.data()!;
          final loadedUser = UserModel.fromFirestore(userDoc);
          debugPrint('[AUTH-TRACE] Data users/$uid: role="${loadedUser.role}"');

          // Periksa apakah dokumen users menandai akun sebagai admin
          final isUserDocAdmin = loadedUser.isAdmin ||
              rawData['isAdmin'] == true ||
              rawData['is_admin'] == true ||
              rawData['admin'] == true;

          if (isUserDocAdmin) {
            _currentUser = loadedUser.copyWith(role: 'admin');
            debugPrint('[AUTH-TRACE] Berhasil diverifikasi sebagai ADMIN dari koleksi users!');
            notifyListeners();
            return _currentUser;
          }

          // Periksa apakah dokter terverifikasi
          final isDoctorDoc = loadedUser.isDoctor ||
              rawData['isDoctor'] == true ||
              rawData['is_doctor'] == true ||
              rawData['doctor'] == true ||
              (rawData['specialist'] != null &&
                  rawData['specialist'].toString().trim().isNotEmpty) ||
              (rawData['linkedDoctorId'] != null &&
                  rawData['linkedDoctorId'].toString().trim().isNotEmpty) ||
              (rawData['linked_doctor_id'] != null &&
                  rawData['linked_doctor_id'].toString().trim().isNotEmpty);

          if (isDoctorDoc) {
            _currentUser = loadedUser.isDoctor
                ? loadedUser
                : loadedUser.copyWith(role: 'doctor');
            debugPrint('[AUTH-TRACE] Berhasil diverifikasi sebagai DOKTER: role="${_currentUser?.role}"');
            notifyListeners();
            return _currentUser;
          }

          // Periksa apakah pasien / user terverifikasi atau default-kan ke pasien
          final rawRole = rawData['role']?.toString().trim() ?? '';
          var effectiveUser = (loadedUser.isPatient || loadedUser.role.isEmpty)
              ? (loadedUser.role.isEmpty
                  ? loadedUser.copyWith(role: 'patient')
                  : loadedUser)
              : loadedUser;

          // Jika role di dokumen Firestore sebelumnya kosong atau belum ada,
          // sinkronkan otomatis role: 'patient' agar dokumen di database lengkap
          if (rawRole.isEmpty) {
            try {
              FirebaseFirestore.instance
                  .collection(_kUsersCollection)
                  .doc(uid)
                  .set({'role': 'patient'}, SetOptions(merge: true));
              debugPrint('[AUTH-TRACE] Berhasil mengisikan role default "patient" ke users/$uid');
            } catch (syncErr) {
              debugPrint('[AUTH-TRACE] Gagal sync role default ke Firestore (abaikan jika offline): $syncErr');
            }
          }

          // Migrasi aman on-demand: pasien lama yang belum memiliki NORM
          // diberikan NORM atomik tanpa mengubah UID, ID dokumen, atau riwayat.
          if (effectiveUser.isPatient && effectiveUser.norm.trim().isEmpty) {
            final migratedNorm = await _assignNormIfMissing(uid);
            if (migratedNorm.isNotEmpty) {
              effectiveUser = effectiveUser.copyWith(norm: migratedNorm);
            }
          }

          _currentUser = effectiveUser;

          debugPrint('[AUTH-TRACE] Terverifikasi sebagai PASIEN/USER: role="${effectiveUser.role}"');
          notifyListeners();
          return _currentUser;
        }
      } catch (e) {
        debugPrint('[AUTH-TRACE] Error memeriksa users/$uid: $e');
      }

      // Dokumen tidak ditemukan di admins maupun users
      debugPrint('[AUTH-TRACE] ⚠️ Dokumen tidak ditemukan di admins maupun users untuk UID: $uid');

      // Jika akun terautentikasi resmi di Firebase Auth namun dokumen Firestore belum ada
      // (terkonfirmasi langsung dari server Firestore, bukan karena offline/error jaringan),
      // buatkan dokumen profil default di koleksi 'users' dengan role 'patient'
      // agar akun tidak macet / stuck di loading.
      if (fbUser != null &&
          fbUser.uid == uid &&
          adminCheckCompleted &&
          userCheckCompletedFromServer) {
        debugPrint('[AUTH-TRACE] Otomatis membuat dokumen profil pasien default untuk UID: $uid ...');
        try {
          final defaultName = (fbUser.displayName != null && fbUser.displayName!.trim().isNotEmpty)
              ? fbUser.displayName!.trim()
              : (fbUser.email != null && fbUser.email!.isNotEmpty
                  ? fbUser.email!.split('@').first
                  : 'Pengguna OsteoCare');

          final defaultUser = UserModel(
            uid: uid,
            name: defaultName,
            email: fbUser.email ?? '',
            phone: fbUser.phoneNumber ?? '',
            role: 'patient',
          );

          final assignedNorm = await _assignPatientNormTransaction(
            uid: uid,
            initialProfileData: {
              ...defaultUser.toFirestore(),
              'created_at': FieldValue.serverTimestamp(),
            },
          );

          _currentUser = defaultUser.copyWith(norm: assignedNorm);
          debugPrint('[AUTH-TRACE] Berhasil membuat profil pasien default untuk UID: $uid');
          notifyListeners();
          return _currentUser;
        } catch (autoCreateErr) {
          debugPrint('[AUTH-TRACE] Gagal auto-create profil default di Firestore: $autoCreateErr');
        }
      }

      _currentUser = null;
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('[AUTH-TRACE] Error tidak terduga saat memuat user: $e');
      return _currentUser;
    }
  }

  // ── Register ──────────────────────────────────────────────────────────────

  /// Mendaftarkan pengguna baru ke Firebase Auth dan membuat dokumen Firestore.
  ///
  /// Mengembalikan `null` jika berhasil, atau pesan error jika gagal.
  Future<String?> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    String gender = '',
    String birthDate = '',
    double? weight,
    double? height,
  }) async {
    _isRegistering = true;
    try {
      // 1. Buat akun Firebase Auth
      final credential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final uid = credential.user!.uid;

      // 2. Perbarui displayName di Firebase Auth
      try {
        await credential.user!.updateDisplayName(name.trim());
      } catch (_) {}

      // 3. Buat dokumen Firestore di koleksi 'users' dengan NORM atomik
      final newUser = UserModel(
        uid: uid,
        name: name.trim(),
        email: email.trim(),
        phone: phone.trim(),
        gender: gender,
        birthDate: birthDate,
        weight: weight,
        height: height,
      );

      final String assignedNorm;
      try {
        assignedNorm = await _assignPatientNormTransaction(
          uid: uid,
          initialProfileData: {
            ...newUser.toFirestore(),
            'created_at': FieldValue.serverTimestamp(),
          },
        );
      } catch (firestoreErr) {
        // Rollback akun Auth yang baru dibuat jika pembuatan profil + NORM gagal
        // agar tidak meninggalkan profil kosong atau tanpa NORM.
        try {
          await credential.user?.delete();
        } catch (_) {}
        debugPrint('[AUTH-TRACE] Gagal membuat profil & NORM saat register: $firestoreErr');
        return 'Gagal membuat profil pasien. Silakan coba lagi.';
      }

      // 4. Muat profil dari Firestore untuk sinkronisasi UserModel
      await _loadUserFromFirestore(uid);

      if (_currentUser == null) {
        _currentUser = newUser.copyWith(norm: assignedNorm);
        notifyListeners();
      }

      return null; // sukses
    } on FirebaseAuthException catch (e) {
      debugPrint('[AUTH-TRACE] Gagal register Firebase Auth (${e.code}): ${e.message}');
      return _friendlyAuthError(e);
    } catch (e) {
      return 'Terjadi kesalahan tidak terduga. Silakan coba lagi.';
    } finally {
      _isRegistering = false;
    }
  }

  // ── Login ─────────────────────────────────────────────────────────────────

  /// Login dengan email dan password menggunakan Firebase Auth.
  ///
  /// Mengembalikan `null` jika berhasil, atau pesan error jika gagal.
  Future<String?> login({
    required String email,
    required String password,
  }) async {
    try {
      debugPrint("EMAIL: '${email.trim()}'");
  debugPrint("PASSWORD: '$password'");
      final credential =
          await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      final uid = credential.user!.uid;

      // Muat profil dan verifikasi role dari Firestore
      final user = await _loadUserFromFirestore(uid);

      if (user == null || !user.hasValidRole) {
        // Role pengguna tidak ditemukan atau tidak valid di Firestore
        await FirebaseAuth.instance.signOut();
        _currentUser = null;
        notifyListeners();
        return 'Akun Anda berhasil masuk autentikasi, namun role pengguna tidak ditemukan pada koleksi Firestore. Pastikan akun terdaftar di koleksi "admins" (untuk Admin) atau "users" (untuk Pasien).';
      }

      if (user.isDoctor) {
        await DoctorPresenceService().setOnline(uid, doctorId: uid);
      }

      try {
        DailyTargetService().startListening(forceRefresh: true);
      } catch (_) {}

      return null; // sukses
    } on FirebaseAuthException catch (e) {
      debugPrint('[AUTH-TRACE] Gagal login Firebase Auth (${e.code}): ${e.message}');
      return _friendlyAuthError(e);
    } catch (e) {
      return 'Terjadi kesalahan saat masuk: $e';
    }
  }

  // ── Login Direct (Google Sign-In / SSO) ───────────────────────────────────

  /// Login langsung dengan UserModel yang sudah terautentikasi (Google Sign-In).
  Future<void> loginDirect(UserModel user) async {
    final uid = user.uid.isNotEmpty
        ? user.uid
        : 'google_${user.email.replaceAll('@', '_').replaceAll('.', '_')}';
    final effectiveUser = user.uid.isEmpty ? user.copyWith(uid: uid) : user;

    try {
      final docRef = FirebaseFirestore.instance
          .collection(_kUsersCollection)
          .doc(effectiveUser.uid);

      final doc = await docRef.get();
      if (!doc.exists) {
        if (effectiveUser.isPatient) {
          await _assignPatientNormTransaction(
            uid: effectiveUser.uid,
            initialProfileData: {
              ...effectiveUser.toFirestore(),
              'created_at': FieldValue.serverTimestamp(),
            },
          );
        } else {
          await docRef.set({
            ...effectiveUser.toFirestore(),
            'created_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      } else {
        await docRef.set({
          'name': effectiveUser.name,
          'email': effectiveUser.email,
        }, SetOptions(merge: true));
      }
      await _loadUserFromFirestore(effectiveUser.uid);
    } catch (_) {
      _currentUser = effectiveUser;
      notifyListeners();
    }
    try {
      DailyTargetService().startListening(forceRefresh: true);
    } catch (_) {}
  }

  // ── Logout ────────────────────────────────────────────────────────────────

  /// Keluar dari sesi Firebase dan bersihkan data lokal.
  Future<void> logout() async {
    final uid = _currentUser?.uid ?? '';
    // Jika dokter, set offline terlebih dahulu
    if (_currentUser?.isDoctor == true) {
      if (uid.isNotEmpty) {
        await DoctorPresenceService().setOffline(uid);
      }
    } else if (uid.isNotEmpty) {
      // Jika pasien, set status kehadiran menjadi offline
      await PatientPresenceService().setOffline(uid);
    }
    try {
      ChatService().stopListeningDoctorConversations();
      ChatService().stopListeningPatientConversations();
    } catch (_) {}
    try {
      HistoryService().stopListening();
      HistoryService().clearScreeningHistories();
      ConsultationHistoryService().clear();
    } catch (_) {}
    // Pastikan perubahan Daily Target yang masih antre tersimpan ke Firestore sebelum signOut,
    // lalu bersihkan hanya cache lokal (JANGAN hapus data Daily Target di Firestore).
    try {
      await DailyTargetService().flushPendingWrites();
      DailyTargetService().clearLocalCache();
    } catch (_) {}
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
    _currentUser = null;
    notifyListeners();
  }

  // ── Update Profile ────────────────────────────────────────────────────────

  /// Memperbarui profil pengguna di Firestore dan sinkronisasi _currentUser.
  Future<void> updateProfile({
    String? name,
    String? email,
    String? phone,
    String? gender,
    String? birthDate,
    double? weight,
    double? height,
    String? nik,
    String? birthPlace,
    String? address,
    String? province,
    String? city,
    String? district,
    String? village,
    String? rt,
    String? rw,
    String? postalCode,
    String? maritalStatus,
    String? contactName,
    String? contactPhone,
  }) async {
    final uid = _currentUser?.uid ?? FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    final prevNik = _currentUser?.nik.trim() ?? '';
    final cleanNik = nik?.trim();
    final bool nikChanged =
        cleanNik != null && cleanNik.isNotEmpty && prevNik.isNotEmpty && cleanNik != prevNik;

    final data = <String, dynamic>{};
    if (name != null) data['name'] = name.trim();
    if (email != null) data['email'] = email.trim();
    if (phone != null) data['phone'] = phone.trim();
    if (gender != null) data['gender'] = gender.trim();
    if (birthDate != null) data['birth_date'] = birthDate.trim();
    if (weight != null) data['weight'] = weight;
    if (height != null) data['height'] = height;
    if (cleanNik != null) data['nik'] = cleanNik;
    if (birthPlace != null) data['birth_place'] = birthPlace.trim();
    if (address != null) data['address'] = address.trim();
    if (province != null) data['province'] = province.trim();
    if (city != null) data['city'] = city.trim();
    if (district != null) data['district'] = district.trim();
    if (village != null) data['village'] = village.trim();
    if (rt != null) data['rt'] = rt.trim();
    if (rw != null) data['rw'] = rw.trim();
    if (postalCode != null) data['postal_code'] = postalCode.trim();
    if (maritalStatus != null) data['marital_status'] = maritalStatus.trim();
    if (contactName != null) data['contact_name'] = contactName.trim();
    if (contactPhone != null) data['contact_phone'] = contactPhone.trim();
    if (nikChanged) {
      data['ihs_number'] = '';
      data['satusehat_status'] = '';
      data['satusehat_last_error'] = '';
    }

    if (data.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection(_kUsersCollection)
            .doc(uid)
            .set(data, SetOptions(merge: true));

        if (name != null && name.trim().isNotEmpty) {
          try {
            await FirebaseAuth.instance.currentUser?.updateDisplayName(name.trim());
          } catch (_) {}
        }

        // Refresh UserModel langsung dari Firestore
        await _loadUserFromFirestore(uid);
      } catch (_) {
        // Fallback update memori jika Firestore offline
        _currentUser = _currentUser?.copyWith(
          name: name,
          email: email,
          phone: phone,
          gender: gender,
          birthDate: birthDate,
          weight: weight,
          height: height,
          nik: cleanNik,
          birthPlace: birthPlace?.trim(),
          address: address?.trim(),
          province: province?.trim(),
          city: city?.trim(),
          district: district?.trim(),
          village: village?.trim(),
          rt: rt?.trim(),
          rw: rw?.trim(),
          postalCode: postalCode?.trim(),
          maritalStatus: maritalStatus?.trim(),
          contactName: contactName?.trim(),
          contactPhone: contactPhone?.trim(),
          ihsNumber: nikChanged ? '' : null,
          satusehatStatus: nikChanged ? '' : null,
          satusehatLastError: nikChanged ? '' : null,
        );
        notifyListeners();
      }
    }
  }

  /// Sinkronkan identitas pasien saat ini ke SATUSEHAT Sandbox via FastAPI
  /// dan simpan Nomor IHS serta status integrasi pada dokumen `users/{uid}`.
  ///
  /// Tidak akan memanggil ulang API jika status sudah `synced` dan `ihsNumber` sudah ada,
  /// kecuali `forceRetry == true` saat belum tersinkronisasi.
  Future<SatuSehatSyncResult> syncSatuSehatPatient({
    bool forceRetry = false,
    SatuSehatService? satusehatService,
    http.Client? httpClient,
    List<String>? baseUrlsOverride,
  }) async {
    final user = _currentUser;
    if (user == null || user.uid.isEmpty) {
      return const SatuSehatSyncResult(
        success: false,
        status: 'failed',
        errorType: 'auth_error',
        message: 'Pengguna belum login.',
      );
    }
    if (!user.isPatient) {
      return const SatuSehatSyncResult(
        success: false,
        status: 'failed',
        errorType: 'validation_error',
        message: 'Integrasi IHS hanya berlaku untuk akun pasien.',
      );
    }
    if (user.isSatuSehatSynced) {
      return SatuSehatSyncResult(
        success: true,
        status: 'synced',
        source: 'existing',
        ihsNumber: user.ihsNumber,
        message: 'Nomor IHS SATUSEHAT sudah tersinkronisasi.',
      );
    }
    if (_isSyncingSatuSehat) {
      return const SatuSehatSyncResult(
        success: false,
        status: 'pending',
        errorType: 'in_progress',
        message: 'Sinkronisasi SATUSEHAT sedang berjalan.',
      );
    }
    if (!user.hasSatuSehatIdentityComplete) {
      return const SatuSehatSyncResult(
        success: false,
        status: 'failed',
        errorType: 'validation_error',
        message: 'Lengkapi NIK 16 digit dan seluruh data identitas KTP terlebih dahulu.',
      );
    }

    _isSyncingSatuSehat = true;
    _currentUser = user.copyWith(
      satusehatStatus: 'pending',
      satusehatLastError: '',
    );
    notifyListeners();

    try {
      try {
        await FirebaseFirestore.instance
            .collection(_kUsersCollection)
            .doc(user.uid)
            .set({
          'satusehat_status': 'pending',
          'satusehat_last_error': '',
        }, SetOptions(merge: true));
      } catch (_) {}

      final service = satusehatService ?? SatuSehatService();
      final result = await service.syncPatient(
        user,
        client: httpClient,
        baseUrlsOverride: baseUrlsOverride,
      );

      if (result.success && result.ihsNumber.isNotEmpty) {
        final now = DateTime.now();
        try {
          await FirebaseFirestore.instance
              .collection(_kUsersCollection)
              .doc(user.uid)
              .set({
            'ihs_number': result.ihsNumber,
            'satusehat_status': 'synced',
            'satusehat_last_error': '',
            'satusehat_synced_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
          await _loadUserFromFirestore(user.uid);
        } catch (_) {
          _currentUser = _currentUser?.copyWith(
            ihsNumber: result.ihsNumber,
            satusehatStatus: 'synced',
            satusehatLastError: '',
            satusehatSyncedAt: now,
          );
          notifyListeners();
        }
        return result;
      }

      final errMsg = result.message.isNotEmpty
          ? result.message
          : 'Sinkronisasi SATUSEHAT gagal.';
      try {
        await FirebaseFirestore.instance
            .collection(_kUsersCollection)
            .doc(user.uid)
            .set({
          'satusehat_status': 'failed',
          'satusehat_last_error': errMsg,
        }, SetOptions(merge: true));
        await _loadUserFromFirestore(user.uid);
      } catch (_) {
        _currentUser = _currentUser?.copyWith(
          satusehatStatus: 'failed',
          satusehatLastError: errMsg,
        );
        notifyListeners();
      }
      return result;
    } finally {
      _isSyncingSatuSehat = false;
      notifyListeners();
    }
  }

  // ── Delete Account ────────────────────────────────────────────────────────

  /// Menghapus seluruh data pengguna dari Firestore (termasuk subcollection)
  /// dan menghapus akun dari Firebase Authentication.
  ///
  /// Mengembalikan [DeleteAccountResult] yang menandakan status keberhasilan
  /// atau pesan kesalahan yang ramah pengguna.
  Future<DeleteAccountResult> deleteAccount() async {
    User? firebaseUser;
    try {
      firebaseUser = FirebaseAuth.instance.currentUser;
    } catch (_) {}

    final uid = _currentUser?.uid ?? firebaseUser?.uid;
    if (uid == null || uid.isEmpty) {
      return const DeleteAccountResult.error('Pengguna tidak ditemukan atau sesi telah berakhir.');
    }

    try {
      // 1. Matikan presence dokter / pasien jika aktif
      try {
        if (_currentUser?.isDoctor == true) {
          await DoctorPresenceService().setOffline(uid);
        } else {
          await PatientPresenceService().setOffline(uid);
        }
      } catch (_) {}

      // 2. Hapus seluruh data pengguna pada Firestore
      try {
        final firestore = FirebaseFirestore.instance;
        final userDocRef = firestore.collection(_kUsersCollection).doc(uid);

        // Hapus subcollection riwayat_skrining
        final screeningSnap = await userDocRef.collection('riwayat_skrining').get();
        for (final doc in screeningSnap.docs) {
          await doc.reference.delete();
        }

        // Hapus subcollection riwayat_konsultasi jika ada
        final consultationSnap = await userDocRef.collection('riwayat_konsultasi').get();
        for (final doc in consultationSnap.docs) {
          await doc.reference.delete();
        }

        // Hapus subcollection Daily Target (hanya saat hapus akun permanen)
        final dailyTargetSummarySnap = await userDocRef.collection('daily_target').get();
        for (final doc in dailyTargetSummarySnap.docs) {
          await doc.reference.delete();
        }
        final dailyTargetHistorySnap = await userDocRef.collection('daily_target_history').get();
        for (final doc in dailyTargetHistorySnap.docs) {
          await doc.reference.delete();
        }
        final legacyDailyTargetsSnap = await userDocRef.collection('daily_targets').get();
        for (final doc in legacyDailyTargetsSnap.docs) {
          await doc.reference.delete();
        }

        // Hapus status presence
        await firestore.collection('patient_presence').doc(uid).delete().catchError((_) {});
        await firestore.collection('doctor_presence').doc(uid).delete().catchError((_) {});

        // Hapus dari koleksi admins jika ada
        await firestore.collection(_kAdminsCollection).doc(uid).delete().catchError((_) {});

        // Hapus dokumen utama users/{uid}
        await userDocRef.delete();
      } catch (e) {
        if (e is FirebaseException && e.code == 'permission-denied') {
          return const DeleteAccountResult.error(
            'Gagal menghapus data: Izin ditolak. Silakan coba lagi nanti.',
          );
        }
      }

      // 3. Hapus akun pengguna dari Firebase Authentication
      if (firebaseUser != null) {
        await firebaseUser.delete();
      }

      // 4. Bersihkan state in-memory dan listener
      _currentUser = null;
      try {
        HistoryService().clearScreeningHistories();
        DailyTargetService().clearLocalCache();
      } catch (_) {}
      notifyListeners();

      return const DeleteAccountResult.success();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        return const DeleteAccountResult.error(
          'Demi keamanan akun Anda, tindakan ini memerlukan autentikasi terbaru. Silakan logout dan login kembali sebelum menghapus akun.',
          isRecentLoginRequired: true,
        );
      }
      return DeleteAccountResult.error(_friendlyAuthError(e));
    } catch (e) {
      return const DeleteAccountResult.error(
        'Gagal menghapus akun. Silakan periksa koneksi internet Anda dan coba lagi.',
      );
    }
  }
}

/// Hasil eksekusi penghapusan akun.
class DeleteAccountResult {
  final bool isSuccess;
  final String message;
  final bool isRecentLoginRequired;

  const DeleteAccountResult.success()
      : isSuccess = true,
        message = '',
        isRecentLoginRequired = false;

  const DeleteAccountResult.error(
    this.message, {
    this.isRecentLoginRequired = false,
  }) : isSuccess = false;
}
