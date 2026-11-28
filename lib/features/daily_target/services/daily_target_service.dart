import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:oste/features/daily_target/models/daily_target_item.dart';
import 'package:oste/features/daily_target/models/daily_target_record.dart';
import 'package:oste/services/user_service.dart';

/// Layanan Pengelolaan Data Daily Target & Streak Pengguna OsteoCare.
///
/// Seluruh data Daily Target disimpan permanen di Cloud Firestore:
/// - `users/{uid}/daily_target/summary` (ringkasan streak & progres hari ini)
/// - `users/{uid}/daily_target_history/{YYYY-MM-DD}` (checklist & progres per tanggal)
class DailyTargetService extends ChangeNotifier {
  static final DailyTargetService _instance = DailyTargetService._internal();
  factory DailyTargetService() => _instance;

  DailyTargetService._internal() {
    initService();
  }

  static const String _kUsersCollection = 'users';
  static const String _kSummaryCollection = 'daily_target';
  static const String _kSummaryDocId = 'summary';
  static const String _kHistoryCollection = 'daily_target_history';
  static const String _kLegacyHistoryCollection = 'daily_targets';
  static const Duration _kWriteTimeout = Duration(seconds: 6);

  int _streak = 0; // Default awal 0 untuk akun baru (kosong)
  String _lastCompletedDate = '';
  DailyTargetRecord? _todayRecord;
  final Map<String, DailyTargetRecord> _recordsMap = {};
  final Set<String> _persistedHistoryDates = {};
  final Set<String> _dirtyDates = {};

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _summarySub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _historySub;
  StreamSubscription<User?>? _authSub;
  VoidCallback? _userListener;

  String? _activeListeningUid;
  bool _listenersHealthy = false;
  bool _initialized = false;
  bool _legacyCheckedForUid = false;
  Future<void> _writeChain = Future.value();

  bool get _isFirebaseReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  String _resolveCurrentUid() {
    String authUid = '';
    if (_isFirebaseReady) {
      try {
        authUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      } catch (_) {}
    }
    if (authUid.isNotEmpty) return authUid;
    try {
      return UserService().currentUser?.uid ?? '';
    } catch (_) {
      return '';
    }
  }

  /// Jumlah streak saat ini
  int get currentStreak => _streak;

  /// Tanggal terakhir user menyelesaikan Daily Target (`yyyy-MM-dd`)
  String get lastCompletedDate => _lastCompletedDate;

  /// Apakah target hari ini sudah selesai (tombol "Selesai" ditekan)
  bool get isTodayCompleted => todayRecord.isCompleted;

  /// Rekaman target hari ini
  DailyTargetRecord get todayRecord {
    _ensureTodayRecord();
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
    for (int i = 6; i >= 0; i--) {
      final d = now.subtract(Duration(days: i));
      final dStr = _formatDateKey(d);
      if (i == 0) {
        statuses.add(isTodayCompleted);
      } else {
        final rec = _recordsMap[dStr];
        statuses.add(rec != null && rec.isCompleted);
      }
    }
    return statuses;
  }

  String _formatDateKey(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }

