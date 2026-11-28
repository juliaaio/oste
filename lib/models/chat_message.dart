import 'package:cloud_firestore/cloud_firestore.dart';

/// Model representasi data pesan dalam percakapan chat konsultasi
class ChatMessage {
  final String id;
  final String text;
  final String time;
  final bool isFromDoctor;
  final bool isSystemClosing;
  final String senderId;
  final String receiverId;
  final String senderRole;
  final bool isRead;
  final String status; // 'sent' | 'delivered' | 'read'
  final DateTime? readAt;
  final DateTime? createdAt;
  final String? sessionId;

  const ChatMessage({
    required this.id,
    required this.text,
    required this.time,
    required this.isFromDoctor,
    this.isSystemClosing = false,
    this.senderId = '',
    this.receiverId = '',
    String? senderRole,
    this.isRead = false,
    String? status,
    this.readAt,
    this.createdAt,
    this.sessionId,
  })  : senderRole = senderRole ?? (isFromDoctor ? 'doctor' : 'patient'),
        status = status ?? (isRead ? 'read' : 'sent');

  /// Apakah pesan ini dikirim oleh Admin
  bool get isFromAdmin => senderRole.toLowerCase() == 'admin';

  ChatMessage copyWith({
    String? id,
    String? text,
    String? time,
    bool? isFromDoctor,
    bool? isSystemClosing,
    String? senderId,
    String? receiverId,
    String? senderRole,
    bool? isRead,
    String? status,
    DateTime? readAt,
    DateTime? createdAt,
    String? sessionId,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      text: text ?? this.text,
      time: time ?? this.time,
      isFromDoctor: isFromDoctor ?? this.isFromDoctor,
      isSystemClosing: isSystemClosing ?? this.isSystemClosing,
      senderId: senderId ?? this.senderId,
      receiverId: receiverId ?? this.receiverId,
      senderRole: senderRole ?? this.senderRole,
      isRead: isRead ?? this.isRead,
      status: status ?? this.status,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt ?? this.createdAt,
      sessionId: sessionId ?? this.sessionId,
    );
  }

  /// Membuat ChatMessage dari Map data Firestore
  factory ChatMessage.fromMap(String id, Map<String, dynamic> data) {
    DateTime? dt;
    final rawCreated =
        data['timestamp'] ?? data['createdAt'] ?? data['localTimestamp'];
    if (rawCreated is Timestamp) {
      dt = rawCreated.toDate();
    } else if (rawCreated is String) {
      dt = DateTime.tryParse(rawCreated);
    } else if (rawCreated is int) {
      dt = DateTime.fromMillisecondsSinceEpoch(rawCreated);
    } else if (rawCreated is DateTime) {
      dt = rawCreated;
    }

    if (dt == null && id.startsWith('msg_')) {
      final ms = int.tryParse(id.substring(4));
      if (ms != null && ms > 0) {
        dt = DateTime.fromMillisecondsSinceEpoch(ms);
      }
    }
    dt ??= DateTime.now();

    DateTime? readDt;
    final rawReadAt = data['readAt'];
    if (rawReadAt is Timestamp) {
      readDt = rawReadAt.toDate();
    } else if (rawReadAt is String) {
      readDt = DateTime.tryParse(rawReadAt);
    } else if (rawReadAt is int) {
      readDt = DateTime.fromMillisecondsSinceEpoch(rawReadAt);
    } else if (rawReadAt is DateTime) {
      readDt = rawReadAt;
    }

    final isFromDoc = data['isFromDoctor'] as bool? ??
        (data['senderRole']?.toString().toLowerCase() == 'doctor');
    final isRead = data['isRead'] as bool? ?? false;
    final rawStatus = data['status']?.toString().toLowerCase().trim() ?? '';
    final status = (isRead || rawStatus == 'read')
        ? 'read'
        : (rawStatus == 'delivered' ? 'delivered' : 'sent');

    return ChatMessage(
      id: id,
      text: data['text']?.toString() ?? '',
      time: data['time']?.toString() ?? '',
      isFromDoctor: isFromDoc,
      isSystemClosing: data['isSystemClosing'] as bool? ?? false,
      senderId: data['senderId']?.toString() ?? '',
      receiverId: data['receiverId']?.toString() ?? '',
      senderRole: data['senderRole']?.toString() ??
          (isFromDoc ? 'doctor' : 'patient'),
      isRead: isRead || status == 'read',
      status: status,
      readAt: readDt,
      createdAt: dt,
      sessionId: data['sessionId']?.toString(),
    );
  }

  /// Membuat ChatMessage dari DocumentSnapshot Firestore
  factory ChatMessage.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return ChatMessage.fromMap(doc.id, doc.data() ?? {});
  }

  /// Konversi ke Map untuk disimpan di Cloud Firestore
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'text': text,
      'time': time,
      'isFromDoctor': isFromDoctor,
      'isSystemClosing': isSystemClosing,
      'senderId': senderId,
      'receiverId': receiverId,
      'senderRole': senderRole,
      'isRead': isRead || status == 'read',
      'status': isRead ? 'read' : status,
      'readAt': readAt != null ? Timestamp.fromDate(readAt!) : null,
      if (sessionId != null && sessionId!.isNotEmpty) 'sessionId': sessionId,
      if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      if (createdAt != null) 'localTimestamp': createdAt!.millisecondsSinceEpoch,
    };
  }
}
