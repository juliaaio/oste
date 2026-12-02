import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:oste/models/chat_message.dart';
import 'package:oste/models/consultation_history_model.dart';
import 'package:oste/models/doctor_model.dart';
import 'package:oste/services/consultation_history_service.dart';
import 'package:oste/services/doctor_repository.dart';
import 'package:oste/services/user_service.dart';

/// Model metadata percakapan chat untuk daftar percakapan pasien-dokter
class ConversationSummary {
  final String chatId;
  final String patientId;
  final String patientName;
  final String patientInitial;
  final String doctorId;
  final String doctorName;
  final String doctorSpecialist;
  final String doctorImageUrl;
  final String lastMessage;
  final String time;
  final bool isOnline;
  final int unreadCount; // Alias untuk dokter unread count (backward compatibility)
  final int unreadCountDoctor;
  final int unreadCountPatient;
  final String lastSenderRole;
  final String lastSenderId;
  final DateTime? updatedAt;
  final bool isAdminChat;
  final String consultationStatus; // 'pending' | 'active' | 'completed'
  final String sessionId;
  final String status; // 'active' | 'closed'
  final DateTime? startedAt;
  final DateTime? endedAt;

  const ConversationSummary({
    required this.chatId,
    required this.patientId,
    required this.patientName,
    required this.patientInitial,
    this.doctorId = '',
    this.doctorName = '',
    this.doctorSpecialist = '',
    this.doctorImageUrl = '',
    required this.lastMessage,
    required this.time,
    required this.isOnline,
    this.unreadCount = 0,
    int? unreadCountDoctor,
    this.unreadCountPatient = 0,
    this.lastSenderRole = '',
    this.lastSenderId = '',
    this.updatedAt,
    this.isAdminChat = false,
    this.consultationStatus = 'pending',
    this.sessionId = '',
    this.status = 'active',
    this.startedAt,
    this.endedAt,
  }) : unreadCountDoctor = unreadCountDoctor ?? unreadCount;

  /// Helper untuk mengecek apakah percakapan berasal dari Admin
  bool get isFromAdmin =>
      isAdminChat ||
      lastSenderRole.toLowerCase() == 'admin' ||
      patientName.toLowerCase().contains('admin') ||
      patientId.toLowerCase().startsWith('admin');

  /// Pesan terakhir untuk ditampilkan di chat list (alias lastMessage)
  String get latestMessage => lastMessage;

  /// Waktu terakhir untuk ditampilkan di chat list (alias time)
  String get latestTimestamp => time;

  static const ConversationSummary empty = ConversationSummary(
    chatId: '',
    patientId: '',
    patientName: '',
    patientInitial: '',
    lastMessage: '',
    time: '',
    isOnline: false,
    unreadCount: 0,
    unreadCountDoctor: 0,
    unreadCountPatient: 0,
    isAdminChat: false,
    consultationStatus: 'unread',
  );

  ConversationSummary copyWith({
    String? chatId,
    String? patientId,
    String? patientName,
    String? patientInitial,
    String? doctorId,
    String? doctorName,
    String? doctorSpecialist,
    String? doctorImageUrl,
    String? lastMessage,
    String? time,
    bool? isOnline,
    int? unreadCount,
    int? unreadCountDoctor,
    int? unreadCountPatient,
    String? lastSenderRole,
    String? lastSenderId,
    DateTime? updatedAt,
    bool? isAdminChat,
    String? consultationStatus,
    String? sessionId,
    String? status,
    DateTime? startedAt,
    DateTime? endedAt,
    bool clearEndedAt = false,
  }) {
    final newUnreadDoctor = unreadCountDoctor ?? unreadCount ?? this.unreadCountDoctor;
    return ConversationSummary(
      chatId: chatId ?? this.chatId,
      patientId: patientId ?? this.patientId,
      patientName: patientName ?? this.patientName,
      patientInitial: patientInitial ?? this.patientInitial,
      doctorId: doctorId ?? this.doctorId,
      doctorName: doctorName ?? this.doctorName,
      doctorSpecialist: doctorSpecialist ?? this.doctorSpecialist,
      doctorImageUrl: doctorImageUrl ?? this.doctorImageUrl,
      lastMessage: lastMessage ?? this.lastMessage,
      time: time ?? this.time,
      isOnline: isOnline ?? this.isOnline,
      unreadCount: newUnreadDoctor,
      unreadCountDoctor: newUnreadDoctor,
      unreadCountPatient: unreadCountPatient ?? this.unreadCountPatient,
      lastSenderRole: lastSenderRole ?? this.lastSenderRole,
      lastSenderId: lastSenderId ?? this.lastSenderId,
      updatedAt: updatedAt ?? this.updatedAt,
      isAdminChat: isAdminChat ?? this.isAdminChat,
      consultationStatus: consultationStatus ?? this.consultationStatus,
      sessionId: sessionId ?? this.sessionId,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      endedAt: clearEndedAt ? null : (endedAt ?? this.endedAt),
    );
  }

  static DateTime? _parseDateTime(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw);
    if (raw is int && raw > 0) return DateTime.fromMillisecondsSinceEpoch(raw);
    return null;
  }

  /// Buat ConversationSummary dari dokumen Firestore
  factory ConversationSummary.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final pName = data['patientName']?.toString() ?? 'Pasien';
    final docId = data['doctorId']?.toString() ?? '';
    final docName = data['doctorName']?.toString() ?? '';
    final rawTime = data['latestTimestamp'] ?? data['updatedAt'];
    final DateTime? updatedAt = _parseDateTime(rawTime);
    String timeStr = data['lastMessageTime']?.toString() ?? '';
    if (timeStr.isEmpty && updatedAt != null) {
      final dt = updatedAt.toLocal();
      timeStr =
          '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
    }

    final docUnread = (data['unreadCount'] as num?)?.toInt() ??
        (data['unreadCountDoctor'] as num?)?.toInt() ??
        0;
    final patientUnread = (data['unreadCountPatient'] as num?)?.toInt() ?? 0;

    final isAdminChat = (data['isAdminChat'] as bool? ?? false) ||
        (data['lastSenderRole']?.toString().toLowerCase() == 'admin') ||
        (pName.toLowerCase().contains('admin')) ||
        (data['patientId']?.toString().toLowerCase().contains('admin') ?? false);

    // Single source of truth untuk status konsultasi
    // SELALU baca dari Firestore field 'consultationStatus' (atau fallback field legacy 'status' / 'consultation_status')
    // JANGAN PERNAH hitung ulang dari isRead, unreadCount, lastSenderRole, atau state lokal!
    final rawStatus = (data['consultationStatus'] ??
            data['consultation_status'] ??
            data['status'])
        ?.toString()
        .toLowerCase()
        .trim() ??
        '';

    String consultationStatus;
    if (rawStatus == 'completed' ||
        rawStatus == 'selesai' ||
        rawStatus == 'closed') {
      consultationStatus = 'completed';
    } else if (rawStatus == 'active' || rawStatus == 'aktif') {
      consultationStatus = 'active';
    } else {
      // Default jika status adalah 'unread'/'belum dibaca' atau belum diisi
      consultationStatus = 'unread';
    }

    final rawSessionStatus =
        data['status']?.toString().toLowerCase().trim() ?? '';
    final String sessionStatus = (rawSessionStatus == 'closed' ||
            rawSessionStatus == 'completed' ||
            rawSessionStatus == 'selesai' ||
            (rawSessionStatus.isEmpty && consultationStatus == 'completed'))
        ? 'closed'
        : 'active';

    final DateTime? startedAt =
        _parseDateTime(data['startedAt'] ?? data['createdAt']);
    final DateTime? endedAt = _parseDateTime(data['endedAt']);

    return ConversationSummary(
      chatId: doc.id,
      patientId: data['patientId']?.toString() ?? '',
      patientName: pName,
      patientInitial: pName.isNotEmpty ? pName[0].toUpperCase() : 'P',
      doctorId: docId,
      doctorName: docName,
      doctorSpecialist: data['doctorSpecialist']?.toString() ?? '',
      doctorImageUrl: data['doctorImageUrl']?.toString() ?? '',
      lastMessage:
          (data['latestMessage'] ?? data['lastMessage'])?.toString() ?? '',
      time: timeStr,
      isOnline: data['isPatientOnline'] as bool? ?? false,
      unreadCount: docUnread,
      unreadCountDoctor: docUnread,
      unreadCountPatient: patientUnread,
      lastSenderRole: data['lastSenderRole']?.toString() ?? '',
      lastSenderId: data['lastSenderId']?.toString() ?? '',
      updatedAt: updatedAt,
      isAdminChat: isAdminChat,
      consultationStatus: consultationStatus,
      sessionId: data['sessionId']?.toString() ?? '',
      status: sessionStatus,
      startedAt: startedAt,
      endedAt: endedAt,
    );
  }
}

/// Layanan singleton untuk mengelola penyimpanan chat Firestore & lokal
class ChatService extends ChangeNotifier {
  static final ChatService _instance = ChatService._internal();
  factory ChatService() => _instance;

  ChatService._internal();

  static void _stableSortInPlace<T>(
    List<T> list,
    int Function(T a, T b) compare,
  ) {
    if (list.length <= 1) return;
    final indexed = List.generate(list.length, (i) => (item: list[i], idx: i));
    indexed.sort((a, b) {
      final cmp = compare(a.item, b.item);
      return cmp != 0 ? cmp : a.idx.compareTo(b.idx);
    });
    for (int i = 0; i < indexed.length; i++) {
      list[i] = indexed[i].item;
    }
  }

