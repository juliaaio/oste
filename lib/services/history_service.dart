import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:oste/features/history/models/history_model.dart';
import 'package:oste/services/consultation_history_service.dart';
import 'package:oste/services/user_service.dart';

/// Layanan singleton untuk mengelola riwayat aplikasi (skrining & konsultasi)
/// dengan sinkronisasi Cloud Firestore real-time.
class HistoryService extends ChangeNotifier {
  static final HistoryService _instance = HistoryService._internal();

  factory HistoryService() => _instance;

  HistoryService._internal() {
    // Dengarkan pembaruan dari ConsultationHistoryService agar HistoryService reaktif
    ConsultationHistoryService().addListener(_onConsultationUpdated);
  }

  void _onConsultationUpdated() {
    notifyListeners();
  }

  final List<HistoryModel> _screeningHistories = [];
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _screeningSubscription;
  String _currentListeningUid = '';

  /// Sinkronisasi otomatis dengan Firestore collection('users').doc(uid).collection('riwayat_skrining')
  void startListening(String uid) {
    if (uid.isEmpty) return;
    if (_currentListeningUid == uid && _screeningSubscription != null) return;
    _currentListeningUid = uid;
    _screeningSubscription?.cancel();
    try {
      _screeningSubscription = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('riwayat_skrining')
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
        final List<HistoryModel> list = [];
        for (final doc in snapshot.docs) {
          final data = Map<String, dynamic>.from(doc.data());
          data['id'] = doc.id;
          list.add(HistoryModel.fromMap(data));
        }
        // Urutkan dari yang terbaru ke terlama
        list.sort((a, b) => b.tanggal.compareTo(a.tanggal));
        _screeningHistories.clear();
        _screeningHistories.addAll(list);
        notifyListeners();
      }, onError: (e) {
        debugPrint('[HistoryService] Error stream riwayat_skrining: $e');
      });
    } catch (e) {
      debugPrint('[HistoryService] Gagal subscribe riwayat_skrining: $e');
    }
  }

  /// Menghentikan langganan Firestore
  void stopListening() {
    _screeningSubscription?.cancel();
    _screeningSubscription = null;
    _currentListeningUid = '';
  }

  /// Daftar riwayat skrining saja (urut dari yang terbaru ke terlama)
  List<HistoryModel> get screeningHistories =>
      List.unmodifiable(_screeningHistories);

  /// Mengambil data hasil skrining terakhir yang dilakukan user.
  /// Mengembalikan `null` jika user belum pernah melakukan skrining.
  HistoryModel? get latestScreening {
    if (_screeningHistories.isEmpty) return null;
    return _screeningHistories.first;
  }

  /// Menambahkan riwayat skrining baru ke urutan teratas dan persist ke Firestore
  Future<void> addScreening(HistoryModel screening) async {
    final existingIndex =
        _screeningHistories.indexWhere((item) => item.id == screening.id);
    if (existingIndex >= 0) {
      _screeningHistories[existingIndex] = screening;
    } else {
      _screeningHistories.insert(0, screening);
    }
    // Pastikan urut dari yang terbaru
    _screeningHistories.sort((a, b) => b.tanggal.compareTo(a.tanggal));
    notifyListeners();

    // Persist secara permanen ke Cloud Firestore (users/{uid}/riwayat_skrining)
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid ??
          UserService().currentUser?.uid ??
          screening.patientId ??
          '';

      if (uid.isNotEmpty) {
        final docRef = FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('riwayat_skrining')
            .doc(screening.id);

        final mapData = screening.toMap();
        final currentNorm = UserService().currentUser?.norm ?? '';
        if ((mapData['patientNorm'] == null ||
                (mapData['patientNorm'] as String).isEmpty) &&
            currentNorm.isNotEmpty) {
          mapData['patientNorm'] = currentNorm;
          mapData['norm'] = currentNorm;
        }

        await docRef.set(mapData, SetOptions(merge: true));
        debugPrint('[HistoryService] Berhasil menyimpan skrining ke Firestore: ${screening.id}');
      }
    } catch (e) {
      debugPrint('[HistoryService] Gagal menyimpan skrining ke Firestore: $e');
    }
  }

  /// Mengambil seluruh riwayat gabungan (skrining dan konsultasi)
  List<HistoryModel> get allHistories {
    final List<HistoryModel> combined = [];

    // Tambahkan riwayat skrining
    combined.addAll(_screeningHistories);

    // Tambahkan riwayat konsultasi dari ConsultationHistoryService
    final consultations = ConsultationHistoryService().allConsultations;
    for (final c in consultations) {
      combined.add(HistoryModel.fromConsultation(c));
    }

    return List.unmodifiable(combined);
  }

  /// Menghapus atau membersihkan (untuk testing jika diperlukan)
  void clearScreeningHistories() {
    _screeningHistories.clear();
    notifyListeners();
  }
}
