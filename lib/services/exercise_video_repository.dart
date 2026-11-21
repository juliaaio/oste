import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../models/exercise_video_model.dart';

/// Repository tunggal pengelola video olahraga Osteo (CRUD Admin & User).
/// Terhubung langsung ke Cloud Firestore koleksi `exercise_videos` dengan fallback lokal offline.
class ExerciseVideoRepository extends ChangeNotifier {
  static final ExerciseVideoRepository _instance =
      ExerciseVideoRepository._internal();

  factory ExerciseVideoRepository() => _instance;

  ExerciseVideoRepository._internal() {
    _initLocalVideos();
    _setupAuthListener();
    _initFirestoreListener();
  }

  FirebaseFirestore? get _firestore {
    try {
      return FirebaseFirestore.instance;
    } catch (e) {
      debugPrint('[EXERCISE-VIDEO-TRACE] FirebaseFirestore belum siap: $e');
      return null;
    }
  }

  CollectionReference<Map<String, dynamic>>? get _videoRef {
    final fs = _firestore;
    if (fs == null) return null;
    return fs.collection('exercise_videos');
  }

  final List<ExerciseVideoModel> _videos = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  StreamSubscription<User?>? _authSubscription;
  bool _hasSyncedWithFirestore = false;
  bool _hasCheckedMigration = false;
  bool _isMigrating = false;

  // ===========================================================================
  // GETTERS
  // ===========================================================================

  /// Seluruh daftar video olahraga (diurutkan terbaru di atas)
  List<ExerciseVideoModel> get allVideos => List.unmodifiable(_videos);

  /// Total jumlah video olahraga
  int get totalCount => _videos.length;

  /// Status apakah repository sudah sinkron dengan Firestore
  bool get hasSyncedWithFirestore => _hasSyncedWithFirestore;

  // ===========================================================================
  // INISIALISASI & SINKRONISASI FIRESTORE
  // ===========================================================================

  void _initLocalVideos() {
    _videos.clear();
    _videos.addAll(initialExerciseVideoList);
    debugPrint(
        '[EXERCISE-VIDEO-TRACE] Data lokal awal dimuat: ${_videos.length} video.');
  }

  @visibleForTesting
  void resetForTesting() {
    _initLocalVideos();
    _hasSyncedWithFirestore = false;
    _hasCheckedMigration = false;
    notifyListeners();
  }

  void _setupAuthListener() {
    try {
      _authSubscription?.cancel();
      _authSubscription =
          FirebaseAuth.instance.authStateChanges().listen((user) {
        _initFirestoreListener();
      });
    } catch (e) {
      debugPrint('[EXERCISE-VIDEO-TRACE] Auth listener error: $e');
    }
  }

  /// Memastikan listener Firestore aktif
  void ensureListener() {
    if (_subscription == null && _videoRef != null) {
      _initFirestoreListener();
    }
  }