  static List<ChatMessage> _resolveSessionMessages(ConversationSummary conv) {
    final msgs = _instance._localMessages[conv.chatId];
    if (msgs == null || msgs.isEmpty) return const [];
    List<ChatMessage> sessionMsgs = msgs;
    if (conv.sessionId.isNotEmpty &&
        msgs.any((m) => m.sessionId != null && m.sessionId!.isNotEmpty)) {
      sessionMsgs = msgs.where((m) => m.sessionId == conv.sessionId).toList();
    }
    if (sessionMsgs.length <= 1) return sessionMsgs;
    return List<ChatMessage>.from(sessionMsgs)
      ..sort((x, y) {
        final cmp =
            resolveMessageDateTime(x).compareTo(resolveMessageDateTime(y));
        return cmp != 0 ? cmp : x.id.compareTo(y.id);
      });
  }

  static bool _hasFreshLocalMessages(
    ConversationSummary conv,
    List<ChatMessage> sessionMsgs,
  ) {
    if (sessionMsgs.isEmpty) return false;
    final lastMsg = sessionMsgs.last;
    final localLastIsWaiting = !lastMsg.isFromDoctor &&
        lastMsg.senderRole.toLowerCase().trim() != 'doctor';
    return localLastIsWaiting == isDoctorWaitingForReply(conv);
  }

  /// Menentukan apakah chat sedang menunggu balasan dokter (`doctorWaitingForReply`).
  /// - `true`: pesan terakhir berasal dari pasien (dokter belum membalas pesan tersebut).
  /// - `false`: dokter sudah membalas pesan terakhir, atau konsultasi sudah selesai.
  static bool isDoctorWaitingForReply(ConversationSummary conv) {
    if (conv.consultationStatus == 'completed' || conv.status == 'closed') {
      return false;
    }
    final role = conv.lastSenderRole.toLowerCase().trim();
    if (role == 'doctor') {
      return false;
    }
    if (role == 'patient' || role == 'admin') {
      return true;
    }
    final sessionMsgs = _resolveSessionMessages(conv);
    if (sessionMsgs.isNotEmpty) {
      final lastMsg = sessionMsgs.last;
      return !lastMsg.isFromDoctor &&
          lastMsg.senderRole.toLowerCase().trim() != 'doctor';
    }
    if (conv.lastSenderId.isNotEmpty &&
        conv.doctorId.isNotEmpty &&
        conv.lastSenderId == conv.doctorId) {
      return false;
    }
    return conv.consultationStatus == 'unread';
  }

