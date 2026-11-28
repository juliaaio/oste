import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/features/consultation/chat_bubble.dart';
import 'package:oste/features/consultation/chat_page.dart';
import 'package:oste/features/consultation/doctor_card.dart';
import 'package:oste/models/chat_message.dart';
import 'package:oste/models/doctor_model.dart';
import 'package:oste/models/user_model.dart';
import 'package:oste/services/chat_service.dart';
import 'package:oste/services/user_service.dart';

void main() {
  const doctorUid = 'firebase_uid_doc_andi_001';
  const patientUid = 'firebase_uid_pat_budi_001';

  const mockDoctor = DoctorModel(
    uid: doctorUid,
    id: doctorUid,
    name: 'dr. Andi Wijaya, Sp.OT',
    email: 'andi.wijaya@osteocare.com',
    specialist: 'Sp. Orthopaedi & Traumatologi',
    hospital: 'RS Orthopedi & Traumatologi',
    experienceYears: 10,
    isActive: true,
  );

  const mockPatient = UserModel(
    uid: patientUid,
    name: 'Budi Hartono',
    email: 'budi@gmail.com',
    role: 'patient',
  );

  group('ChatBubble POV Tests', () {
    testWidgets('Patient POV renders doctor message on left and patient on right',
        (tester) async {
      const docMsg = ChatMessage(
        id: 'msg_1',
        text: 'Pesan dari dokter',
        time: '10:00',
        isFromDoctor: true,
        senderId: doctorUid,
        receiverId: patientUid,
      );

      const patientMsg = ChatMessage(
        id: 'msg_2',
        text: 'Pesan dari pasien',
        time: '10:01',
        isFromDoctor: false,
        senderId: patientUid,
        receiverId: doctorUid,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: const [
                ChatBubble(
                  message: docMsg,
                  doctorAvatarUrl: '',
                  isDoctorPOV: false,
                ),
                ChatBubble(
                  message: patientMsg,
                  doctorAvatarUrl: '',
                  isDoctorPOV: false,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DoctorChatBubble), findsOneWidget);
      expect(find.byType(UserChatBubble), findsOneWidget);
      expect(find.byType(PatientChatBubble), findsNothing);
    });

    testWidgets('Doctor POV renders patient message on left and doctor on right',
        (tester) async {
      const patientMsg = ChatMessage(
        id: 'msg_1',
        text: 'Dok, punggung saya sakit',
        time: '08:20',
        isFromDoctor: false,
        senderId: patientUid,
        receiverId: doctorUid,
      );

      const docMsg = ChatMessage(
        id: 'msg_2',
        text: 'Baik, silakan istirahat dulu',
        time: '08:22',
        isFromDoctor: true,
        senderId: doctorUid,
        receiverId: patientUid,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: const [
                ChatBubble(
                  message: patientMsg,
                  doctorAvatarUrl: '',
                  isDoctorPOV: true,
                  patientInitial: 'B',
                ),
                ChatBubble(
                  message: docMsg,
                  doctorAvatarUrl: '',
                  isDoctorPOV: true,
                  patientInitial: 'B',
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(PatientChatBubble), findsOneWidget);
      expect(find.text('B'), findsOneWidget);
      expect(find.byType(UserChatBubble), findsOneWidget);
      expect(find.byType(DoctorChatBubble), findsNothing);
    });
  });

  group('ChatPage Doctor Mode (POV Dokter) Tests', () {
    final chatId = ChatService.formatChatId(
      doctorId: doctorUid,
      patientId: patientUid,
    );

    setUp(() {
      ChatService().clearForTesting();
      UserService().setCurrentUserForTesting(
        const UserModel(
          uid: doctorUid,
          name: 'dr. Andi Wijaya, Sp.OT',
          email: 'andi.wijaya@osteocare.com',
          role: 'doctor',
          specialist: 'Sp. Orthopaedi & Traumatologi',
        ),
      );
    });

    tearDown(() {
      ChatService().clearForTesting();
      UserService().setCurrentUserForTesting(null);
    });

    testWidgets(
        'Doctor POV header displays Patient Name, not Doctor Name, and renders realtime messages without auto greeting',
        (tester) async {
      await ChatService().sendMessage(
        chatId: chatId,
        text: 'Dok, saya masih merasakan nyeri punggung bawah.',
        isFromDoctor: false,
        senderId: patientUid,
        receiverId: doctorUid,
        patientName: 'Budi Hartono',
        patientId: patientUid,
        doctorId: doctorUid,
        doctorName: mockDoctor.name,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ChatPage(
            doctor: mockDoctor,
            chatId: chatId,
            patientId: patientUid,
            patientName: 'Budi Hartono',
            patientInitial: 'B',
            isPatientOnline: true,
            isDoctorPOV: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Budi Hartono'), findsOneWidget);
      expect(find.text('Pasien OsteoCare'), findsOneWidget);
      expect(find.text('Online'), findsOneWidget);
      expect(find.text(mockDoctor.name), findsNothing);
      expect(find.textContaining('Selamat pagi, Aulia'), findsNothing);
      expect(
        find.text('Dok, saya masih merasakan nyeri punggung bawah.'),
        findsOneWidget,
      );
      expect(find.byType(PatientChatBubble), findsOneWidget);
    });

    testWidgets(
        'Doctor sends message manually without triggering any bot automated reply',
        (tester) async {
      final manualChatId = ChatService.formatChatId(
        doctorId: doctorUid,
        patientId: 'firebase_uid_pat_ahmad_002',
      );

      // Pasien memulai percakapan terlebih dahulu (turn-based: patient -> doctor)
      await ChatService().sendMessage(
        chatId: manualChatId,
        text: 'Halo dok, lutut saya nyeri saat latihan.',
        isFromDoctor: false,
        senderId: 'firebase_uid_pat_ahmad_002',
        receiverId: doctorUid,
        patientId: 'firebase_uid_pat_ahmad_002',
        patientName: 'Ahmad Maulana',
        doctorId: doctorUid,
        doctorName: mockDoctor.name,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ChatPage(
            doctor: mockDoctor,
            chatId: manualChatId,
            patientId: 'firebase_uid_pat_ahmad_002',
            patientName: 'Ahmad Maulana',
            patientInitial: 'A',
            isPatientOnline: true,
            isDoctorPOV: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'Halo Ahmad, silakan kurangi beban latihan.',
      );
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(
        find.text('Halo Ahmad, silakan kurangi beban latihan.'),
        findsOneWidget,
      );
      expect(find.byType(UserChatBubble), findsOneWidget);
      expect(
        find.textContaining('Dari data kamu, coba atur pola makan'),
        findsNothing,
      );
      expect(find.text('Lihat Ringkasan Konsultasi'), findsNothing);

      final savedMessages = ChatService().getMessages(manualChatId);
      expect(savedMessages.isNotEmpty, isTrue);
      expect(savedMessages.last.text,
          equals('Halo Ahmad, silakan kurangi beban latihan.'));
      expect(savedMessages.last.isFromDoctor, isTrue);
      expect(savedMessages.last.senderId, equals(doctorUid));
    });

    testWidgets(
        'Patient POV displays Doctor in header and streams bidirectional messages',
        (tester) async {
      UserService().setCurrentUserForTesting(mockPatient);

      await ChatService().sendMessage(
        chatId: chatId,
        text: 'Halo dok, saya ingin konsultasi tulang.',
        isFromDoctor: false,
        senderId: patientUid,
        receiverId: doctorUid,
        patientName: mockPatient.name,
        patientId: patientUid,
        doctorId: doctorUid,
        doctorName: mockDoctor.name,
      );

      await ChatService().sendMessage(
        chatId: chatId,
        text: 'Halo Pak Budi, silakan ceritakan keluhannya.',
        isFromDoctor: true,
        senderId: doctorUid,
        receiverId: patientUid,
        patientName: mockPatient.name,
        patientId: patientUid,
        doctorId: doctorUid,
        doctorName: mockDoctor.name,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ChatPage(
            doctor: mockDoctor,
            chatId: chatId,
            patientId: patientUid,
            isDoctorPOV: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(mockDoctor.name), findsOneWidget);
      expect(find.text(mockDoctor.specialist), findsOneWidget);
      expect(find.text('Halo dok, saya ingin konsultasi tulang.'), findsOneWidget);
      expect(find.text('Halo Pak Budi, silakan ceritakan keluhannya.'), findsOneWidget);
    });

    testWidgets(
        'Patient sends FIRST message on a new conversation and bubble appears immediately without exiting ChatPage',
        (tester) async {
      UserService().setCurrentUserForTesting(mockPatient);
      final freshChatId = ChatService.formatChatId(
        doctorId: doctorUid,
        patientId: 'firebase_uid_pat_new_003',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ChatPage(
            doctor: mockDoctor,
            chatId: freshChatId,
            patientId: 'firebase_uid_pat_new_003',
            patientName: 'Sari Dewi',
            isDoctorPOV: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Awalnya belum ada pesan
      expect(find.text('Pesan pertama saya dok'), findsNothing);

      // Pasien mengetik dan menekan tombol Kirim
      await tester.enterText(find.byType(TextField), 'Pesan pertama saya dok');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Bubble pesan pertama langsung tampil di layar tanpa keluar-masuk halaman & tanpa duplikat
      expect(find.text('Pesan pertama saya dok'), findsOneWidget);
      expect(find.byType(UserChatBubble), findsOneWidget);
    });
  });

  group('Patient Notification, Realtime Stream & Unread Indicator Tests', () {
    final chatId = ChatService.formatChatId(
      doctorId: doctorUid,
      patientId: patientUid,
    );

    setUp(() {
      ChatService().clearForTesting();
      UserService().setCurrentUserForTesting(mockPatient);
    });

    tearDown(() {
      ChatService().clearForTesting();
      UserService().setCurrentUserForTesting(null);
    });

    test('ChatService.formatChatId produces consistent deterministic chatId using Firebase UIDs', () {
      final id1 = ChatService.formatChatId(doctorId: doctorUid, patientId: patientUid);
      final id2 = ChatService.formatChatId(doctorId: doctorUid, patientId: patientUid);
      expect(id1, equals('chat_${doctorUid}_$patientUid'));
      expect(id1, equals(id2));
    });

    test('Bidirectional messaging updates unreadCount, sender/receiver UIDs, and emits on stream', () async {
      await ChatService().sendMessage(
        chatId: chatId,
        text: 'Halo dok, apakah suplemen kalsium aman?',
        isFromDoctor: false,
        senderId: patientUid,
        receiverId: doctorUid,
        patientName: mockPatient.name,
        patientId: patientUid,
        doctorId: doctorUid,
      );

      var messages = ChatService().getMessages(chatId);
      expect(messages.last.senderId, equals(patientUid));
      expect(messages.last.receiverId, equals(doctorUid));
      expect(messages.last.isFromDoctor, isFalse);

      await ChatService().sendMessage(
        chatId: chatId,
        text: 'Aman jika dikonsumsi sesuai dosis harian ya Pak Budi.',
        isFromDoctor: true,
        senderId: doctorUid,
        receiverId: patientUid,
        patientName: mockPatient.name,
        patientId: patientUid,
        doctorId: doctorUid,
      );

      messages = ChatService().getMessages(chatId);
      final docReply = messages.last;
      expect(docReply.senderId, equals(doctorUid));
      expect(docReply.receiverId, equals(patientUid));
      expect(docReply.isFromDoctor, isTrue);
      expect(docReply.isRead, isFalse);

      final streamMessages = await ChatService().getMessagesStream(chatId).first;
      expect(streamMessages.length, equals(2));
      expect(streamMessages.last.text,
          equals('Aman jika dikonsumsi sesuai dosis harian ya Pak Budi.'));

      final unreadForDoc = ChatService().getPatientUnreadCountForDoctor(doctorUid);
      expect(unreadForDoc, greaterThanOrEqualTo(1));
      expect(ChatService().totalPatientUnreadCount, greaterThanOrEqualTo(1));
    });

    test('Patient opening conversation updates isRead only for messages to patient and resets unread count', () async {
      await ChatService().sendMessage(
        chatId: chatId,
        text: 'Silakan jadwalkan konsultasi lanjutan jika nyeri bertambah.',
        isFromDoctor: true,
        senderId: doctorUid,
        receiverId: patientUid,
        patientName: mockPatient.name,
        patientId: patientUid,
        doctorId: doctorUid,
      );

      expect(ChatService().getPatientUnreadCountForDoctor(doctorUid), greaterThanOrEqualTo(1));

      await ChatService().markConversationAsReadByPatient(chatId, patientUid);

      expect(ChatService().getPatientUnreadCountForDoctor(doctorUid), equals(0));

      final messages = ChatService().getMessages(chatId);
      final docMsgs = messages.where((m) => m.isFromDoctor);
      for (final m in docMsgs) {
        expect(m.isRead, isTrue);
      }
    });

    testWidgets('DoctorCard displays unread badge when doctor has replied', (tester) async {
      await ChatService().sendMessage(
        chatId: chatId,
        text: 'Pesan balasan dokter 1',
        isFromDoctor: true,
        senderId: doctorUid,
        receiverId: patientUid,
        patientName: mockPatient.name,
        patientId: patientUid,
        doctorId: doctorUid,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DoctorCard(
              doctor: mockDoctor,
              onTap: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Balasan ('), findsOneWidget);

      await ChatService().markConversationAsReadByPatient(chatId, patientUid);
      await tester.pumpAndSettle();

      expect(find.text('Lihat Profil'), findsOneWidget);
    });
  });
}
