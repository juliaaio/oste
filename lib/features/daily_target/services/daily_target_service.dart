import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:oste/features/daily_target/models/daily_target_item.dart';
import 'package:oste/features/daily_target/models/daily_target_record.dart';
import 'package:oste/services/user_service.dart';

/// Layanan Pengelolaan Data Daily Target & Streak Asli Pengguna OsteoCare
///
/// Menggunakan data asli 100% tanpa data dummy.
/// Bekerja mandiri tanpa ketergantungan pada kabel data USB atau server lokal.
/// Menggunakan sinkronisasi ganda: In-memory cache + Cloud Firestore realtime + offline persistence.
class DailyTargetService extends ChangeNotifier {
  static final DailyTargetService _instance = DailyTargetService._internal();
  factory DailyTargetService() => _instance;

  DailyTargetService._internal() {
    initService();
  }

  int _streak = 0; // Default awal 0 untuk akun baru (kosong)
  DailyTargetRecord? _todayRecord;
  final Map<String, DailyTargetRecord> _recordsMap = {};
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _historySub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _userSub;
  StreamSubscription<User?>? _authSub;
  String? _activeListeningUid;
  bool _initialized = false;

  /// Jumlah streak saat ini
  int get currentStreak => _streak;

  /// Apakah target hari ini sudah selesai (tombol "Selesai" ditekan)
  bool get isTodayCompleted => _todayRecord?.isCompleted == true;

  /// Rekaman target hari ini
  DailyTargetRecord get todayRecord {
    if (_todayRecord == null) {
      _initTodayRecord();
    }
    return _todayRecord!;
  }

  /// Daftar riwayat harian yang sudah selesai (diurutkan tanggal terbaru ke terlama)
  List<DailyTargetRecord> get historyRecords {
    final list = _recordsMap.values.where((r) => r.isCompleted).toList();
    list.sort((a, b) => b.date.compareTo(a.date));
    return list;
  }

  /// Warna utama api berdasarkan aturan streak:
  /// - 1 s/d 29: Oranye / Orange (#FFA726 / #FF9800)
  /// - 30 s/d 49: Ungu / Purple (#9C27B0 / #7C3AED)
  /// - >= 50: Ungu (#7C3AED)
  Color get activeFlameColor {
    if (_streak >= 30) {
      return const Color(0xFF7C3AED); // Ungu
    }
    return const Color(0xFFFF9800); // Oranye
  }