  /// Menentukan waktu pertama kali pasien mulai menunggu balasan dokter (`waitingSince`):
  /// - Sebelum dokter pernah membalas: timestamp pesan pertama pasien (`startedAt`).
  /// - Jika pasien mengirim pesan lagi sebelum dokter membalas: `waitingSince` TIDAK berubah.
  /// - Jika pasien mengirim pesan lagi setelah dokter sebelumnya membalas:
  ///   timestamp pesan pasien pertama setelah balasan dokter terakhir tersebut.
  /// Tidak pernah menggunakan `lastMessageTime` atau `updatedAt`.
  static DateTime resolveDoctorWaitingSinceDateTime(ConversationSummary conv) {
    final sessionMsgs = _resolveSessionMessages(conv);
    if (_hasFreshLocalMessages(conv, sessionMsgs)) {
      int lastDocIdx = -1;
      for (int i = sessionMsgs.length - 1; i >= 0; i--) {
        final m = sessionMsgs[i];
        if (m.isFromDoctor || m.senderRole.toLowerCase().trim() == 'doctor') {
          lastDocIdx = i;
          break;
        }
      }
      for (int i = lastDocIdx + 1; i < sessionMsgs.length; i++) {
        final m = sessionMsgs[i];
        if (!m.isFromDoctor && m.senderRole.toLowerCase().trim() != 'doctor') {
          return resolveMessageDateTime(m);
        }
      }
    }

    final tracked = _instance._waitingSinceByChatId[conv.chatId];
    if (tracked != null) {
      return tracked;
    }

    return conv.startedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<void> _hydrateWaitingSinceFromFirestore(
      ConversationSummary conv) async {
    final chatId = conv.chatId;
    if (chatId.isEmpty) return;
    if (_hydratedWaitingChatIds.contains(chatId) ||
        _hydratingWaitingChatIds.contains(chatId)) {
      return;
    }
    _hydratingWaitingChatIds.add(chatId);
    try {
      final msgsSnap = await FirebaseFirestore.instance
          .collection('chats')
          .doc(chatId)
          .collection('messages')
          .get();
      if (msgsSnap.docs.isNotEmpty) {
        final firestoreMessages = msgsSnap.docs
            .map((doc) => ChatMessage.fromFirestore(doc))
            .toList()
          ..sort((a, b) {
            final cmp =
                resolveMessageDateTime(a).compareTo(resolveMessageDateTime(b));
            return cmp != 0 ? cmp : a.id.compareTo(b.id);
          });
        _localMessages[chatId] = firestoreMessages;
        _emitMessages(chatId);
      }
      _hydratedWaitingChatIds.add(chatId);

      final idx = _conversations.indexWhere((c) => c.chatId == chatId);
      final targetConv = idx >= 0 ? _conversations[idx] : conv;
      if (isDoctorWaitingForReply(targetConv)) {
        final sessionMsgs = _resolveSessionMessages(targetConv);
        if (_hasFreshLocalMessages(targetConv, sessionMsgs)) {
          _waitingSinceByChatId[chatId] =
              resolveDoctorWaitingSinceDateTime(targetConv);
        }
      }
      if (_conversations.isNotEmpty) {
        sortDoctorConversationsFifoInPlace(_conversations);
        notifyListeners();
        for (final ctrl in _doctorStreamControllers.values) {
          if (!ctrl.isClosed) {
            ctrl.add(List.unmodifiable(_conversations));
          }
        }
      }
    } catch (_) {
      _hydratedWaitingChatIds.add(chatId);
    } finally {
      _hydratingWaitingChatIds.remove(chatId);
    }
  }

  static void _syncDoctorWaitingState(List<ConversationSummary> list) {
    for (final conv in list) {
      if (conv.chatId.isEmpty) continue;
      if (!isDoctorWaitingForReply(conv)) {
        _instance._waitingSinceByChatId.remove(conv.chatId);
        _instance._hydratedWaitingChatIds.remove(conv.chatId);
      } else {
        final sessionMsgs = _resolveSessionMessages(conv);
        if (_hasFreshLocalMessages(conv, sessionMsgs)) {
          _instance._waitingSinceByChatId[conv.chatId] =
              resolveDoctorWaitingSinceDateTime(conv);
        } else {
          final existing = _instance._waitingSinceByChatId[conv.chatId];
          if (existing == null ||
              (conv.startedAt != null && existing.isBefore(conv.startedAt!))) {
            final DateTime candidate;
            if (conv.consultationStatus == 'unread' && conv.startedAt != null) {
              candidate = conv.startedAt!;
            } else if (conv.consultationStatus == 'active') {
              candidate = DateTime.now();
            } else {
              candidate = conv.startedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
            }
            if (candidate.millisecondsSinceEpoch > 0) {
              _instance._waitingSinceByChatId[conv.chatId] = candidate;
            }
          }
          if (conv.consultationStatus == 'active' || conv.startedAt == null) {
            _instance._hydrateWaitingSinceFromFirestore(conv);
          }
        }
      }
    }
  }

  /// Menentukan waktu pertama kali pasien memulai percakapan pada sesi ini
  /// (first patient message / `startedAt`), tanpa menggunakan `updatedAt` atau last message time.
  static DateTime resolveDoctorFifoDateTime(ConversationSummary conv) {
    final sessionMsgs = _resolveSessionMessages(conv);
    if (sessionMsgs.isNotEmpty) {
      for (final m in sessionMsgs) {
        if (!m.isFromDoctor && m.senderRole.toLowerCase().trim() != 'doctor') {
          return resolveMessageDateTime(m);
        }
      }
      return resolveMessageDateTime(sessionMsgs.first);
    }
    return conv.startedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// Mengurutkan daftar chat dokter:
  /// 1. Kelompok atas (`doctorWaitingForReply == true`): urut ascending berdasarkan `waitingSince`.
  /// 2. Kelompok bawah (`doctorWaitingForReply == false`): urut ascending berdasarkan waktu pertama chat.
  static void sortDoctorConversationsFifoInPlace(
      List<ConversationSummary> list) {
    _syncDoctorWaitingState(list);
    _stableSortInPlace(list, (a, b) {
      final aWaiting = isDoctorWaitingForReply(a);
      final bWaiting = isDoctorWaitingForReply(b);
      if (aWaiting != bWaiting) {
        return aWaiting ? -1 : 1;
      }
      if (aWaiting) {
        return resolveDoctorWaitingSinceDateTime(a)
            .compareTo(resolveDoctorWaitingSinceDateTime(b));
      }
      return resolveDoctorFifoDateTime(a)
          .compareTo(resolveDoctorFifoDateTime(b));
    });
  }

  /// Mengurutkan daftar chat pasien berdasarkan pesan terakhir (WhatsApp-style):
  /// percakapan dengan pesan terbaru berada di posisi paling atas.
  static void sortPatientConversationsLatestInPlace(
      List<ConversationSummary> list) {
    _stableSortInPlace(list, (a, b) {
      final aTime = a.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bTime = b.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return bTime.compareTo(aTime);
    });
  }

  static ConversationSummary _preservePendingConversationMetadata(
    ConversationSummary summary,
    ConversationSummary? previous,
  ) {
    if (previous == null) return summary;
    final bool sameSession = previous.sessionId.isEmpty ||
        summary.sessionId.isEmpty ||
        previous.sessionId == summary.sessionId;
    return summary.copyWith(
      startedAt: summary.startedAt ?? (sameSession ? previous.startedAt : null),
      updatedAt: summary.updatedAt ?? previous.updatedAt,
    );
  }

  /// Stream daftar percakapan milik dokter langsung dari Firestore `chats` berdasarkan UID dokter
  Stream<List<ConversationSummary>> streamDoctorConversations(String doctorUid) {
    final uid = doctorUid.trim();
    if (uid.isEmpty) {
      return Stream.value(const []);
    }
    try {
      final query = FirebaseFirestore.instance
          .collection('chats')
          .where('doctorId', isEqualTo: uid);

      final existing = _doctorStreamControllers[uid];
      if (existing != null && !existing.isClosed) {
        return existing.stream;
      }

      StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? sub;
      late final StreamController<List<ConversationSummary>> controller;
      controller = StreamController<List<ConversationSummary>>.broadcast(
        onListen: () {
          if (_conversations.isNotEmpty) {
            sortDoctorConversationsFifoInPlace(_conversations);
            controller.add(List.unmodifiable(_conversations));
          }
          sub ??= query.snapshots(includeMetadataChanges: true).listen(
            (snapshot) {
              final prevByChatId = {
                for (final c in _conversations) c.chatId: c
              };
              final list = snapshot.docs.map((doc) {
                final summary = ConversationSummary.fromFirestore(doc);
                return _preservePendingConversationMetadata(
                  summary,
                  prevByChatId[summary.chatId],
                );
              }).toList();
              sortDoctorConversationsFifoInPlace(list);
              _conversations
                ..clear()
                ..addAll(list);
              if (!controller.isClosed) {
                controller.add(List.unmodifiable(list));
              }
            },
            onError: (_) {
              if (!controller.isClosed) {
                controller.add(conversations);
              }
            },
          );
        },
        onCancel: () {
          if (!controller.hasListener) {
            sub?.cancel();
            sub = null;
            _doctorStreamControllers.remove(uid);
            controller.close();
          }
        },
      );
      _doctorStreamControllers[uid] = controller;
      return controller.stream;
    } catch (_) {
      return Stream.value(conversations);
    }
  }

  /// Format ID percakapan konsisten dan deterministik dari identitas dokter dan pasien.
  /// Mencegah pembuatan percakapan baru ganda saat halaman dibuka berulang kali.
  static String formatChatId({
    required String doctorId,
    required String patientId,
  }) {
    final d = doctorId.trim();
    final p = patientId.trim();
    return 'chat_${d}_$p';
  }

  // Cache lokal pesan per chatId
  final Map<String, List<ChatMessage>> _localMessages = {};
  final Map<String, DateTime> _waitingSinceByChatId = {};
  final Set<String> _hydratedWaitingChatIds = {};
  final Set<String> _hydratingWaitingChatIds = {};
  final Map<String, StreamController<List<ConversationSummary>>>
      _doctorStreamControllers = {};
  int _messageSeq = 0;
  static int _sessionSeq = 0;

  /// Membuat ID sesi konsultasi unik untuk memisahkan sesi dalam satu room chat.
  static String generateSessionId() {
    return 'session_${DateTime.now().millisecondsSinceEpoch}_${_sessionSeq++}';
  }

  // Sesi baru dari "Mulai Konsultasi Baru" yang masih menunggu pesan pertama pasien
  final Set<String> _pendingNewSessions = {};

  // ID pesan yang sedang dalam proses pengiriman ke Firestore (anti-flicker / anti-duplikat)
  final Map<String, Set<String>> _pendingOptimisticIds = {};

  // Broadcast stream controller & Firestore subscription per chatId
  final Map<String, StreamController<List<ChatMessage>>> _messageControllers = {};
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
      _messageFirestoreSubs = {};

  // Cache lokal daftar percakapan dokter (gabungan: seed + Firestore)
  final List<ConversationSummary> _conversations = [];

  // Cache lokal daftar percakapan pasien (dari Firestore)
  final List<ConversationSummary> _patientConversations = [];

  // Subscription Firestore
  final List<StreamSubscription<QuerySnapshot>> _doctorConversationsSubscriptions = [];
  StreamSubscription<QuerySnapshot>? _patientConversationsSubscription;

  List<ConversationSummary> get conversations =>
      List.unmodifiable(_conversations);

  List<ConversationSummary> get patientConversations =>
      List.unmodifiable(_patientConversations);

  // ── SISI DOKTER ────────────────────────────────────────────────────────────

  /// Mulai memantau daftar percakapan milik dokter dari Firestore secara real-time.
  /// Mendukung doctorId autentikasi, linkedDoctorId (misal doc_1), dan ID dokter tambahan.
  void startListeningDoctorConversations(
    String doctorId, {
    List<String>? additionalDoctorIds,
    String? linkedDoctorId,
  }) {
    stopListeningDoctorConversations();

    final Set<String> targetIds = {};
    if (doctorId.trim().isNotEmpty) targetIds.add(doctorId.trim());
    if (linkedDoctorId != null && linkedDoctorId.trim().isNotEmpty) {
      targetIds.add(linkedDoctorId.trim());
    }
    if (additionalDoctorIds != null) {
      for (final id in additionalDoctorIds) {
        if (id.trim().isNotEmpty) targetIds.add(id.trim());
      }
    }

    if (targetIds.isEmpty) return;

    for (final id in targetIds) {
      try {
        final sub = FirebaseFirestore.instance
            .collection('chats')
            .where('doctorId', isEqualTo: id)
            .snapshots(includeMetadataChanges: true)
            .listen((snapshot) {
          // Handle removed documents agar chat yang dihapus ikut hilang dari list
          for (final change in snapshot.docChanges) {
            if (change.type == DocumentChangeType.removed) {
              _conversations.removeWhere((c) => c.chatId == change.doc.id);
            }
          }

          for (final doc in snapshot.docs) {
            var summary = ConversationSummary.fromFirestore(doc);
            final idx =
                _conversations.indexWhere((c) => c.chatId == summary.chatId);
            if (idx >= 0) {
              summary = _preservePendingConversationMetadata(
                summary,
                _conversations[idx],
              );
              _conversations[idx] = summary;
            } else {
              _conversations.add(summary);
            }

            // Jika dokter menerima pesan baru yang belum dibaca, perbarui status menjadi 'delivered'
            if (summary.unreadCountDoctor > 0) {
              markMessagesAsDelivered(summary.chatId, isDoctorRecipient: true);
            }
          }
          sortDoctorConversationsFifoInPlace(_conversations);
          notifyListeners();
        }, onError: (e) {
          debugPrint('[ChatService] Error memantau percakapan dokter ($id): $e');
        });
        _doctorConversationsSubscriptions.add(sub);
      } catch (e) {
        debugPrint('[ChatService] Gagal memulai listener percakapan dokter ($id): $e');
      }
    }
  }

  /// Hentikan pemantauan daftar percakapan dokter
  void stopListeningDoctorConversations() {
    for (final sub in _doctorConversationsSubscriptions) {
      sub.cancel();
    }
    _doctorConversationsSubscriptions.clear();
  }

  /// Jumlah chat yang perlu ditangani dokter: status 'unread'
  /// Digunakan untuk badge bottom navigation bar
  int get totalUnreadCount => _conversations
      .where((c) => c.consultationStatus == 'unread')
      .length;

  /// Ekstraksi DateTime pesan secara aman dari Timestamp, localTimestamp, atau ID
  static DateTime resolveMessageDateTime(ChatMessage m) {
    if (m.createdAt != null && m.createdAt!.year > 1970) {
      return m.createdAt!;
    }
    if (m.id.startsWith('msg_')) {
      final ms = int.tryParse(m.id.substring(4));
      if (ms != null && ms > 0) {
        return DateTime.fromMillisecondsSinceEpoch(ms);
      }
    }
    return DateTime.now();
  }

  /// Tandai percakapan sebagai sudah dibaca oleh dokter.
  ///
  /// Mereset unreadCount dokter di cache lokal dan Firestore.
  /// Jika [moveToActive] bernilai true, status percakapan akan dipindahkan ke 'active'.
  Future<void> markConversationAsRead(String chatId, {bool moveToActive = false}) async {
    final idx = _conversations.indexWhere((c) => c.chatId == chatId);
    String? newStatus;
    if (idx >= 0) {
      final current = _conversations[idx];
      if (current.consultationStatus == 'unread' && moveToActive) {
        newStatus = 'active';
      }
      _conversations[idx] = current.copyWith(
        unreadCount: 0,
        unreadCountDoctor: 0,
        consultationStatus: newStatus ?? current.consultationStatus,
      );
      notifyListeners();
    }

    final localMsgs = _localMessages[chatId];
    if (localMsgs != null) {
      bool changed = false;
      for (int i = 0; i < localMsgs.length; i++) {
        final m = localMsgs[i];
        if (!m.isFromDoctor && (!m.isRead || m.status != 'read')) {
          localMsgs[i] = m.copyWith(
            isRead: true,
            status: 'read',
            readAt: DateTime.now(),
          );
          changed = true;
        }
      }
      if (changed) notifyListeners();
    }

    try {
      final chatDocRef =
          FirebaseFirestore.instance.collection('chats').doc(chatId);

      final Map<String, dynamic> updateData = {
        'unreadCount': 0,
        'unreadCountDoctor': 0,
        'isRead': true,
      };
      if (newStatus != null) {
        updateData['consultationStatus'] = newStatus;
        updateData['consultation_status'] = newStatus;
        updateData['status'] = newStatus;
        updateData['updatedAt'] = FieldValue.serverTimestamp();
      }

      try {
        await chatDocRef.update(updateData);
      } catch (_) {
        await chatDocRef.set(updateData, SetOptions(merge: true));
      }

      final messagesSnap = await chatDocRef.collection('messages').get();
      if (messagesSnap.docs.isNotEmpty) {
        WriteBatch? batch;
        int batchCount = 0;
        for (final doc in messagesSnap.docs) {
          final data = doc.data();
          final bool isFromDoc = data['isFromDoctor'] as bool? ??
              (data['senderRole']?.toString().toLowerCase() == 'doctor');
          final String currentStatus =
              data['status']?.toString().toLowerCase().trim() ?? '';
          final bool isRead = data['isRead'] as bool? ?? false;
          if (!isFromDoc && (!isRead || currentStatus != 'read')) {
            batch ??= FirebaseFirestore.instance.batch();
            batch.update(doc.reference, {
              'isRead': true,
              'status': 'read',
              'readAt': FieldValue.serverTimestamp(),
            });
            batchCount++;
            if (batchCount >= 400) {
              await batch.commit();
              batch = null;
              batchCount = 0;
            }
          }
        }
        if (batch != null && batchCount > 0) {
          await batch.commit();
        }
      }
    } catch (e) {
      debugPrint('[ChatService] Gagal reset unreadCount di Firestore: $e');
    }
  }

  // ── SISI PASIEN ────────────────────────────────────────────────────────────

  /// Mulai memantau percakapan milik pasien secara real-time dari Firestore.
  void startListeningPatientConversations(String patientId) {
    if (patientId.isEmpty) return;
    _patientConversationsSubscription?.cancel();
    try {
      _patientConversationsSubscription = FirebaseFirestore.instance
          .collection('chats')
          .where('patientId', isEqualTo: patientId)
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
        final prevByChatId = {
          for (final c in _patientConversations) c.chatId: c
        };
        _patientConversations.clear();
        for (final doc in snapshot.docs) {
          final parsed = ConversationSummary.fromFirestore(doc);
          final summary = _preservePendingConversationMetadata(
            parsed,
            prevByChatId[parsed.chatId],
          );
          _patientConversations.add(summary);
          // Jika pasien menerima pesan baru yang belum dibaca, perbarui status menjadi 'delivered'
          if (summary.unreadCountPatient > 0) {
            markMessagesAsDelivered(summary.chatId, isDoctorRecipient: false);
          }
        }
        sortPatientConversationsLatestInPlace(_patientConversations);
        notifyListeners();
      }, onError: (e) {
        debugPrint('[ChatService] Error memantau percakapan pasien: $e');
      });
    } catch (e) {
      debugPrint('[ChatService] Gagal memulai listener percakapan pasien: $e');
    }
  }