  /// Inisialisasi awal service dan listener otentikasi
  void initService() {
    if (_initialized) return;
    _initialized = true;

    _ensureTodayRecord();

    if (_isFirebaseReady) {
      try {
        _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
          if (user != null) {
            startListening();
          } else if (_resolveCurrentUid().isEmpty) {
            clearLocalCache();
          }
        });
      } catch (_) {}
    }

    try {
      _userListener = () {
        final uid = _resolveCurrentUid();
        if (uid.isNotEmpty) {
          startListening();
        } else {
          clearLocalCache();
        }
      };
      UserService().addListener(_userListener!);
    } catch (_) {}

    startListening();
  }

  /// Membersihkan HANYA cache lokal di memori (misal saat logout).
  /// TIDAK PERNAH menghapus data Daily Target di Firestore.
  void clearLocalCache() {
    final bool alreadyReset = _activeListeningUid == null &&
        !_listenersHealthy &&
        _summarySub == null &&
        _historySub == null &&
        _streak == 0 &&
        _lastCompletedDate.isEmpty &&
        _recordsMap.isEmpty &&
        _persistedHistoryDates.isEmpty &&
        _dirtyDates.isEmpty &&
        (_todayRecord == null ||
            (!_todayRecord!.isCompleted && _todayRecord!.completedCount == 0));

    _activeListeningUid = null;
    _listenersHealthy = false;
    _legacyCheckedForUid = false;
    _summarySub?.cancel();
    _summarySub = null;
    _historySub?.cancel();
    _historySub = null;
    _streak = 0;
    _lastCompletedDate = '';
    _recordsMap.clear();
    _persistedHistoryDates.clear();
    _dirtyDates.clear();
    _todayRecord = null;
    _ensureTodayRecord();
    if (!alreadyReset) {
      notifyListeners();
    }
  }

  /// Menunggu seluruh antrean penyimpanan ke Firestore selesai (digunakan sebelum logout).
  Future<void> flushPendingWrites() async {
    try {
      await _writeChain.timeout(
        const Duration(seconds: 3),
        onTimeout: () {},
      );
    } catch (_) {}
  }

  void _ensureTodayRecord() {
    final now = DateTime.now();
    final todayKey = _formatDateKey(now);
    if (_todayRecord == null || _todayRecord!.dateStr != todayKey) {
      _todayRecord = _recordsMap[todayKey] ??
          DailyTargetRecord.newForDate(now, currentStreak: _streak);
    }
  }

  /// Membangun payload dokumen `users/{uid}/daily_target/summary`
  Map<String, dynamic> buildSummaryPayload({
    DailyTargetRecord? recordOverride,
    bool useServerTimestamp = true,
  }) {
    final rec = recordOverride ?? todayRecord;
    return <String, dynamic>{
      'currentStreak': _streak,
      'todayProgress': rec.progressRatio,
      'todayPercentage': rec.progressPercentage,
      'completedTarget': rec.completedCount,
      'totalTarget': rec.totalCount,
      'lastCompletedDate': _lastCompletedDate,
      'todayCompleted': rec.isCompleted,
      'date': rec.dateStr,
      'updatedAt': useServerTimestamp
          ? FieldValue.serverTimestamp()
          : Timestamp.now(),
    };
  }

  /// Menghidrasi state lokal dari data Firestore (summary + daftar history).
  /// Juga digunakan oleh unit test untuk memverifikasi alur reload pasca-login.
  @visibleForTesting
  void hydrateFromFirestoreData({
    Map<String, dynamic>? summaryData,
    Map<String, Map<String, dynamic>> historyDocs = const {},
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final todayKey = _formatDateKey(now);

    if (summaryData != null) {
      _applySummaryData(summaryData);
    }

    for (final entry in historyDocs.entries) {
      final record = DailyTargetRecord.fromMap(
        entry.value,
        defaultDateStr: entry.key,
      );
      _persistedHistoryDates.add(record.dateStr);
      _recordsMap[record.dateStr] = record;
      if (record.dateStr == todayKey) {
        _todayRecord = record;
      }
    }

    _syncDerivedLastCompletedAndToday(todayKey, now: now);
    notifyListeners();
  }

  void _applySummaryData(Map<String, dynamic> data) {
    final dynamic rawStreak =
        data['currentStreak'] ?? data['dailyTargetStreak'];
    if (rawStreak is num) {
      final s = rawStreak.toInt();
      _streak = s >= 0 ? s : 0;
    }

    final rawLastDate =
        (data['lastCompletedDate'] ?? data['lastDailyTargetDate'])?.toString();
    if (rawLastDate != null && rawLastDate.isNotEmpty) {
      _lastCompletedDate = rawLastDate;
    }
  }

  void _syncDerivedLastCompletedAndToday(
    String todayKey, {
    DateTime? now,
  }) {
    // Pastikan _todayRecord sesuai tanggal hari ini (gunakan cache/rekaman hari ini jika ada)
    final todayRec = _recordsMap[todayKey];
    if (todayRec != null) {
      _todayRecord = todayRec;
      if (todayRec.isCompleted &&
          todayRec.streakOnDate > 0 &&
          _streak == 0) {
        _streak = todayRec.streakOnDate;
      }
    } else {
      final currentNow = now ?? DateTime.now();
      _todayRecord =
          DailyTargetRecord.newForDate(currentNow, currentStreak: _streak);
    }

    // Jika _lastCompletedDate belum terisi, turunkan dari history terbaru yang selesai
    if (_lastCompletedDate.isEmpty) {
      final completed = historyRecords;
      if (completed.isNotEmpty) {
        _lastCompletedDate = completed.first.dateStr;
      }
    }
  }

  DocumentReference<Map<String, dynamic>> _summaryDocRef(String uid) {
    return FirebaseFirestore.instance
        .collection(_kUsersCollection)
        .doc(uid)
        .collection(_kSummaryCollection)
        .doc(_kSummaryDocId);
  }

  CollectionReference<Map<String, dynamic>> _historyColRef(String uid) {
    return FirebaseFirestore.instance
        .collection(_kUsersCollection)
        .doc(uid)
        .collection(_kHistoryCollection);
  }

  /// Mulai sinkronisasi realtime & ambil data awal dari Cloud Firestore untuk akun user login.
  void startListening({bool forceRefresh = false}) {
    if (!_isFirebaseReady) return;

    final uid = _resolveCurrentUid();
    if (uid.isEmpty) return;

    final String? prevTodayKey = _todayRecord?.dateStr;
    _ensureTodayRecord();
    if (prevTodayKey != null && _todayRecord?.dateStr != prevTodayKey) {
      notifyListeners();
    }

    if (uid == _activeListeningUid && _listenersHealthy && !forceRefresh) {
      return;
    }

    final bool isAccountChange = uid != _activeListeningUid;
    _activeListeningUid = uid;
    _listenersHealthy = true;

    _summarySub?.cancel();
    _historySub?.cancel();

    if (isAccountChange) {
      _legacyCheckedForUid = false;
      _streak = 0;
      _lastCompletedDate = '';
      _recordsMap.clear();
      _persistedHistoryDates.clear();
      _dirtyDates.clear();
      _todayRecord = null;
      _ensureTodayRecord();
    }

    try {
      // 1. Ambil snapshot awal langsung dari Firestore agar data segera sinkron saat login
      unawaited(_loadInitialFromFirestore(uid));

      // 2. Listener realtime dokumen summary: users/{uid}/daily_target/summary
      _summarySub = _summaryDocRef(uid)
          .snapshots(includeMetadataChanges: true)
          .listen((docSnap) {
        if (_activeListeningUid != uid) return;
        final todayKey = _formatDateKey(DateTime.now());
        if (docSnap.metadata.isFromCache && _dirtyDates.contains(todayKey)) {
          return;
        }
        if (docSnap.exists && docSnap.data() != null) {
          _applySummaryData(docSnap.data()!);
          _syncDerivedLastCompletedAndToday(todayKey);
          notifyListeners();
        }
      }, onError: (e) {
        _listenersHealthy = false;
        debugPrint('[DailyTargetService] Note summary listener: $e');
      });

      // 3. Listener realtime subkoleksi riwayat: users/{uid}/daily_target_history
      _historySub = _historyColRef(uid)
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
        if (_activeListeningUid != uid) return;
        final todayKey = _formatDateKey(DateTime.now());
        _applyHistorySnapshotDocs(
          snapshot.docs,
          todayKey: todayKey,
          removeMissing: !snapshot.metadata.isFromCache && _dirtyDates.isEmpty,
        );
        notifyListeners();
      }, onError: (e) {
        _listenersHealthy = false;
        debugPrint('[DailyTargetService] Note history listener: $e');
      });
    } catch (e) {
      _listenersHealthy = false;
      debugPrint('[DailyTargetService] startListening error: $e');
    }
  }

  void _applyHistorySnapshotDocs(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs, {
    required String todayKey,
    required bool removeMissing,
  }) {
    final incomingDates = <String>{};
    for (final doc in docs) {
      final record = DailyTargetRecord.fromMap(doc.data(), defaultDateStr: doc.id);
      incomingDates.add(record.dateStr);
      _persistedHistoryDates.add(record.dateStr);

      if (!_dirtyDates.contains(record.dateStr)) {
        _recordsMap[record.dateStr] = record;
      }
    }

    if (removeMissing) {
      _recordsMap.removeWhere(
        (key, _) => !incomingDates.contains(key) && !_dirtyDates.contains(key),
      );
    }

    _syncDerivedLastCompletedAndToday(todayKey);
  }

  Future<void> _loadInitialFromFirestore(String uid) async {
    try {
      final results = await Future.wait([
        _summaryDocRef(uid).get(),
        _historyColRef(uid).get(),
      ]);

      if (_activeListeningUid != uid) return;

      final summarySnap =
          results[0] as DocumentSnapshot<Map<String, dynamic>>;
      final historySnap =
          results[1] as QuerySnapshot<Map<String, dynamic>>;
      final todayKey = _formatDateKey(DateTime.now());

      if (summarySnap.exists && summarySnap.data() != null) {
        _applySummaryData(summarySnap.data()!);
      }

      if (historySnap.docs.isNotEmpty) {
        _applyHistorySnapshotDocs(
          historySnap.docs,
          todayKey: todayKey,
          removeMissing: _dirtyDates.isEmpty,
        );
      } else {
        _syncDerivedLastCompletedAndToday(todayKey);
      }

      // Jika struktur baru belum ada sama sekali, cek data legacy sekali untuk migrasi otomatis
      if (!summarySnap.exists &&
          historySnap.docs.isEmpty &&
          !_legacyCheckedForUid) {
        _legacyCheckedForUid = true;
        await _migrateLegacyFirestoreIfAny(uid, todayKey);
      } else if (summarySnap.exists && summarySnap.data() != null) {
        // Jika summary di Firestore masih menyimpan tanggal hari kemarin sementara hari sudah berganti,
        // perbarui field progres hari ini pada summary agar konsisten tanpa mengubah currentStreak.
        final sData = summarySnap.data()!;
        final summaryDate = sData['date']?.toString() ?? '';
        final int oldCompleted =
            (sData['completedTarget'] as num?)?.toInt() ?? 0;
        final bool hasTodayDoc = _recordsMap.containsKey(todayKey);
        if (summaryDate.isNotEmpty &&
            summaryDate.compareTo(todayKey) < 0 &&
            !hasTodayDoc &&
            oldCompleted > 0 &&
            !_dirtyDates.contains(todayKey)) {
          unawaited(_syncSummaryOnlyToFirestore(uid));
        }
      }

      notifyListeners();
    } catch (e) {
      debugPrint('[DailyTargetService] Initial load note: $e');
    }
  }

  /// Migrasi data legacy (`users/{uid}.dailyTargetStreak` & `users/{uid}/daily_targets`)
  /// jika akun pengguna sebelumnya sudah punya progres sebelum pembaruan struktur.
  Future<void> _migrateLegacyFirestoreIfAny(String uid, String todayKey) async {
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection(_kUsersCollection)
          .doc(uid)
          .get();
      final legacySnap = await FirebaseFirestore.instance
          .collection(_kUsersCollection)
          .doc(uid)
          .collection(_kLegacyHistoryCollection)
          .get();

      if (_activeListeningUid != uid) return;

      final bool hasLegacyUserStreak = userDoc.exists &&
          userDoc.data() != null &&
          userDoc.data()!['dailyTargetStreak'] != null;
      final bool hasLegacyHistory = legacySnap.docs.isNotEmpty;

      if (!hasLegacyUserStreak && !hasLegacyHistory) return;

      if (hasLegacyUserStreak) {
        _applySummaryData(userDoc.data()!);
      }

      if (hasLegacyHistory) {
        _applyHistorySnapshotDocs(
          legacySnap.docs,
          todayKey: todayKey,
          removeMissing: false,
        );
      } else {
        _syncDerivedLastCompletedAndToday(todayKey);
      }

      // Tulis ke struktur baru secara atomik agar sinkron seterusnya
      final batch = FirebaseFirestore.instance.batch();
      for (final rec in _recordsMap.values) {
        batch.set(
          _historyColRef(uid).doc(rec.dateStr),
          rec.toHistoryFirestoreMap(includeCreatedAt: true),
          SetOptions(merge: true),
        );
        _persistedHistoryDates.add(rec.dateStr);
      }
      batch.set(
        _summaryDocRef(uid),
        buildSummaryPayload(),
        SetOptions(merge: true),
      );
      await batch.commit().timeout(_kWriteTimeout);
    } catch (e) {
      debugPrint('[DailyTargetService] Migrasi legacy note: $e');
    }
  }

  /// Toggle status checklist item pada target hari ini dan langsung simpan ke Cloud Firestore.
  ///
  /// Aturan progress & streak yang sudah ada tetap dipertahankan:
  /// - Checklist item diperbarui -> jumlah target selesai & persentase progress terhitung ulang
  /// - Perubahan disimpan permanen ke `daily_target/summary` & `daily_target_history/{date}`
  Future<void> toggleItem(String itemId, bool isChecked) async {
    _ensureTodayRecord();

    final items = List<DailyTargetItem>.from(_todayRecord!.items);
    final idx = items.indexWhere((i) => i.id == itemId);
    if (idx < 0) return;

    items[idx].isCompleted = isChecked;
    final dateStr = _todayRecord!.dateStr;
    _todayRecord = _todayRecord!.copyWith(items: items);
    _recordsMap[dateStr] = _todayRecord!;
    _dirtyDates.add(dateStr);
    notifyListeners();

    await _enqueueSyncToFirestore(dateStr: dateStr, rethrowErrors: false);
  }

  /// Menyimpan target harian saat tombol "Selesai" ditekan:
  /// - Menandai target hari ini sebagai `completed = true`
  /// - Menambah streak +1 (jika akun baru dari 0 jadi 1 streak, maksimal 1 kali per hari)
  /// - Menyimpan ke `users/{uid}/daily_target/summary` dan `users/{uid}/daily_target_history/{dateStr}`
  Future<void> saveToday() async {
    _ensureTodayRecord();

    final now = DateTime.now();
    final dateStr = _todayRecord!.dateStr;
    final prevRecord = _todayRecord!;
    final prevStreak = _streak;
    final prevLastCompletedDate = _lastCompletedDate;
    final bool wasAlreadyCompleted = prevRecord.isCompleted;

    // Tambah streak jika hari ini baru pertama kali diselesaikan (sesuai aturan yang sudah ada)
    if (!wasAlreadyCompleted) {
      _streak += 1;
    }
    _lastCompletedDate = dateStr;

    _todayRecord = prevRecord.copyWith(
      isCompleted: true,
      completedAt: prevRecord.completedAt ?? now,
      streakOnDate: _streak,
    );
    _recordsMap[dateStr] = _todayRecord!;
    _dirtyDates.add(dateStr);
    notifyListeners();

    try {
      await _enqueueSyncToFirestore(dateStr: dateStr, rethrowErrors: true);
    } on FirebaseException catch (e) {
      // Rollback state lokal bila Firestore menolak penyimpanan (mis. permission-denied)
      _streak = prevStreak;
      _lastCompletedDate = prevLastCompletedDate;
      _todayRecord = prevRecord;
      _recordsMap[dateStr] = prevRecord;
      _dirtyDates.remove(dateStr);
      notifyListeners();
      debugPrint(
          '[DailyTargetService] Gagal menyimpan Daily Target ke Firestore (${e.code}): ${e.message}');
      rethrow;
    }
  }

  Future<void> _enqueueSyncToFirestore({
    required String dateStr,
    required bool rethrowErrors,
  }) {
    final uid = _resolveCurrentUid();
    if (uid.isEmpty || !_isFirebaseReady) {
      _dirtyDates.remove(dateStr);
      return Future.value();
    }

    final Future<void> nextWrite = _writeChain.then((_) async {
      await _syncStateToFirestore(
        uid: uid,
        dateStr: dateStr,
        rethrowErrors: rethrowErrors,
      );
    });

    // Pastikan rantai _writeChain tidak pernah rusak agar operasi berikutnya tetap berjalan
    _writeChain = nextWrite.catchError((_) {});
    return nextWrite;
  }

  Future<void> _syncStateToFirestore({
    required String uid,
    required String dateStr,
    required bool rethrowErrors,
  }) async {
    try {
      final recordToWrite = _recordsMap[dateStr] ?? _todayRecord;
      if (recordToWrite == null) return;

      final bool needCreatedAt =
          !_persistedHistoryDates.contains(dateStr) &&
              recordToWrite.createdAt == null;

      final batch = FirebaseFirestore.instance.batch();
      batch.set(
        _historyColRef(uid).doc(dateStr),
        recordToWrite.toHistoryFirestoreMap(includeCreatedAt: needCreatedAt),
        SetOptions(merge: true),
      );
      batch.set(
        _summaryDocRef(uid),
        buildSummaryPayload(recordOverride: recordToWrite),
        SetOptions(merge: true),
      );

      await batch.commit().timeout(_kWriteTimeout);
      _persistedHistoryDates.add(dateStr);
      debugPrint(
          '[DailyTargetService] Sinkronisasi Daily Target ke Firestore berhasil ($dateStr).');
    } on TimeoutException {
      // Saat offline/lambat, Firestore offline persistence tetap mengantrekan penulisan.
      _persistedHistoryDates.add(dateStr);
      debugPrint(
          '[DailyTargetService] Offline/lambat: Daily Target ($dateStr) antri di persistence Firestore.');
    } on FirebaseException catch (e) {
      debugPrint(
          '[DailyTargetService] Error Firestore saat menyimpan Daily Target (${e.code}): ${e.message}');
      if (rethrowErrors) rethrow;
    } catch (e) {
      debugPrint('[DailyTargetService] Error menyimpan Daily Target: $e');
      if (rethrowErrors) rethrow;
    } finally {
      _dirtyDates.remove(dateStr);
    }
  }

  Future<void> _syncSummaryOnlyToFirestore(String uid) async {
    try {
      await _summaryDocRef(uid)
          .set(buildSummaryPayload(), SetOptions(merge: true))
          .timeout(_kWriteTimeout);
    } catch (_) {}
  }

  @override
  void dispose() {
    _summarySub?.cancel();
    _historySub?.cancel();
    _authSub?.cancel();
    if (_userListener != null) {
      try {
        UserService().removeListener(_userListener!);
      } catch (_) {}
    }
    super.dispose();
  }
}
