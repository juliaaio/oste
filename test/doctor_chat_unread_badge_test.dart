import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/features/consultation/chat_page.dart';
import 'package:oste/features/doctor_dashboard/doctor_chat_list_tab.dart';
import 'package:oste/models/user_model.dart';
import 'package:oste/services/chat_service.dart';
import 'package:oste/services/patient_presence_service.dart';
import 'package:oste/services/user_service.dart';

void main() {
  group('DoctorChatListTab WhatsApp-style Unread Badge Tests', () {
    const doctorUid = 'doc_uid_badge_1';
    const patient1Id = 'pat_uid_badge_1';
    const patient2Id = 'pat_uid_badge_2';
    final chat1Id = ChatService.formatChatId(
      doctorId: doctorUid,
      patientId: patient1Id,
    );
    final chat2Id = ChatService.formatChatId(
      doctorId: doctorUid,
      patientId: patient2Id,
    );

    Finder findGreenUnreadBadge(String countText) {
      return find.byWidgetPredicate((widget) {
        if (widget is! Container) return false;
        final decoration = widget.decoration;
        if (decoration is! BoxDecoration) return false;
        if (decoration.color != const Color(0xFF16A34A)) return false;
        final child = widget.child;
        if (child is! Center) return false;
        final innerText = child.child;
        return innerText is Text && innerText.data == countText;
      });
    }

    setUp(() {
      ChatService().clearForTesting();
      PatientPresenceService().clearForTesting();
      UserService().setCurrentUserForTesting(
        const UserModel(
          uid: doctorUid,
          name: 'dr. Intan Permata, Sp.OT',
          email: 'intan@osteocare.com',
          role: 'doctor',
          specialist: 'Dokter Spesialis Orthopedi',
        ),
      );
    });

    tearDown(() {
      ChatService().clearForTesting();
      PatientPresenceService().clearForTesting();
      UserService().setCurrentUserForTesting(null);
    });

    testWidgets(
      'Shows green circular badge with count when patient sends unread messages and hides it when count is 0',
      (tester) async {
        // Pasien 1 mengirim 2 pesan baru yang belum dibuka dokter
        await ChatService().sendMessage(
          chatId: chat1Id,
          text: 'Halo dok, saya ingin konsultasi',
          isFromDoctor: false,
          senderId: patient1Id,
          receiverId: doctorUid,
          patientId: patient1Id,
          patientName: 'Nana Kusuma',
          doctorId: doctorUid,
          doctorName: 'dr. Intan Permata, Sp.OT',
        );
        await ChatService().sendMessage(
          chatId: chat1Id,
          text: 'Apakah jadwal hari ini tersedia?',
          isFromDoctor: false,
          senderId: patient1Id,
          receiverId: doctorUid,
          patientId: patient1Id,
          patientName: 'Nana Kusuma',
          doctorId: doctorUid,
          doctorName: 'dr. Intan Permata, Sp.OT',
        );

        // Pasien 2 mengirim pesan lalu dibalas dokter (tidak ada pesan belum dibaca)
        await ChatService().sendMessage(
          chatId: chat2Id,
          text: 'Selamat pagi dok',
          isFromDoctor: false,
          senderId: patient2Id,
          receiverId: doctorUid,
          patientId: patient2Id,
          patientName: 'Budi Santoso',
          doctorId: doctorUid,
          doctorName: 'dr. Intan Permata, Sp.OT',
        );
        await ChatService().sendMessage(
          chatId: chat2Id,
          text: 'Pagi Pak Budi, ada yang bisa dibantu?',
          isFromDoctor: true,
          senderId: doctorUid,
          receiverId: patient2Id,
          patientId: patient2Id,
          patientName: 'Budi Santoso',
          doctorId: doctorUid,
          doctorName: 'dr. Intan Permata, Sp.OT',
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: DoctorChatListTab(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Nana Kusuma'), findsOneWidget);
        expect(find.text('Budi Santoso'), findsOneWidget);

        // Badge hijau '2' muncul tepat 1 kali (untuk Nana), tidak muncul untuk Budi
        final badgeTwoFinder = findGreenUnreadBadge('2');
        expect(badgeTwoFinder, findsOneWidget);

        final badgeContainer = tester.widget<Container>(badgeTwoFinder);
        final decoration = badgeContainer.decoration as BoxDecoration;
        expect(decoration.color, equals(const Color(0xFF16A34A)));
        expect(decoration.shape, equals(BoxShape.circle));

        final badgeText = tester.widget<Text>(
          find.descendant(of: badgeTwoFinder, matching: find.byType(Text)),
        );
        expect(badgeText.style?.color, equals(Colors.white));
      },
    );

    testWidgets(
      'Badge disappears after doctor opens chat room and reappears when patient sends new messages',
      (tester) async {
        // Pasien 1 mengirim 1 pesan baru
        await ChatService().sendMessage(
          chatId: chat1Id,
          text: 'Dokter, tulang belakang saya nyeri',
          isFromDoctor: false,
          senderId: patient1Id,
          receiverId: doctorUid,
          patientId: patient1Id,
          patientName: 'Nana Kusuma',
          doctorId: doctorUid,
          doctorName: 'dr. Intan Permata, Sp.OT',
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: DoctorChatListTab(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Badge hijau '1' tampil di daftar chat
        expect(findGreenUnreadBadge('1'), findsOneWidget);

        // Dokter membuka room chat Nana
        await tester.tap(find.text('Nana Kusuma'));
        await tester.pumpAndSettle();

        // Memastikan berada di dalam halaman percakapan dan tidak ada badge hijau di ChatPage
        expect(find.byType(ChatPage), findsOneWidget);
        expect(findGreenUnreadBadge('1'), findsNothing);

        // Kembali ke daftar Chat Pasien
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();

        // Badge harus otomatis hilang setelah dokter membuka room chat
        expect(find.byType(DoctorChatListTab), findsOneWidget);
        expect(findGreenUnreadBadge('1'), findsNothing);

        // Pasien mengirim 2 pesan baru lagi setelah room dibuka
        await ChatService().sendMessage(
          chatId: chat1Id,
          text: 'Dok, saya tambahkan keluhan ya',
          isFromDoctor: false,
          senderId: patient1Id,
          receiverId: doctorUid,
          patientId: patient1Id,
          patientName: 'Nana Kusuma',
          doctorId: doctorUid,
          doctorName: 'dr. Intan Permata, Sp.OT',
        );
        await ChatService().sendMessage(
          chatId: chat1Id,
          text: 'Nyeri muncul saat membungkuk',
          isFromDoctor: false,
          senderId: patient1Id,
          receiverId: doctorUid,
          patientId: patient1Id,
          patientName: 'Nana Kusuma',
          doctorId: doctorUid,
          doctorName: 'dr. Intan Permata, Sp.OT',
        );

        // Simulasikan rebuild tab (seperti snapshot stream Firestore masuk)
        await tester.tap(find.text('Active'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('All'));
        await tester.pumpAndSettle();

        // Badge hijau muncul kembali dengan jumlah yang sesuai ('2')
        expect(findGreenUnreadBadge('2'), findsOneWidget);
      },
    );

    testWidgets(
      'Displays multi-digit count and 99+ cap cleanly without overflow',
      (tester) async {
        for (int i = 0; i < 105; i++) {
          await ChatService().sendMessage(
            chatId: chat1Id,
            text: 'Pesan ke-${i + 1}',
            isFromDoctor: false,
            senderId: patient1Id,
            receiverId: doctorUid,
            patientId: patient1Id,
            patientName: 'Nana Kusuma',
            doctorId: doctorUid,
            doctorName: 'dr. Intan Permata, Sp.OT',
          );
        }

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: DoctorChatListTab(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(findGreenUnreadBadge('99+'), findsOneWidget);
      },
    );
  });
}