  /// Hentikan pemantauan daftar percakapan pasien
  void stopListeningPatientConversations() {
    _patientConversationsSubscription?.cancel();
    _patientConversationsSubscription = null;
  }

  /// Reset state cache untuk keperluan testing
  @visibleForTesting
  void clearForTesting() {
    for (final sub in _messageFirestoreSubs.values) {
      sub.cancel();
    }
    _messageFirestoreSubs.clear();
    for (final ctrl in _messageControllers.values) {
      if (!ctrl.isClosed) ctrl.close();
    }
    _messageControllers.clear();
    _pendingOptimisticIds.clear();
    _pendingNewSessions.clear();
    _localMessages.clear();
    _waitingSinceByChatId.clear();
    _hydratedWaitingChatIds.clear();
    _hydratingWaitingChatIds.clear();
    for (final ctrl in _doctorStreamControllers.values) {
      if (!ctrl.isClosed) ctrl.close();
    }
    _doctorStreamControllers.clear();
    _patientConversations.clear();
    _conversations.clear();
  }

  /// Total balasan dokter yang belum dibaca oleh pasien (untuk badge dashboard & menu)
  int get totalPatientUnreadCount {
    final currentPatientUid = UserService().currentUser?.uid ?? '';
    final list = currentPatientUid.isNotEmpty
        ? _patientConversations.where((c) => c.patientId == currentPatientUid || c.chatId.endsWith('_$currentPatientUid'))
        : _patientConversations;
    return list.fold(0, (total, c) => total + c.unreadCountPatient);
  }

  /// Jumlah balasan belum dibaca dari dokter spesifik untuk pasien ini
  int getPatientUnreadCountForDoctor(String doctorId, {String? patientId}) {
    if (doctorId.isEmpty) return 0;
    final currentPatient = (patientId != null && patientId.isNotEmpty)
        ? patientId
        : (UserService().currentUser?.uid ?? '');

    final matches = _patientConversations.where((c) {
      final matchesDoctor =
          c.doctorId == doctorId || c.chatId.startsWith('chat_${doctorId}_');
      if (!matchesDoctor) return false;
      if (currentPatient.isNotEmpty) {
        return c.patientId == currentPatient ||
            c.chatId.endsWith('_$currentPatient');
      }
      return true;
    });
    return matches.fold(0, (total, c) => total + c.unreadCountPatient);
  }

  /// Tandai percakapan sebagai sudah dibaca oleh pasien.
  ///
  /// Mereset unreadCountPatient di cache lokal dan Firestore,
  /// serta menandai pesan yang memang ditujukan kepada pasien (isFromDoctor == true)
  /// sebagai sudah dibaca (isRead = true).
  Future<void> markConversationAsReadByPatient(
      String chatId, String patientId) async {
    // 1. Reset di cache percakapan pasien
    final idx = _patientConversations.indexWhere((c) => c.chatId == chatId);
    if (idx >= 0 && _patientConversations[idx].unreadCountPatient > 0) {
      _patientConversations[idx] =
          _patientConversations[idx].copyWith(unreadCountPatient: 0);
      notifyListeners();
    }

    // 2. Tandai pesan lokal sebagai dibaca
    final localMsgs = _localMessages[chatId];
    if (localMsgs != null) {
      bool changed = false;
      for (int i = 0; i < localMsgs.length; i++) {
        final m = localMsgs[i];
        if (m.isFromDoctor && (!m.isRead || m.status != 'read')) {
          localMsgs[i] = m.copyWith(
            isRead: true,
            status: 'read',
            readAt: DateTime.now(),
          );
          changed = true;
        }
      }
      if (changed) notifyListeners();
    }

    // 3. Update di Firestore
    try {
      final chatDocRef =
          FirebaseFirestore.instance.collection('chats').doc(chatId);

      // Reset unreadCountPatient di ringkasan dokumen chat
      await chatDocRef.set({
        'unreadCountPatient': 0,
      }, SetOptions(merge: true));

      // Update status isRead & status = 'read' pada seluruh pesan dari dokter
      final msgsSnap = await chatDocRef.collection('messages').get();

      if (msgsSnap.docs.isNotEmpty) {
        WriteBatch? batch;
        int count = 0;
        for (final doc in msgsSnap.docs) {
          final data = doc.data();
          final bool isFromDoc = data['isFromDoctor'] as bool? ??
              (data['senderRole']?.toString().toLowerCase() == 'doctor');
          final String currentStatus =
              data['status']?.toString().toLowerCase().trim() ?? '';
          final bool isRead = data['isRead'] as bool? ?? false;
          if (isFromDoc && (!isRead || currentStatus != 'read')) {
            batch ??= FirebaseFirestore.instance.batch();
            batch.update(doc.reference, {
              'isRead': true,
              'status': 'read',
              'readAt': FieldValue.serverTimestamp(),
            });
            count++;
            if (count >= 400) {
              await batch.commit();
              batch = null;
              count = 0;
            }
          }
        }
        if (batch != null && count > 0) {
          await batch.commit();
        }
      }
    } catch (e) {
      debugPrint('[ChatService] Gagal reset unreadCountPatient di Firestore: $e');
    }
  }

  /// Memperbarui status pesan yang ditujukan kepada penerima menjadi 'delivered'
  /// ketika aplikasi penerima aktif dan menerima snapshot percakapan.
  Future<void> markMessagesAsDelivered(
    String chatId, {
    required bool isDoctorRecipient,
  }) async {
    try {
      final chatDocRef =
          FirebaseFirestore.instance.collection('chats').doc(chatId);
      final msgsSnap = await chatDocRef.collection('messages').get();
      if (msgsSnap.docs.isNotEmpty) {
        WriteBatch? batch;
        int count = 0;
        for (final doc in msgsSnap.docs) {
          final data = doc.data();
          final bool isFromDoc = data['isFromDoctor'] as bool? ??
              (data['senderRole']?.toString().toLowerCase() == 'doctor');
          final String currentStatus =
              data['status']?.toString().toLowerCase().trim() ?? '';
          final bool isRead = data['isRead'] as bool? ?? false;
          final bool isTargetMessage =
              isDoctorRecipient ? !isFromDoc : isFromDoc;
          if (isTargetMessage && !isRead && currentStatus == 'sent') {
            batch ??= FirebaseFirestore.instance.batch();
            batch.update(doc.reference, {
              'status': 'delivered',
            });
            count++;
            if (count >= 400) {
              await batch.commit();
              batch = null;
              count = 0;
            }
          }
        }
        if (batch != null && count > 0) {
          await batch.commit();
        }
      }
    } catch (_) {}
  }