  void _initFirestoreListener() {
    _subscription?.cancel();
    final ref = _videoRef;
    if (ref == null) return;

    debugPrint(
        '[EXERCISE-VIDEO-TRACE] Memulai Firestore snapshots listener pada koleksi "exercise_videos"...');

    try {
      _subscription = ref.snapshots().listen((snapshot) {
        _hasSyncedWithFirestore = true;
        debugPrint(
            '[EXERCISE-VIDEO-TRACE] Snapshot diterima dari "exercise_videos": ${snapshot.docs.length} dokumen.');

        // Filter dokumen valid (abaikan dokumen internal metadata yang diawali `_meta`)
        final validDocs = snapshot.docs
            .where((doc) => !doc.id.startsWith('_meta'))
            .toList();

        // Cek apakah auto-seed/migrasi awal sudah pernah dilakukan
        final hasMetaDoc = snapshot.docs.any((doc) =>
            doc.id == '_meta_seed' && (doc.data()['hasSeeded'] == true));

        if (!hasMetaDoc && !_hasCheckedMigration) {
          _hasCheckedMigration = true;
          _seedInitialVideosIfNeeded(snapshot.docs);
        }

        // Urutkan dokumen: terbaru di atas berdasarkan createdAt
        validDocs.sort((a, b) {
          final ca = a.data()['createdAt'];
          final cb = b.data()['createdAt'];
          if (ca is Timestamp && cb is Timestamp) {
            return cb.compareTo(ca);
          }
          return 0;
        });

        final List<ExerciseVideoModel> remoteItems = [];
        for (final doc in validDocs) {
          remoteItems.add(ExerciseVideoModel.fromFirestore(doc));
        }

        _videos.clear();
        _videos.addAll(remoteItems);
        notifyListeners();

        debugPrint(
            '[EXERCISE-VIDEO-TRACE] ✅ Cache lokal ExerciseVideoRepository disinkronkan (${_videos.length} video aktif).');
      }, onError: (e, stack) {
        debugPrint(
            '[EXERCISE-VIDEO-TRACE] ❌ Error pada Firestore listener koleksi "exercise_videos": $e');
      });
    } catch (e, stack) {
      debugPrint(
          '[EXERCISE-VIDEO-TRACE] ❌ Gagal inisialisasi listener Firestore: $e');
      debugPrint('[EXERCISE-VIDEO-TRACE] Stack: $stack');
    }
  }

  /// Menyemai data awal video olahraga ke Firestore jika belum ada (tanpa duplikasi)
  Future<void> _seedInitialVideosIfNeeded(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> currentDocs) async {
    if (_isMigrating) return;
    _isMigrating = true;
    final ref = _videoRef;
    if (ref == null) {
      _isMigrating = false;
      return;
    }

    try {
      final existingIds =
          currentDocs.map((d) => d.id.toLowerCase().trim()).toSet();
      final existingTitles = currentDocs
          .map((d) => (d.data()['title'] ?? '').toString().toLowerCase().trim())
          .where((t) => t.isNotEmpty)
          .toSet();

      final List<ExerciseVideoModel> toSeed = [];
      for (final item in initialExerciseVideoList) {
        final idExists = existingIds.contains(item.id.toLowerCase().trim());
        final titleExists =
            existingTitles.contains(item.title.toLowerCase().trim());
        if (!idExists && !titleExists) {
          toSeed.add(item);
        }
      }

      final batch = _firestore?.batch();
      if (batch == null) {
        _isMigrating = false;
        return;
      }

      final now = DateTime.now();

      if (toSeed.isNotEmpty) {
        debugPrint(
            '[EXERCISE-VIDEO-TRACE] Menemukan ${toSeed.length} video awal untuk di-seed ke Firestore...');
        for (int i = 0; i < toSeed.length; i++) {
          final item = toSeed[i];
          final docRef = ref.doc(item.id);
          final pastDate =
              now.subtract(Duration(days: (toSeed.length - i) * 2));

          batch.set(
            docRef,
            {
              ...item.toMap(),
              'createdAt': Timestamp.fromDate(pastDate),
              'updatedAt': Timestamp.fromDate(now),
            },
            SetOptions(merge: true),
          );
        }
      }

      // Tandai bahwa proses seed awal telah dicatat
      final metaRef = ref.doc('_meta_seed');
      batch.set(
        metaRef,
        {
          'hasSeeded': true,
          'seededAt': FieldValue.serverTimestamp(),
          'totalInitialSeeded': toSeed.length,
        },
        SetOptions(merge: true),
      );

      await batch.commit();
      debugPrint(
          '[EXERCISE-VIDEO-TRACE] ✅ Auto-seed video olahraga berhasil disimpan ke Firestore!');
    } catch (e, stack) {
      debugPrint('[EXERCISE-VIDEO-TRACE] ❌ Gagal seed video awal: $e');
      debugPrint('[EXERCISE-VIDEO-TRACE] Stack: $stack');
    } finally {
      _isMigrating = false;
    }
  }

  // ===========================================================================
  // OPERASI CRUD ADMIN (TERHUBUNG KE FIRESTORE DAN LOKAL REAKTIF)
  // ===========================================================================

