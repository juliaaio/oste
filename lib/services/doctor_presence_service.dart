import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:oste/core/utils/presence_formatter.dart';

/// Layanan singleton untuk mengelola status online/offline dokter secara real-time
/// menggunakan Cloud Firestore sebagai backend presence (otomatis via login, logout, dan lifecycle).
///
/// Struktur Firestore:
///   doctor_presence/{doctorUid}
///     - status: "online" | "offline"
///     - isOnline: bool
///     - lastSeen: Timestamp (serverTimestamp)
///     - doctorUid: String (Firebase Auth UID)
class DoctorPresenceService extends ChangeNotifier {
  static final DoctorPresenceService _instance =
      DoctorPresenceService._internal();
  factory DoctorPresenceService() => _instance;
  DoctorPresenceService._internal();

  static const _collection = 'doctor_presence';

  // Cache status online dan lastSeen per Firebase UID dokter
  final Map<String, bool> _onlineStatus = {};
  final Map<String, DateTime> _lastSeenMap = {};

  // Subscription stream
  final Map<String, StreamSubscription<QuerySnapshot>> _subscriptions = {};

  // ── SISI DOKTER (set status otomatis) ──────────────────────────────────────

  /// Set status dokter menjadi Online di Firestore (`status = "online"`, `lastSeen = serverTimestamp()`).
  /// Dipanggil otomatis saat dokter login atau app lifecycle `resumed`.
  Future<void> setOnline(String doctorUid, {String doctorId = ''}) async {
    if (doctorUid.isEmpty) return;
    final now = DateTime.now();
    _onlineStatus[doctorUid] = true;
    _lastSeenMap[doctorUid] = now;
    if (doctorId.isNotEmpty) {
      _onlineStatus[doctorId] = true;
      _lastSeenMap[doctorId] = now;
    }
    notifyListeners();

    try {
      await FirebaseFirestore.instance
          .collection(_collection)
          .doc(doctorUid)
          .set({
        'uid': doctorUid,
        'status': 'online',
        'isOnline': true,
        'lastSeen': FieldValue.serverTimestamp(),
        'doctorUid': doctorUid,
        'doctorId': doctorId.isNotEmpty ? doctorId : doctorUid,
      }, SetOptions(merge: true));
      debugPrint('[DoctorPresence] $doctorUid set ONLINE');
    } catch (e) {
      debugPrint('[DoctorPresence] Gagal set online: $e');
    }
  }

  /// Set status dokter menjadi Offline di Firestore (`status = "offline"`, `lastSeen = serverTimestamp()`).
  /// Dipanggil otomatis saat dokter logout atau app lifecycle `paused`/`inactive`/`detached`.
  Future<void> setOffline(String doctorUid) async {
    if (doctorUid.isEmpty) return;
    _onlineStatus[doctorUid] = false;
    _lastSeenMap[doctorUid] = DateTime.now();
    notifyListeners();

    try {
      await FirebaseFirestore.instance
          .collection(_collection)
          .doc(doctorUid)
          .set({
        'uid': doctorUid,
        'status': 'offline',
        'isOnline': false,
        'lastSeen': FieldValue.serverTimestamp(),
        'doctorUid': doctorUid,
      }, SetOptions(merge: true));
      debugPrint('[DoctorPresence] $doctorUid set OFFLINE');
    } catch (e) {
      debugPrint('[DoctorPresence] Gagal set offline: $e');
    }
  }

  // ── SISI PASIEN (listen status) ──────────────────────────────────────────────

  /// Mulai mendengarkan status online & lastSeen semua dokter secara real-time.
  void startListeningAllDoctors() {
    if (_subscriptions.containsKey('_all')) return;

    try {
      final sub = FirebaseFirestore.instance
          .collection(_collection)
          .snapshots()
          .listen((snapshot) {
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final doctorUid = doc.id;
          final doctorId = data['doctorId']?.toString() ?? '';
          final statusStr = data['status']?.toString().toLowerCase().trim();
          final bool isOnline = statusStr != null && statusStr.isNotEmpty
              ? statusStr == 'online'
              : (data['isOnline'] as bool? ?? false);

          final DateTime? lastSeenDate =
              PresenceFormatter.parseTimestamp(data['lastSeen']);

          _onlineStatus[doctorUid] = isOnline;
          if (doctorId.isNotEmpty) {
            _onlineStatus[doctorId] = isOnline;
          }
          if (lastSeenDate != null) {
            _lastSeenMap[doctorUid] = lastSeenDate;
            if (doctorId.isNotEmpty) {
              _lastSeenMap[doctorId] = lastSeenDate;
            }
          }
        }
        notifyListeners();
      }, onError: (e) {
        debugPrint('[DoctorPresence] Error stream: $e');
      });

      _subscriptions['_all'] = sub;
      debugPrint('[DoctorPresence] Mulai mendengarkan status semua dokter');
    } catch (e) {
      debugPrint('[DoctorPresence] Gagal memulai listener: $e');
    }
  }

  /// Hentikan semua listener
  void stopListeningAllDoctors() {
    for (final sub in _subscriptions.values) {
      sub.cancel();
    }
    _subscriptions.clear();
  }

  /// Ambil status online dokter dari cache berdasarkan UID Firebase dokter.
  bool isOnline(String doctorUid) {
    if (!_subscriptions.containsKey('_all')) {
      startListeningAllDoctors();
    }
    return _onlineStatus[doctorUid] ?? false;
  }

  /// Ambil waktu terakhir aktif (`lastSeen`) dokter berdasarkan UID Firebase.
  DateTime? getLastSeen(String doctorUid) {
    if (!_subscriptions.containsKey('_all')) {
      startListeningAllDoctors();
    }
    return _lastSeenMap[doctorUid];
  }

  /// Mengembalikan detail tampilan Last Seen (teks & penanda marquee) bergaya WhatsApp.
  LastSeenDisplay formatLastSeenDisplay(
    String doctorUid, {
    DateTime? fallbackLastSeen,
    DateTime? now,
  }) {
    final lastSeen = getLastSeen(doctorUid) ?? fallbackLastSeen;
    return PresenceFormatter.formatLastSeen(lastSeen, now: now);
  }

  /// Format teks status offline bergaya WhatsApp (tanpa teks "Offline").
  String formatLastSeenText(
    String doctorUid, {
    DateTime? fallbackLastSeen,
    DateTime? now,
  }) {
    return formatLastSeenDisplay(
      doctorUid,
      fallbackLastSeen: fallbackLastSeen,
      now: now,
    ).text;
  }

  /// Stream status online untuk satu dokter tertentu (berdasarkan UID dokter).
  Stream<bool> onlineStream(String doctorUid) {
    return FirebaseFirestore.instance
        .collection(_collection)
        .doc(doctorUid)
        .snapshots()
        .map((doc) {
      if (!doc.exists) return false;
      final data = doc.data();
      final statusStr = data?['status']?.toString().toLowerCase().trim();
      if (statusStr != null && statusStr.isNotEmpty) {
        return statusStr == 'online';
      }
      return data?['isOnline'] as bool? ?? false;
    });
  }
}