  // ── PENGIRIMAN & STREAM PESAN ──────────────────────────────────────────────

  /// Mengambil daftar pesan saat ini untuk chatId tertentu dari cache lokal
  List<ChatMessage> getMessages(String chatId) {
    return List.unmodifiable(_localMessages[chatId] ?? []);
  }

  /// Menentukan izin kirim pesan pada sesi konsultasi:
  /// - Jika status chat `closed` (isClosed == true): kedua pihak tidak dapat mengirim pesan.
  /// - Jika [activeSessionId] diisi dan ada pesan yang memiliki sessionId:
  ///   hanya memeriksa pesan dalam sesi aktif tersebut (backward compatible dengan pesan lama tanpa sessionId).
  /// - Ketika sesi baru dimulai (belum ada pesan): patientCanSend = true, doctorCanSend = false.
  /// - Setelah pasien mengirim pesan pertama dan dokter belum membalas: patientCanSend = false, doctorCanSend = true.
  /// - Setelah dokter mengirim balasan pertama (minimal 1 pesan dokter pada sesi):
  ///   pembatasan dihapus dan baik dokter maupun pasien dapat mengirim pesan tanpa harus bergantian.
  static bool canSendMessage({
    required List<ChatMessage> messages,
    required bool isDoctorPOV,
    String? activeSessionId,
    bool isClosed = false,
  }) {
    if (isClosed) return false;

    List<ChatMessage> relevantMessages = messages;
    if (activeSessionId != null && activeSessionId.isNotEmpty) {
      final hasAnySessionId =
          messages.any((m) => m.sessionId != null && m.sessionId!.isNotEmpty);
      if (hasAnySessionId) {
        relevantMessages =
            messages.where((m) => m.sessionId == activeSessionId).toList();
      }
    }

    final hasDoctorReplied = relevantMessages.any(
      (m) => m.senderRole.toLowerCase() == 'doctor' || m.isFromDoctor,
    );
    if (hasDoctorReplied) {
      return true;
    }

    if (relevantMessages.isEmpty) {
      return !isDoctorPOV;
    }
    return isDoctorPOV;
  }

  /// Stream daftar percakapan milik pasien langsung dari Firestore berdasarkan UID pasien
  Stream<List<ConversationSummary>> streamPatientConversations(
      String patientUid) {
    if (patientUid.trim().isEmpty) return Stream.value(const []);
    try {
      return FirebaseFirestore.instance
          .collection('chats')
          .where('patientId', isEqualTo: patientUid.trim())
          .snapshots(includeMetadataChanges: true)
          .map((snapshot) {
        final prevByChatId = {
          for (final c in _patientConversations) c.chatId: c
        };
        final list = snapshot.docs.map((doc) {
          final parsed = ConversationSummary.fromFirestore(doc);
          return _preservePendingConversationMetadata(
            parsed,
            prevByChatId[parsed.chatId],
          );
        }).toList();
        sortPatientConversationsLatestInPlace(list);
        _patientConversations
          ..clear()
          ..addAll(list);
        return list;
      }).handleError((_) => patientConversations);
    } catch (_) {
      return Stream.value(patientConversations);
    }
  }

  /// Mengurutkan daftar dokter untuk pasien berdasarkan pesan terakhir (WhatsApp-style).
  /// Dokter yang memiliki percakapan ditampilkan paling atas sesuai `updatedAt` terbaru,
  /// diikuti dokter lain dengan mempertahankan urutan awal mereka.
  List<DoctorModel> sortDoctorsByLatestChat(List<DoctorModel> doctors) {
    if (doctors.length <= 1 || _patientConversations.isEmpty) {
      return doctors;
    }
    final patIndexByChatId = <String, int>{
      for (int i = 0; i < _patientConversations.length; i++)
        _patientConversations[i].chatId: i,
    };
    final items = List.generate(doctors.length, (i) {
      final doc = doctors[i];
      final key = doc.uid.isNotEmpty ? doc.uid : doc.id;
      final conv = getPatientConversationForDoctor(key);
      return (
        doc: doc,
        originalIdx: i,
        conv: conv,
        patIdx: conv != null ? (patIndexByChatId[conv.chatId] ?? 0) : 0,
      );
    });
    items.sort((a, b) {
      final aConv = a.conv;
      final bConv = b.conv;
      if (aConv != null && bConv == null) return -1;
      if (aConv == null && bConv != null) return 1;
      if (aConv != null && bConv != null) {
        final aTime =
            aConv.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bTime =
            bConv.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final cmp = bTime.compareTo(aTime);
        if (cmp != 0) return cmp;
        if (a.patIdx != b.patIdx) return a.patIdx.compareTo(b.patIdx);
      }
      return a.originalIdx.compareTo(b.originalIdx);
    });
    return items.map((e) => e.doc).toList();
  }

  /// Ambil data percakapan pasien dengan dokter tertentu dari cache lokal
  ConversationSummary? getPatientConversationForDoctor(String doctorUid) {
    if (doctorUid.isEmpty) return null;
    try {
      return _patientConversations.firstWhere(
        (c) =>
            c.doctorId == doctorUid ||
            c.chatId.startsWith('chat_${doctorUid}_'),
      );
    } catch (_) {
      return null;
    }
  }

  void _emitMessages(String chatId) {
    final controller = _messageControllers[chatId];
    if (controller != null && !controller.isClosed) {
      controller.add(List.unmodifiable(_localMessages[chatId] ?? const <ChatMessage>[]));
    }
  }

  /// Stream pesan real-time langsung dari Cloud Firestore `chats/{chatId}/messages`
  /// digabungkan dengan optimistic update lokal agar pesan pertama langsung tampil tanpa delay/duplikasi.
  Stream<List<ChatMessage>> getMessagesStream(String chatId) {
    final existing = _messageControllers[chatId];
    if (existing != null && !existing.isClosed) {
      return existing.stream;
    }

    late final StreamController<List<ChatMessage>> controller;
    controller = StreamController<List<ChatMessage>>.broadcast(
      onListen: () {
        // Emit cache lokal yang sudah ada segera saat listener terpasang
        _emitMessages(chatId);

        if (_messageFirestoreSubs.containsKey(chatId)) return;
        try {
          final sub = FirebaseFirestore.instance
              .collection('chats')
              .doc(chatId)
              .collection('messages')
              .snapshots(includeMetadataChanges: true)
              .listen(
            (snapshot) {
              final firestoreMessages = snapshot.docs
                  .map((doc) => ChatMessage.fromFirestore(doc))
                  .toList();

              // Pertahankan pesan optimistic yang sedang in-flight jika belum masuk snapshot
              final pendingIds = _pendingOptimisticIds[chatId];
              if (pendingIds != null && pendingIds.isNotEmpty) {
                final existingIds = firestoreMessages.map((m) => m.id).toSet();
                final localList = _localMessages[chatId] ?? const <ChatMessage>[];
                for (final localMsg in localList) {
                  if (pendingIds.contains(localMsg.id) &&
                      !existingIds.contains(localMsg.id)) {
                    firestoreMessages.add(localMsg);
                  }
                }
              }

              // Urutkan berdasarkan waktu pembuatan secara aman
              firestoreMessages.sort((a, b) {
                final aTime = resolveMessageDateTime(a);
                final bTime = resolveMessageDateTime(b);
                final cmp = aTime.compareTo(bTime);
                if (cmp != 0) return cmp;
                return a.id.compareTo(b.id);
              });

              _localMessages[chatId] = firestoreMessages;
              _emitMessages(chatId);
            },
            onError: (error) {
              debugPrint('[ChatService] Firestore stream error: $error');
              _emitMessages(chatId);
            },
          );
          _messageFirestoreSubs[chatId] = sub;
        } catch (_) {
          _emitMessages(chatId);
        }
      },
      onCancel: () {
        if (!controller.hasListener) {
          _messageFirestoreSubs.remove(chatId)?.cancel();
          _messageControllers.remove(chatId);
          controller.close();
        }
      },
    );

    _messageControllers[chatId] = controller;
    return controller.stream;
  }