  /// Menambah video olahraga baru (Admin)
  Future<String> addVideo(ExerciseVideoModel item) async {
    final ref = _videoRef;
    final finalId = item.id.isNotEmpty
        ? item.id
        : (ref != null
            ? ref.doc().id
            : 'vid_${DateTime.now().millisecondsSinceEpoch}');

    final thumbnail = item.thumbnailUrl.trim().isNotEmpty
        ? item.thumbnailUrl.trim()
        : ExerciseVideoModel.extractYoutubeThumbnail(item.youtubeUrl);

    final toSave = item.copyWith(
      id: finalId,
      thumbnailUrl: thumbnail,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );

    debugPrint(
        '[EXERCISE-VIDEO-TRACE] [ADD] Memulai penambahan video: ID=$finalId, Judul="${toSave.title}"');

    // 1. Simpan di memori lokal agar responsif seketika
    _videos.removeWhere((v) => v.id == finalId);
    _videos.insert(0, toSave);
    notifyListeners();

    // 2. Simpan ke Firestore
    if (ref != null) {
      try {
        await ref.doc(finalId).set({
          ...toSave.toMap(),
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        debugPrint(
            '[EXERCISE-VIDEO-TRACE] [ADD] ✅ Berhasil menulis dokumen "exercise_videos/$finalId"!');
      } catch (e, stack) {
        debugPrint('[EXERCISE-VIDEO-TRACE] [ADD] ❌ Gagal menulis ke Firestore: $e');
        debugPrint('[EXERCISE-VIDEO-TRACE] Stack: $stack');
        rethrow;
      }
    }

    return finalId;
  }

  /// Memperbarui video olahraga (Admin)
  Future<void> updateVideo(ExerciseVideoModel updated) async {
    final thumbnail = updated.thumbnailUrl.trim().isNotEmpty
        ? updated.thumbnailUrl.trim()
        : ExerciseVideoModel.extractYoutubeThumbnail(updated.youtubeUrl);

    final toSave = updated.copyWith(
      thumbnailUrl: thumbnail,
      updatedAt: DateTime.now(),
    );

    debugPrint(
        '[EXERCISE-VIDEO-TRACE] [UPDATE] Memulai update video: ID=${toSave.id}, Judul="${toSave.title}"');

    final index = _videos.indexWhere((v) => v.id == toSave.id);
    if (index != -1) {
      _videos[index] = toSave;
    } else {
      _videos.insert(0, toSave);
    }
    notifyListeners();

    final ref = _videoRef;
    if (ref != null) {
      try {
        await ref.doc(toSave.id).set({
          ...toSave.toMap(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        debugPrint(
            '[EXERCISE-VIDEO-TRACE] [UPDATE] ✅ Berhasil memperbarui dokumen "exercise_videos/${toSave.id}"!');
      } catch (e, stack) {
        debugPrint(
            '[EXERCISE-VIDEO-TRACE] [UPDATE] ❌ Gagal update di Firestore: $e');
        rethrow;
      }
    }
  }

  /// Menghapus video olahraga (Admin)
  Future<void> deleteVideo(String id) async {
    debugPrint('[EXERCISE-VIDEO-TRACE] [DELETE] Menghapus video: ID=$id');

    _videos.removeWhere((v) => v.id == id);
    notifyListeners();

    final ref = _videoRef;
    if (ref != null) {
      try {
        await ref.doc(id).delete();
        debugPrint(
            '[EXERCISE-VIDEO-TRACE] [DELETE] ✅ Berhasil menghapus dokumen "exercise_videos/$id"!');
      } catch (e, stack) {
        debugPrint(
            '[EXERCISE-VIDEO-TRACE] [DELETE] ❌ Gagal menghapus dari Firestore: $e');
        rethrow;
      }
    }
  }

  /// Mengambil video berdasarkan ID
  ExerciseVideoModel? getVideoById(String id) {
    try {
      return _videos.firstWhere((v) => v.id == id);
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _authSubscription?.cancel();
    super.dispose();
  }
}
