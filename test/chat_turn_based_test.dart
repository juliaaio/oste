import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/features/consultation/chat_bubble.dart';
import 'package:oste/features/consultation/chat_page.dart';
import 'package:oste/models/doctor_model.dart';
import 'package:oste/models/user_model.dart';
import 'package:oste/services/chat_service.dart';
import 'package:oste/services/user_service.dart';

void main() {
  const doctorUid = 'firebase_uid_doc_turn_001';
  const patientUid = 'firebase_uid_pat_turn_001';

  const mockDoctor = DoctorModel(
    uid: doctorUid,
    id: doctorUid,
    name: 'dr. Andi Wijaya, Sp.OT',
    email: 'andi@osteocare.com',
    specialist: 'Sp. Orthopaedi & Traumatologi',
    isActive: true,
  );

  const mockPatient = UserModel(
    uid: patientUid,
    name: 'Budi Hartono',
    email: 'budi@gmail.com',
    role: 'patient',
  );

  group('Turn-Based Messaging Unit Tests', () {
    test('Empty conversation: patientCanSend = true, doctorCanSend = false', () {
      expect(
        ChatService.canSendMessage(messages: const [], isDoctorPOV: false),
        isTrue,
      );
      expect(
        ChatService.canSendMessage(messages: const [], isDoctorPOV: true),
        isFalse,
      );
    });

    test('Latest message from patient: patientCanSend = false, doctorCanSend = true', () {
      const msgs = [
        ChatMessage(
          id: 'm1',
          text: 'Hello Doctor, my knee hurts.',
          time: '09:00',
          isFromDoctor: false,
          senderRole: 'patient',
        ),
      ];
      expect(
        ChatService.canSendMessage(messages: msgs, isDoctorPOV: false),
        isFalse,
      );
      expect(
        ChatService.canSendMessage(messages: msgs, isDoctorPOV: true),
        isTrue,
      );
    });

    test('After doctor replies once: both patient and doctor can send unlimited messages', () {
      const msgs = [
        ChatMessage(
          id: 'm1',
          text: 'Hello Doctor, my knee hurts.',
          time: '09:00',
          isFromDoctor: false,
          senderRole: 'patient',
        ),
        ChatMessage(
          id: 'm2',
          text: 'When did the pain begin?',
          time: '09:02',
          isFromDoctor: true,
          senderRole: 'doctor',
        ),
      ];
      expect(
        ChatService.canSendMessage(messages: msgs, isDoctorPOV: false),
        isTrue,
      );
      expect(
        ChatService.canSendMessage(messages: msgs, isDoctorPOV: true),
        isTrue,
      );

      // Even if patient sends multiple consecutive messages after doctor replied, both remain unlocked
      final msgsWithPatientFollowUp = [
        ...msgs,
        const ChatMessage(
          id: 'm3',
          text: 'Three days ago.',
          time: '09:03',
          isFromDoctor: false,
          senderRole: 'patient',
        ),
      ];
      expect(
        ChatService.canSendMessage(
          messages: msgsWithPatientFollowUp,
          isDoctorPOV: false,
        ),
        isTrue,
      );
      expect(
        ChatService.canSendMessage(
          messages: msgsWithPatientFollowUp,
          isDoctorPOV: true,
        ),
        isTrue,
      );
    });
  });

  group('Turn-Based Messaging Widget Tests', () {
    final chatId = ChatService.formatChatId(
      doctorId: doctorUid,
      patientId: patientUid,
    );

    setUp(() {
      ChatService().clearForTesting();
    });

    tearDown(() {
      ChatService().clearForTesting();
      UserService().setCurrentUserForTesting(null);
    });

    testWidgets(
        'Patient sends first message -> input locks -> doctor replies -> patient can send multiple consecutive messages',
        (tester) async {
      UserService().setCurrentUserForTesting(mockPatient);

      await tester.pumpWidget(
        MaterialApp(
          home: ChatPage(
            doctor: mockDoctor,
            chatId: chatId,
            patientId: patientUid,
            patientName: mockPatient.name,
            isDoctorPOV: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Initial state: patient TextField enabled with "Type your message..."
      var textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.enabled, isTrue);
      expect(textField.showCursor, isTrue);
      expect(find.text('Type your message...'), findsOneWidget);

      // 2. Patient sends first message
      await tester.enterText(
        find.byType(TextField),
        'Hello Doctor, my knee has been hurting for three days.',
      );
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Message appears immediately & patient input locks
      expect(
        find.text('Hello Doctor, my knee has been hurting for three days.'),
        findsOneWidget,
      );
      textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.enabled, isFalse);
      expect(textField.showCursor, isFalse);
      expect(find.text("Waiting for doctor's reply..."), findsOneWidget);

      // 3. Doctor replies via ChatService stream
      await ChatService().sendMessage(
        chatId: chatId,
        text: 'When did the pain begin?',
        isFromDoctor: true,
        senderId: doctorUid,
        receiverId: patientUid,
        patientId: patientUid,
        patientName: mockPatient.name,
        doctorId: doctorUid,
        doctorName: mockDoctor.name,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Patient input immediately unlocks without reopening chat
      expect(find.text('When did the pain begin?'), findsOneWidget);
      textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.enabled, isTrue);
      expect(textField.showCursor, isTrue);
      expect(find.text('Type your message...'), findsOneWidget);

      // 4. Patient sends second and third consecutive messages -> input stays enabled
      await tester.enterText(find.byType(TextField), 'Three days ago.');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Three days ago.'), findsOneWidget);
      textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.enabled, isTrue);
      expect(find.text('Type your message...'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Also swollen in the morning.');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Also swollen in the morning.'), findsOneWidget);
      textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.enabled, isTrue);
    });

    testWidgets('Doctor POV starts disabled when empty, enables after patient sends, stays enabled after doctor replies',
        (tester) async {
      UserService().setCurrentUserForTesting(
        const UserModel(
          uid: doctorUid,
          name: 'dr. Andi Wijaya, Sp.OT',
          email: 'andi@osteocare.com',
          role: 'doctor',
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ChatPage(
            doctor: mockDoctor,
            chatId: chatId,
            patientId: patientUid,
            patientName: mockPatient.name,
            isDoctorPOV: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Empty conversation -> doctor disabled
      var textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.enabled, isFalse);

      // Patient sends message -> doctor enabled
      await ChatService().sendMessage(
        chatId: chatId,
        text: 'Dok, lutut saya sakit.',
        isFromDoctor: false,
        senderId: patientUid,
        receiverId: doctorUid,
        patientId: patientUid,
        patientName: mockPatient.name,
        doctorId: doctorUid,
        doctorName: mockDoctor.name,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.enabled, isTrue);

      // Doctor replies -> doctor stays enabled and can send consecutive messages
      await tester.enterText(find.byType(TextField), 'Sejak kapan sakitnya?');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Sejak kapan sakitnya?'), findsOneWidget);
      textField = tester.widget<TextField>(find.byType(TextField));
      expect(textField.enabled, isTrue);
    });
  });
}