  /// Mengirim pesan baru ke percakapan (baik oleh dokter maupun pasien).
  ///
  /// Menyimpan pesan dengan senderId dan receiverId yang tepat,
  /// serta memperbarui ringkasan percakapan dan counter unreadCount untuk penerima.
  Future<void> sendMessage({
    required String chatId,
    required String text,
    required bool isFromDoctor,
    String? messageId,
    String senderId = '',
    String receiverId = '',
    String senderName = '',
    String patientName = '',
    String patientId = '',
    String doctorId = '',
    String doctorName = '',
    String doctorSpecialist = '',
    String doctorImageUrl = '',
    String? senderRole,
    @visibleForTesting DateTime? sentAt,
  }) async {
    final now = sentAt ?? DateTime.now();
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');
    final timeStr = '$hour:$minute';
    final effectiveMessageId =
        messageId ?? 'msg_${now.millisecondsSinceEpoch}_${_messageSeq++}';

    final currentUser = UserService().currentUser;
    final bool isAdminSender =
        currentUser?.isAdmin == true || senderRole == 'admin';
    final effectiveSenderRole = senderRole ??
        (isAdminSender ? 'admin' : (isFromDoctor ? 'doctor' : 'patient'));

    final effectivePatientId = patientId.isNotEmpty
        ? patientId
        : (!isFromDoctor
            ? senderId
            : (receiverId.isNotEmpty ? receiverId : ''));

    final effectiveDoctorId = doctorId.isNotEmpty
        ? doctorId
        : (isFromDoctor
            ? senderId
            : (receiverId.isNotEmpty ? receiverId : ''));

    final effectivePatientName = patientName.isNotEmpty
        ? patientName
        : (isAdminSender ? 'Admin Osteo' : 'Pasien');

    // Tentukan sessionId aktif untuk pesan baru (Tahap 1 & 2)
    final idxDoc = _conversations.indexWhere((c) => c.chatId == chatId);
    final idxPat = _patientConversations.indexWhere((c) => c.chatId == chatId);
    final ConversationSummary? existingConv = idxDoc >= 0
        ? _conversations[idxDoc]
        : (idxPat >= 0 ? _patientConversations[idxPat] : null);

    bool isNewSession = false;
    String effectiveSessionId = existingConv?.sessionId ?? '';
    if (effectiveSessionId.isEmpty || existingConv?.status == 'closed') {
      effectiveSessionId = generateSessionId();
      isNewSession = true;
    }
    final bool isFirstPatientMessageInStartedSession =
        !isFromDoctor && _pendingNewSessions.remove(effectiveSessionId);
    final bool shouldSetStartedAt =
        isNewSession || isFirstPatientMessageInStartedSession;

    final message = ChatMessage(
      id: effectiveMessageId,
      text: text,
      time: timeStr,
      isFromDoctor: isFromDoctor,
      senderId: senderId,
      receiverId: receiverId,
      senderRole: effectiveSenderRole,
      isRead: false,
      createdAt: now,
      sessionId: effectiveSessionId,
    );

    // 1. Simpan ke cache lokal (optimistic update, deduplikasi berdasarkan ID) & emit ke stream segera
    _pendingOptimisticIds
        .putIfAbsent(chatId, () => <String>{})
        .add(effectiveMessageId);
    final localList = _localMessages.putIfAbsent(chatId, () => []);
    final existingIdx = localList.indexWhere((m) => m.id == effectiveMessageId);
    if (existingIdx >= 0) {
      localList[existingIdx] = message;
    } else {
      localList.add(message);
    }
    _emitMessages(chatId);

    // 2. Perbarui ringkasan percakapan dokter (urutan FIFO berdasarkan startedAt)
    // Capture existing status before modification (for Firestore write logic below)
    final String? existingStatusBeforeUpdate = existingConv?.consultationStatus;
    if (idxDoc >= 0) {
      final existing = _conversations[idxDoc];
      // Determine new consultationStatus
      final String newStatus = isFromDoctor
          ? 'active'
          : (existing.consultationStatus == 'completed'
              ? 'unread'
              : existing.consultationStatus);
      _conversations[idxDoc] = existing.copyWith(
        lastMessage: text,
        time: timeStr,
        updatedAt: now,
        unreadCount: isFromDoctor ? 0 : existing.unreadCount + 1,
        unreadCountDoctor: isFromDoctor ? 0 : existing.unreadCount + 1,
        unreadCountPatient:
            isFromDoctor ? existing.unreadCountPatient + 1 : 0,
        lastSenderRole: effectiveSenderRole,
        lastSenderId: senderId,
        isAdminChat: isAdminSender || existing.isAdminChat,
        consultationStatus: newStatus,
        sessionId: effectiveSessionId,
        status: 'active',
        startedAt: shouldSetStartedAt
            ? now
            : (existing.startedAt ?? existing.updatedAt ?? now),
        clearEndedAt: shouldSetStartedAt,
      );
    } else {
      _conversations.add(
        ConversationSummary(
          chatId: chatId,
          patientId: effectivePatientId,
          patientName: effectivePatientName,
          patientInitial: effectivePatientName.isNotEmpty
              ? effectivePatientName[0].toUpperCase()
              : 'P',
          doctorId: effectiveDoctorId,
          doctorName: doctorName,
          doctorSpecialist: doctorSpecialist,
          doctorImageUrl: doctorImageUrl,
          lastMessage: text,
          time: timeStr,
          isOnline: true,
          unreadCount: isFromDoctor ? 0 : 1,
          unreadCountDoctor: isFromDoctor ? 0 : 1,
          unreadCountPatient: isFromDoctor ? 1 : 0,
          lastSenderRole: effectiveSenderRole,
          lastSenderId: senderId,
          updatedAt: now,
          isAdminChat: isAdminSender,
          consultationStatus: isFromDoctor ? 'active' : 'unread',
          sessionId: effectiveSessionId,
          status: 'active',
          startedAt: now,
        ),
      );
    }
    sortDoctorConversationsFifoInPlace(_conversations);

    // 3. Perbarui ringkasan percakapan pasien (urutan WhatsApp: pesan terakhir di atas)
    if (idxPat >= 0) {
      final existing = _patientConversations.removeAt(idxPat);
      final String newStatus = isFromDoctor
          ? 'active'
          : (existing.consultationStatus == 'completed'
              ? 'unread'
              : existing.consultationStatus);
      _patientConversations.insert(
        0,
        existing.copyWith(
          lastMessage: text,
          time: timeStr,
          updatedAt: now,
          unreadCountPatient:
              isFromDoctor ? existing.unreadCountPatient + 1 : 0,
          unreadCountDoctor: isFromDoctor ? 0 : existing.unreadCountDoctor + 1,
          lastSenderRole: effectiveSenderRole,
          lastSenderId: senderId,
          isAdminChat: isAdminSender || existing.isAdminChat,
          consultationStatus: newStatus,
          sessionId: effectiveSessionId,
          status: 'active',
          startedAt: shouldSetStartedAt
              ? now
              : (existing.startedAt ?? existing.updatedAt ?? now),
          clearEndedAt: shouldSetStartedAt,
        ),
      );
    } else {
      _patientConversations.insert(
        0,
        ConversationSummary(
          chatId: chatId,
          patientId: effectivePatientId,
          patientName: effectivePatientName,
          patientInitial: effectivePatientName.isNotEmpty
              ? effectivePatientName[0].toUpperCase()
              : 'P',
          doctorId: effectiveDoctorId,
          doctorName: doctorName,
          doctorSpecialist: doctorSpecialist,
          doctorImageUrl: doctorImageUrl,
          lastMessage: text,
          time: timeStr,
          isOnline: true,
          unreadCount: isFromDoctor ? 0 : 1,
          unreadCountDoctor: isFromDoctor ? 0 : 1,
          unreadCountPatient: isFromDoctor ? 1 : 0,
          lastSenderRole: effectiveSenderRole,
          lastSenderId: senderId,
          updatedAt: now,
          isAdminChat: isAdminSender,
          consultationStatus: isFromDoctor ? 'active' : 'unread',
          sessionId: effectiveSessionId,
          status: 'active',
          startedAt: now,
        ),
      );
    }
    sortPatientConversationsLatestInPlace(_patientConversations);

    notifyListeners();

    // 4. Simpan ke Cloud Firestore
    try {
      final chatDocRef =
          FirebaseFirestore.instance.collection('chats').doc(chatId);

      // Metadata percakapan di dokumen induk 'chats/{chatId}'
      final Map<String, dynamic> chatMeta = {
        'chatId': chatId,
        'lastMessage': text,
        'latestMessage': text,
        'lastMessageTime': timeStr,
        'lastSenderRole': effectiveSenderRole,
        'lastSenderId': senderId,
        'isAdminChat': isAdminSender,
        'updatedAt': FieldValue.serverTimestamp(),
        'latestTimestamp': FieldValue.serverTimestamp(),
        // Jika dokter yang kirim: unreadCount dokter = 0, unreadCountPatient bertambah 1
        // Jika pasien/admin yang kirim: unreadCount dokter bertambah 1, unreadCountPatient = 0
        'unreadCount': isFromDoctor ? 0 : FieldValue.increment(1),
        'unreadCountDoctor': isFromDoctor ? 0 : FieldValue.increment(1),
        'unreadCountPatient': isFromDoctor ? FieldValue.increment(1) : 0,
        'isRead': isFromDoctor,
      };

      // Sinkronisasi consultationStatus ke Firestore:
      // - Pasien mengirim pesan pada chat 'completed' -> reset ke 'unread'
      // - Pasien mengirim pesan pada chat 'active' -> tetap 'active'
      // - Pasien mengirim pesan pada chat baru -> 'unread'
      // - Dokter mengirim pesan -> selalu 'active'
      String firestoreStatus = 'unread';
      bool preserveFirestoreStartedAt = false;
      DateTime? remoteStartedAt;
      if (isFromDoctor) {
        firestoreStatus = 'active';
      } else {
        String currentStatus = existingStatusBeforeUpdate ?? '';
        if (currentStatus.isEmpty) {
          try {
            final snap = await chatDocRef.get();
            if (snap.exists) {
              final d = snap.data();
              currentStatus = (d?['status'] ??
                      d?['consultationStatus'] ??
                      d?['consultation_status'])
                  ?.toString()
                  .toLowerCase()
                  .trim() ??
                  '';
              final bool docIsClosed = currentStatus == 'completed' ||
                  currentStatus == 'selesai' ||
                  currentStatus == 'closed';
              remoteStartedAt = ConversationSummary._parseDateTime(
                d?['startedAt'] ?? d?['createdAt'],
              );
              if (!docIsClosed && remoteStartedAt != null) {
                preserveFirestoreStartedAt = true;
              }
              final existingRemoteSessionId =
                  d?['sessionId']?.toString() ?? '';
              if (!docIsClosed && existingRemoteSessionId.isNotEmpty) {
                effectiveSessionId = existingRemoteSessionId;
              }
            }
          } catch (_) {}
        }

        if (currentStatus == 'completed' || currentStatus == 'selesai') {
          firestoreStatus = 'unread';
        } else if (currentStatus == 'active' || currentStatus == 'aktif') {
          firestoreStatus = 'active';
        } else {
          firestoreStatus = 'unread';
        }
      }
      chatMeta['consultationStatus'] = firestoreStatus;
      chatMeta['consultation_status'] = firestoreStatus;
      chatMeta['status'] = 'active';
      chatMeta['sessionId'] = effectiveSessionId;
      if (shouldSetStartedAt && !preserveFirestoreStartedAt) {
        chatMeta['startedAt'] = FieldValue.serverTimestamp();
        chatMeta['endedAt'] = null;
      }

      // Pastikan status di cache memori sinkron dengan status Firestore yang disimpan
      final currentIdxDoc =
          _conversations.indexWhere((c) => c.chatId == chatId);
      if (currentIdxDoc >= 0) {
        _conversations[currentIdxDoc] = _conversations[currentIdxDoc].copyWith(
          consultationStatus: firestoreStatus,
          sessionId: effectiveSessionId,
          startedAt: preserveFirestoreStartedAt ? remoteStartedAt : null,
        );
        if (preserveFirestoreStartedAt) {
          sortDoctorConversationsFifoInPlace(_conversations);
        }
      }
      final currentIdxPat =
          _patientConversations.indexWhere((c) => c.chatId == chatId);
      if (currentIdxPat >= 0) {
        _patientConversations[currentIdxPat] =
            _patientConversations[currentIdxPat].copyWith(
          consultationStatus: firestoreStatus,
          sessionId: effectiveSessionId,
          startedAt: preserveFirestoreStartedAt ? remoteStartedAt : null,
        );
      }

      if (effectiveDoctorId.isNotEmpty) {
        chatMeta['doctorId'] = effectiveDoctorId;
      }
      if (doctorName.isNotEmpty) chatMeta['doctorName'] = doctorName;
      if (doctorSpecialist.isNotEmpty) {
        chatMeta['doctorSpecialist'] = doctorSpecialist;
      }
      if (doctorImageUrl.isNotEmpty) {
        chatMeta['doctorImageUrl'] = doctorImageUrl;
      }
      if (effectivePatientId.isNotEmpty) {
        chatMeta['patientId'] = effectivePatientId;
      }
      if (patientName.isNotEmpty) {
        chatMeta['patientName'] = patientName;
      } else if (effectivePatientName.isNotEmpty && effectivePatientName != 'Pasien') {
        chatMeta['patientName'] = effectivePatientName;
      }

      // Selalu update ke dokumen chat di Firestore (fallback ke set merge jika dokumen belum ada)
      try {
        await chatDocRef.update(chatMeta);
      } catch (_) {
        await chatDocRef.set(chatMeta, SetOptions(merge: true));
      }

      // Simpan dokumen pesan di subkoleksi 'messages'
      final messageData = message.toMap();
      if (effectiveSessionId.isNotEmpty) {
        messageData['sessionId'] = effectiveSessionId;
      }
      await chatDocRef.collection('messages').doc(effectiveMessageId).set({
        ...messageData,
        'timestamp': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'localTimestamp': now.millisecondsSinceEpoch,
      });

      // Jika dokter yang membalas pesan, pastikan semua pesan pasien sebelumnya
      // di subkoleksi 'messages' ditandai sudah dibaca (isRead = true) di Firestore
      if (isFromDoctor) {
        try {
          final msgsSnap = await chatDocRef.collection('messages').get();
          if (msgsSnap.docs.isNotEmpty) {
            WriteBatch? batch;
            int count = 0;
            for (final doc in msgsSnap.docs) {
              final d = doc.data();
              final bool isMsgFromDoc = d['isFromDoctor'] as bool? ??
                  (d['senderRole']?.toString().toLowerCase() == 'doctor');
              final bool isMsgRead = d['isRead'] as bool? ?? false;
              final String isMsgStatus =
                  d['status']?.toString().toLowerCase().trim() ?? '';
              if (!isMsgFromDoc && (!isMsgRead || isMsgStatus != 'read')) {
                batch ??= FirebaseFirestore.instance.batch();
                batch.update(doc.reference, {
                  'isRead': true,
                  'status': 'read',
                  'readAt': FieldValue.serverTimestamp(),
                });
                count++;
                if (count >= 400) {
                  await batch.commit();
                  batch = null;
                  count = 0;
                }
              }
            }
            if (batch != null && count > 0) {
              await batch.commit();
            }
          }
        } catch (_) {}
      }
    } catch (e, stack) {
      debugPrint('[ChatService] Gagal sync ke Firestore (berjalan offline): $e\n$stack');
    } finally {
      _pendingOptimisticIds[chatId]?.remove(effectiveMessageId);
    }
  }

