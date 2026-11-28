import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/models/chat_message.dart';
import 'package:oste/services/chat_service.dart';

void main() {
  group('WhatsApp-style Unread Message System', () {
    test('New ChatMessage defaults to isRead = false and readAt = null in toMap()', () {
      final msg = ChatMessage(
        id: 'msg_1001',
        text: 'Halo dokter',
        time: '09:30',
        isFromDoctor: false,
        senderId: 'patient_uid_1',
        receiverId: 'doctor_uid_1',
        createdAt: DateTime(2026, 11, 28, 9, 30),
      );

      expect(msg.isRead, isFalse);
      expect(msg.readAt, isNull);
      expect(msg.status, 'sent');

      final map = msg.toMap();
      expect(map['isRead'], isFalse);
      expect(map.containsKey('readAt'), isTrue);
      expect(map['readAt'], isNull);
    });

    test('ChatMessage.fromMap parses isRead and Timestamp readAt', () {
      final readDate = DateTime(2026, 11, 28, 9, 35);
      final msg = ChatMessage.fromMap('msg_1002', {
        'text': 'Silakan ceritakan keluhan Anda',
        'time': '09:31',
        'isFromDoctor': true,
        'senderId': 'doctor_uid_1',
        'receiverId': 'patient_uid_1',
        'isRead': true,
        'readAt': Timestamp.fromDate(readDate),
        'status': 'read',
      });

      expect(msg.isRead, isTrue);
      expect(msg.readAt, readDate);
      expect(msg.status, 'read');
    });

    test('ConversationSummary exposes unreadCount, latestMessage, latestTimestamp', () {
      const summary = ConversationSummary(
        chatId: 'chat_doc1_pat1',
        patientId: 'pat1',
        patientName: 'Budi',
        patientInitial: 'B',
        doctorId: 'doc1',
        lastMessage: 'Apakah sudah membaik?',
        time: '10:15',
        isOnline: true,
        unreadCount: 3,
        unreadCountPatient: 2,
      );

      expect(summary.unreadCount, 3);
      expect(summary.unreadCountPatient, 2);
      expect(summary.latestMessage, 'Apakah sudah membaik?');
      expect(summary.latestTimestamp, '10:15');
    });
  });
}