  /// Gradient warna api aktif
  LinearGradient get activeFlameGradient {
    if (_streak >= 30) {
      return const LinearGradient(
        colors: [Color(0xFFA855F7), Color(0xFF7C3AED)],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      );
    }
    return const LinearGradient(
      colors: [Color(0xFFFFB74D), Color(0xFFFF7043)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    );
  }

  /// Gradient latar belakang card Current Streak
  LinearGradient get streakCardGradient {
    if (_streak >= 30) {
      return const LinearGradient(
        colors: [Color(0xFF8B5CF6), Color(0xFF6D28D9)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      );
    }
    return const LinearGradient(
      colors: [Color(0xFFFFA726), Color(0xFFFF7043)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );
  }

  /// Warna api saat ini:
  /// Jika target hari ini belum diisi/selesai -> ABU-ABU (#9E9E9E).
  /// Jika sudah selesai -> Oranye atau Ungu sesuai jumlah streak.
  Color get currentFlameColor {
    if (!isTodayCompleted) {
      return const Color(0xFF9E9E9E); // Abu-abu saat belum mengisi hari ini
    }
    return activeFlameColor;
  }

  /// Status 7 hari terakhir (6 hari ke belakang s/d hari ini) untuk pill bar:
  /// true = api menyala (selesai), false = api abu-abu (tidak selesai).
  /// Menggunakan 100% data riwayat asli pengguna tanpa data tiruan.
  List<bool> get last7DaysStatus {
    final now = DateTime.now();
    final List<bool> statuses = [];
    // 6 hari ke belakang sampai hari ini (total 7 slot)
    for (int i = 6; i >= 0; i--) {
      final d = now.subtract(Duration(days: i));
      final dStr = _formatDateKey(d);
      if (i == 0) {
        // Hari ini
        statuses.add(isTodayCompleted);
      } else {
        final rec = _recordsMap[dStr];
        // Hanya bernilai true jika memang ada catatan riwayat asli dan selesai
        statuses.add(rec != null && rec.isCompleted);
      }
    }
    return statuses;
  }

  String _formatDateKey(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  /// Inisialisasi awal service dan listener Firestore
  void initService() {
    if (_initialized) return;
    _initialized = true;

    _initTodayRecord();

    // Pantau perubahan status otentikasi agar data otomatis berganti sesuai user yang login
    try {
      _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user != null) {
          startListening();
        } else {
          _resetStateForLogout();
        }
      });
    } catch (_) {}

    startListening();
  }

  void _resetStateForLogout() {
    _activeListeningUid = null;
    _historySub?.cancel();
    _userSub?.cancel();
    _streak = 0;
    _recordsMap.clear();
    _todayRecord = null;
    _initTodayRecord();
    notifyListeners();
  }

  void _initTodayRecord() {
    final now = DateTime.now();
    final todayKey = _formatDateKey(now);
    if (_todayRecord == null || _todayRecord!.dateStr != todayKey) {
      _todayRecord = _recordsMap[todayKey] ??
          DailyTargetRecord.newForDate(now, currentStreak: _streak);
    }
  }

  /// Mulai sinkronisasi realtime dengan Firestore berdasarkan akun user login
  void startListening() {
    final uid = FirebaseAuth.instance.currentUser?.uid ??
        UserService().currentUser?.uid ??
        '';

    if (uid.isEmpty) return;
    if (uid == _activeListeningUid) return;

    _activeListeningUid = uid;
    _historySub?.cancel();
    _userSub?.cancel();

    // Bersihkan data lama jika berganti akun
    _recordsMap.clear();
    _todayRecord = null;
    _initTodayRecord();

    try {
      // 1. Muat profil streak asli dari dokumen user di Firestore
      _userSub = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots(includeMetadataChanges: true)
          .listen((userDoc) {
        if (userDoc.exists && userDoc.data() != null) {
          final data = userDoc.data()!;
          if (data['dailyTargetStreak'] != null) {
            final int s = (data['dailyTargetStreak'] as num).toInt();
            _streak = s >= 0 ? s : 0;
          }
        }
        notifyListeners();
      }, onError: (e) {
        debugPrint('[DailyTargetService] Note: userDoc streak listener: $e');
      });

      // 2. Dengarkan subkoleksi daily_targets asli milik user
      _historySub = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('daily_targets')
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
        final now = DateTime.now();
        final todayKey = _formatDateKey(now);

        for (final doc in snapshot.docs) {
          final data = doc.data();
          final record = DailyTargetRecord.fromMap(data, defaultDateStr: doc.id);
          _recordsMap[record.dateStr] = record;

          if (record.dateStr == todayKey) {
            _todayRecord = record;
            if (record.isCompleted && record.streakOnDate > 0) {
              _streak = record.streakOnDate;
            }
          }
        }
        notifyListeners();
      }, onError: (e) {
        debugPrint('[DailyTargetService] Note: daily_targets listener: $e');
      });
    } catch (e) {
      debugPrint('[DailyTargetService] startListening error: $e');
    }
  }

  /// Toggle status checklist item pada target hari ini
  void toggleItem(String itemId, bool isChecked) {
    if (_todayRecord == null) _initTodayRecord();

    final items = List<DailyTargetItem>.from(_todayRecord!.items);
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx >= 0) {
      items[idx].isCompleted = isChecked;
      _todayRecord = _todayRecord!.copyWith(items: items);
      _recordsMap[_todayRecord!.dateStr] = _todayRecord!;
      notifyListeners();
    }
  }

  /// Menyimpan target harian saat tombol "Selesai" ditekan:
  /// - Menandai target hari ini sebagai 'isCompleted = true'
  /// - Menambah streak +1 (jika akun baru dari 0 jadi 1 streak)
  /// - Maksimal bertambah 1 kali per hari
  /// - Menyimpan seketika di memori lokal & Firestore
  Future<void> saveToday() async {
    if (_todayRecord == null) _initTodayRecord();

    final now = DateTime.now();
    final bool wasAlreadyCompleted = _todayRecord!.isCompleted;

    // Tambah streak jika hari ini baru pertama kali diselesaikan
    if (!wasAlreadyCompleted) {
      _streak += 1;
    }

    _todayRecord = _todayRecord!.copyWith(
      isCompleted: true,
      completedAt: now,
      streakOnDate: _streak,
    );
    _recordsMap[_todayRecord!.dateStr] = _todayRecord!;
    notifyListeners();

    // Simpan ke Firestore secara aman (tanpa memblokir jika offline/tanpa kabel USB)
    final uid = FirebaseAuth.instance.currentUser?.uid ??
        UserService().currentUser?.uid ??
        '';

    if (uid.isNotEmpty) {
      try {
        // 1. Simpan dokumen hari ini di subkoleksi users/{uid}/daily_targets/{dateStr}
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('daily_targets')
            .doc(_todayRecord!.dateStr)
            .set(_todayRecord!.toMap(), SetOptions(merge: true));

        // 2. Simpan streak & tanggal terakhir di dokumen profil user
        await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .set({
          'dailyTargetStreak': _streak,
          'lastDailyTargetDate': _todayRecord!.dateStr,
          'lastDailyTargetCompleted': true,
        }, SetOptions(merge: true));

        debugPrint('[DailyTargetService] Berhasil menyimpan Daily Target asli ke Firestore.');
      } catch (e) {
        debugPrint('[DailyTargetService] Catatan penyimpanan cloud (tersimpan lokal): $e');
      }
    }
  }

  @override
  void dispose() {
    _historySub?.cancel();
    _userSub?.cancel();
    _authSub?.cancel();
    super.dispose();
  }
}