  /// Menyelesaikan konsultasi: mengubah status percakapan menjadi 'completed' dan status sesi menjadi 'closed'.
  /// Dipanggil ketika dokter menekan tombol "Simpan Ringkasan Konsultasi" pada Form SOAP.
  Future<void> completeConsultation(
    String chatId, {
    SoapNote? soap,
    String? patientPhoto,
  }) async {
    final now = DateTime.now();
    ConversationSummary? conv;
    final idx = _conversations.indexWhere((c) => c.chatId == chatId);
    if (idx >= 0) {
      conv = _conversations[idx];
      _conversations[idx] = conv.copyWith(
        consultationStatus: 'completed',
        status: 'closed',
        endedAt: now,
      );
    }
    final pIdx = _patientConversations.indexWhere((c) => c.chatId == chatId);
    if (pIdx >= 0) {
      conv ??= _patientConversations[pIdx];
      _patientConversations[pIdx] = _patientConversations[pIdx].copyWith(
        consultationStatus: 'completed',
        status: 'closed',
        endedAt: now,
      );
    }
    if (idx >= 0 || pIdx >= 0) {
      notifyListeners();
    }

    String patientId = conv?.patientId ?? '';
    String patientName = conv?.patientName ?? '';
    String resolvedPatientPhoto = patientPhoto ?? '';
    String doctorId = conv?.doctorId ?? '';
    String doctorName = conv?.doctorName ?? '';
    String doctorPhoto = conv?.doctorImageUrl ?? '';
    String doctorSpecialist = conv?.doctorSpecialist ?? '';
    String lastMsg = conv?.lastMessage ?? '';
    String sessionId = conv?.sessionId ?? '';
    DateTime? startedAt = conv?.startedAt;

    // Ambil data percakapan dari Firestore jika metadata lokal belum lengkap
    try {
      final chatDoc = await FirebaseFirestore.instance.collection('chats').doc(chatId).get();
      if (chatDoc.exists && chatDoc.data() != null) {
        final data = chatDoc.data()!;
        if (patientId.isEmpty) patientId = data['patientId']?.toString() ?? '';
        if (patientName.isEmpty) patientName = data['patientName']?.toString() ?? '';
        if (resolvedPatientPhoto.isEmpty) {
          resolvedPatientPhoto = data['patientPhoto']?.toString() ?? '';
        }
        if (doctorId.isEmpty) doctorId = data['doctorId']?.toString() ?? '';
        if (doctorName.isEmpty) doctorName = data['doctorName']?.toString() ?? '';
        if (doctorPhoto.isEmpty) {
          doctorPhoto = (data['doctorPhoto'] ?? data['doctorImageUrl'])?.toString() ?? '';
        }
        if (doctorSpecialist.isEmpty) doctorSpecialist = data['doctorSpecialist']?.toString() ?? '';
        if (lastMsg.isEmpty) lastMsg = data['lastMessage']?.toString() ?? '';
        if (sessionId.isEmpty) sessionId = data['sessionId']?.toString() ?? '';
        if (startedAt == null && data['startedAt'] is Timestamp) {
          startedAt = (data['startedAt'] as Timestamp).toDate();
        }
      }
    } catch (e) {
      debugPrint('[ChatService] Error mengambil metadata chat: $e');
    }

    if (doctorId.isEmpty) {
      final currentUser = UserService().currentUser;
      if (currentUser != null && currentUser.isDoctor && currentUser.uid.isNotEmpty) {
        doctorId = currentUser.uid;
      }
    }
    if (patientId.isEmpty &&
        doctorId.isNotEmpty &&
        chatId.startsWith('chat_${doctorId}_')) {
      patientId = chatId.substring('chat_${doctorId}_'.length);
    }

    if (sessionId.isEmpty) {
      sessionId = generateSessionId();
    }

    String patientNorm = '';
    // Lengkapi foto pasien dan Nomor Rekam Medis (No RM) dari profil users/{patientId} bila belum tersedia
    if (patientId.isNotEmpty) {
      try {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(patientId)
            .get();
        if (userDoc.exists && userDoc.data() != null) {
          final ud = userDoc.data()!;
          if (resolvedPatientPhoto.isEmpty) {
            resolvedPatientPhoto =
                (ud['photoUrl'] ?? ud['imageUrl'] ?? ud['avatarUrl'])?.toString() ?? '';
          }
          if (patientName.isEmpty) {
            patientName = ud['name']?.toString() ?? '';
          }
          patientNorm = (ud['norm'] ?? ud['patientNorm'] ?? '').toString();
        }
      } catch (_) {}
    }

    final docMatch = DoctorRepository().getDoctorById(doctorId);
    if (docMatch != null) {
      if (doctorId.isEmpty || doctorId == docMatch.id) {
        if (docMatch.uid.isNotEmpty) doctorId = docMatch.uid;
      }
      if (doctorName.isEmpty) doctorName = docMatch.name;
      if (doctorPhoto.isEmpty) doctorPhoto = docMatch.imageUrl;
      if (doctorSpecialist.isEmpty) doctorSpecialist = docMatch.specialist;
    }

    final allMsgs = _localMessages[chatId] ?? [];
    final sessionMsgs = allMsgs.any((m) => m.sessionId == sessionId)
        ? allMsgs.where((m) => m.sessionId == sessionId).toList()
        : allMsgs;
    final messageCount = sessionMsgs.length;
    final effectiveStartedAt = startedAt ??
        (sessionMsgs.isNotEmpty
            ? resolveMessageDateTime(sessionMsgs.first)
            : now);
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    final dateStr = '${now.day} ${months[now.month - 1]} ${now.year}';
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')} WIB';

    // Gunakan sessionId sebagai consultationId tunggal agar dokter dan pasien merujuk ke 1 sumber data yang sama
    final consultationId = sessionId;

    final historyItem = ConsultationHistory(
      id: consultationId,
      sessionId: sessionId,
      chatId: chatId,
      doctorId: doctorId,
      doctorName: doctorName,
      doctorPhoto: doctorPhoto,
      doctorImageUrl: doctorPhoto,
      doctorSpecialist: doctorSpecialist,
      doctorHospital: docMatch?.hospital ?? '',
      patientId: patientId,
      patientName: patientName,
      patientNorm: patientNorm,
      patientPhoto: resolvedPatientPhoto,
      date: dateStr,
      time: timeStr,
      summary: soap != null && soap.subjective.trim().isNotEmpty
          ? soap.subjective.trim()
          : (lastMsg.isNotEmpty
              ? lastMsg
              : 'Sesi konsultasi medis telah diselesaikan.'),
      diagnosis: soap != null && soap.assessment.trim().isNotEmpty
          ? soap.assessment.trim()
          : 'Konsultasi Selesai',
      doctorNotes: soap != null && soap.objective.trim().isNotEmpty
          ? soap.objective.trim()
          : 'Konsultasi selesai dengan ${patientName.isNotEmpty ? patientName : 'pasien'}.',
      doctorRecommendation: soap != null && soap.plan.trim().isNotEmpty
          ? soap.plan.trim()
          : 'Lanjutkan anjuran dokter dan kontrol berkala bila diperlukan.',
      nutritionRecommendation:
          'Pertahankan asupan kalsium dan vitamin D seimbang.',
      followUpAdvice: soap != null && soap.plan.trim().isNotEmpty
          ? soap.plan.trim()
          : 'Lakukan kontrol berkala atau evaluasi lanjutan dalam 1-3 bulan ke depan.',
      soap: soap,
      consultationStatus: 'completed',
      messageCount: messageCount,
      messages: sessionMsgs,
      createdAt: effectiveStartedAt,
      completedAt: now,
    );

    // 1. Update status chats/{chatId} di Firestore (status = 'closed', endedAt = serverTimestamp)
    await _persistConsultationStatusToFirestore(
      chatId,
      'completed',
      sessionStatus: 'closed',
      endedAtServerTimestamp: true,
    );

    // 2. Simpan satu sumber data ringkasan SOAP pada koleksi 'consultations/{consultationId}'
    try {
      await FirebaseFirestore.instance
          .collection('consultations')
          .doc(consultationId)
          .set({
        ...historyItem.toFirestore(),
        'status': 'Completed',
        'lastMessage': lastMsg,
        'startedAt': Timestamp.fromDate(effectiveStartedAt),
        'endedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[ChatService] Warning simpan dokumen consultations/$consultationId: $e');
    }

    // 3. Sinkronkan ke ConsultationHistoryService & users/{patientId}/riwayat_konsultasi dengan ID yang sama
    try {
      ConsultationHistoryService().addConsultation(
        historyItem,
        syncToFirestore: false,
      );
      if (patientId.isNotEmpty) {
        await ConsultationHistoryService().saveConsultation(
          historyItem,
          targetUserId: patientId,
          mirrorToConsultations: false,
        );
      }
    } catch (e) {
      debugPrint('[ChatService] Warning simpan riwayat konsultasi pasien: $e');
    }
  }

  /// Tahap 5: Memulai sesi konsultasi baru pada room chat yang sama.
  /// Membuat sessionId baru, mengubah status menjadi 'active', dan mereset endedAt.
  Future<String> startNewSession(String chatId) async {
    final newSessionId = generateSessionId();
    _pendingNewSessions.add(newSessionId);
    final now = DateTime.now();

    final idx = _conversations.indexWhere((c) => c.chatId == chatId);
    if (idx >= 0) {
      _conversations[idx] = _conversations[idx].copyWith(
        sessionId: newSessionId,
        status: 'active',
        consultationStatus: 'active',
        startedAt: now,
        clearEndedAt: true,
      );
      sortDoctorConversationsFifoInPlace(_conversations);
    }
    final pIdx = _patientConversations.indexWhere((c) => c.chatId == chatId);
    if (pIdx >= 0) {
      _patientConversations[pIdx] = _patientConversations[pIdx].copyWith(
        sessionId: newSessionId,
        status: 'active',
        consultationStatus: 'active',
        startedAt: now,
        clearEndedAt: true,
      );
      sortPatientConversationsLatestInPlace(_patientConversations);
    }
    if (idx >= 0 || pIdx >= 0) {
      notifyListeners();
    }

    if (chatId.trim().isNotEmpty) {
      try {
        final chatDocRef =
            FirebaseFirestore.instance.collection('chats').doc(chatId);
        final payload = <String, dynamic>{
          'sessionId': newSessionId,
          'status': 'active',
          'consultationStatus': 'active',
          'consultation_status': 'active',
          'startedAt': FieldValue.serverTimestamp(),
          'endedAt': null,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        try {
          await chatDocRef.update(payload);
        } catch (_) {
          await chatDocRef.set(payload, SetOptions(merge: true));
        }
      } catch (e) {
        debugPrint('[ChatService] Warning startNewSession $chatId: $e');
      }
    }

    return newSessionId;
  }

  /// Helper internal untuk menulis field status konsultasi secara konsisten ke Firestore
  Future<void> _persistConsultationStatusToFirestore(
    String chatId,
    String newStatus, {
    String? sessionStatus,
    bool endedAtServerTimestamp = false,
  }) async {
    if (chatId.trim().isEmpty) return;
    final statusPayload = <String, dynamic>{
      'consultationStatus': newStatus,
      'consultation_status': newStatus,
      'status': sessionStatus ?? (newStatus == 'completed' ? 'closed' : newStatus),
      'updatedAt': FieldValue.serverTimestamp(),
      if (endedAtServerTimestamp) 'endedAt': FieldValue.serverTimestamp(),
    };
    final chatDocRef =
        FirebaseFirestore.instance.collection('chats').doc(chatId);
    try {
      await chatDocRef.update(statusPayload);
      debugPrint(
          '[ChatService] Status chat $chatId berhasil di-update ke Firestore: $newStatus');
    } catch (e) {
      try {
        await chatDocRef.set(statusPayload, SetOptions(merge: true));
        debugPrint(
            '[ChatService] Status chat $chatId di-set ke Firestore: $newStatus');
      } catch (err) {
        debugPrint(
            '[ChatService] Gagal simpan status chat $chatId ke Firestore: $err');
      }
    }
  }

  /// Memperbarui status konsultasi secara permanen ke Firestore
  Future<void> updateConsultationStatus(String chatId, String newStatus) async {
    final idx = _conversations.indexWhere((c) => c.chatId == chatId);
    if (idx >= 0) {
      _conversations[idx] = _conversations[idx].copyWith(
        consultationStatus: newStatus,
      );
      notifyListeners();
    }
    final pIdx = _patientConversations.indexWhere((c) => c.chatId == chatId);
    if (pIdx >= 0) {
      _patientConversations[pIdx] = _patientConversations[pIdx].copyWith(
        consultationStatus: newStatus,
      );
      notifyListeners();
    }

    await _persistConsultationStatusToFirestore(chatId, newStatus);
  }

  /// Filter percakapan berdasarkan status konsultasi
  List<ConversationSummary> get unreadConversations => List.unmodifiable(
      _conversations.where((c) => c.consultationStatus == 'unread'));

  List<ConversationSummary> get activeConversations => List.unmodifiable(
      _conversations.where((c) => c.consultationStatus == 'active'));

  List<ConversationSummary> get completedConversations => List.unmodifiable(
      _conversations.where((c) => c.consultationStatus == 'completed'));
}
