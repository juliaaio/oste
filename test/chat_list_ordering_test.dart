import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/features/consultation/doctor_list_page.dart';
import 'package:oste/features/doctor_dashboard/doctor_chat_list_tab.dart';
import 'package:oste/models/doctor_model.dart';
import 'package:oste/models/user_model.dart';
import 'package:oste/services/chat_service.dart';
import 'package:oste/services/doctor_repository.dart';
import 'package:oste/services/patient_presence_service.dart';
import 'package:oste/services/user_service.dart';

void main() {
  group('Chat List Ordering: Doctor FIFO & Patient WhatsApp', () {
    const doctorAUid = 'doc_order_a';
    const doctorBUid = 'doc_order_b';
    const doctorCUid = 'doc_order_c';

    const patientAUid = 'pat_order_a';
    const patientBUid = 'pat_order_b';
    const patientCUid = 'pat_order_c';

    final chatDocPatA =
        ChatService.formatChatId(doctorId: doctorAUid, patientId: patientAUid);
    final chatDocPatB =
        ChatService.formatChatId(doctorId: doctorAUid, patientId: patientBUid);
    final chatDocPatC =
        ChatService.formatChatId(doctorId: doctorAUid, patientId: patientCUid);

    setUp(() {
      ChatService().clearForTesting();
      PatientPresenceService().clearForTesting();
    });

    tearDown(() {
      ChatService().clearForTesting();
      PatientPresenceService().clearForTesting();
      UserService().setCurrentUserForTesting(null);
    });

    testWidgets(
      'Doctor chat list uses FIFO order by patient first message time in session',
      (tester) async {
        UserService().setCurrentUserForTesting(
          const UserModel(
            uid: doctorAUid,
            name: 'dr. Andi Wijaya, Sp.OT',
            email: 'andi@osteocare.com',
            role: 'doctor',
            specialist: 'Sp. Orthopaedi',
          ),
        );

        // Pasien A chat pertama pukul 13.00
        await ChatService().sendMessage(
          chatId: chatDocPatA,
          text: 'Halo dok, saya Pasien A',
          isFromDoctor: false,
          senderId: patientAUid,
          receiverId: doctorAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 11, 30, 13, 0),
        );

        // Pasien B chat pertama pukul 14.00
        await ChatService().sendMessage(
          chatId: chatDocPatB,
          text: 'Halo dok, saya Pasien B',
          isFromDoctor: false,
          senderId: patientBUid,
          receiverId: doctorAUid,
          patientId: patientBUid,
          patientName: 'Pasien B',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 11, 30, 14, 0),
        );

        // Pasien C chat pertama pukul 15.00
        await ChatService().sendMessage(
          chatId: chatDocPatC,
          text: 'Halo dok, saya Pasien C',
          isFromDoctor: false,
          senderId: patientCUid,
          receiverId: doctorAUid,
          patientId: patientCUid,
          patientName: 'Pasien C',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 11, 30, 15, 0),
        );

        // Pasien C mengirim pesan lagi pukul 15.05 -> urutan tidak berubah
        await ChatService().sendMessage(
          chatId: chatDocPatC,
          text: 'Pesan tambahan Pasien C',
          isFromDoctor: false,
          senderId: patientCUid,
          receiverId: doctorAUid,
          patientId: patientCUid,
          patientName: 'Pasien C',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 11, 30, 15, 5),
        );

        // Pasien B mengirim 10 pesan lagi -> tetap di posisi kedua
        for (int i = 0; i < 10; i++) {
          await ChatService().sendMessage(
            chatId: chatDocPatB,
            text: 'Pesan lanjutan B #${i + 1}',
            isFromDoctor: false,
            senderId: patientBUid,
            receiverId: doctorAUid,
            patientId: patientBUid,
            patientName: 'Pasien B',
            doctorId: doctorAUid,
            sentAt: DateTime(2026, 11, 30, 15, 10 + i),
          );
        }

        // Pasien A mengirim pesan lagi -> tetap di posisi pertama
        await ChatService().sendMessage(
          chatId: chatDocPatA,
          text: 'Pesan tambahan Pasien A',
          isFromDoctor: false,
          senderId: patientAUid,
          receiverId: doctorAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 11, 30, 15, 25),
        );

        expect(
          ChatService().conversations.map((c) => c.patientName).toList(),
          equals(['Pasien A', 'Pasien B', 'Pasien C']),
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: DoctorChatListTab()),
          ),
        );
        await tester.pumpAndSettle();

        final yA = tester.getTopLeft(find.text('Pasien A')).dy;
        final yB = tester.getTopLeft(find.text('Pasien B')).dy;
        final yC = tester.getTopLeft(find.text('Pasien C')).dy;
        expect(yA, lessThan(yB));
        expect(yB, lessThan(yC));

        // Dokter membalas Pasien C lalu Pasien A -> tab Active juga tetap FIFO (Pasien A di atas Pasien C)
        await ChatService().sendMessage(
          chatId: chatDocPatC,
          text: 'Baik Pasien C, silakan jelaskan keluhan.',
          isFromDoctor: true,
          senderId: doctorAUid,
          receiverId: patientCUid,
          patientId: patientCUid,
          patientName: 'Pasien C',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 11, 30, 15, 26),
        );
        await ChatService().sendMessage(
          chatId: chatDocPatA,
          text: 'Baik Pasien A, silakan jelaskan keluhan.',
          isFromDoctor: true,
          senderId: doctorAUid,
          receiverId: patientAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 11, 30, 15, 27),
        );

        await tester.tap(find.text('Active'));
        await tester.pumpAndSettle();

        final activeYA = tester.getTopLeft(find.text('Pasien A')).dy;
        final activeYC = tester.getTopLeft(find.text('Pasien C')).dy;
        expect(activeYA, lessThan(activeYC));
      },
    );

    test(
      'Doctor FIFO moves patient to end only when starting a new consultation session after completion',
      () async {
        await ChatService().sendMessage(
          chatId: chatDocPatA,
          text: 'Sesi 1 Pasien A',
          isFromDoctor: false,
          senderId: patientAUid,
          receiverId: doctorAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 11, 30, 13, 0),
        );
        await ChatService().sendMessage(
          chatId: chatDocPatB,
          text: 'Sesi 1 Pasien B',
          isFromDoctor: false,
          senderId: patientBUid,
          receiverId: doctorAUid,
          patientId: patientBUid,
          patientName: 'Pasien B',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 11, 30, 14, 0),
        );
        await ChatService().sendMessage(
          chatId: chatDocPatC,
          text: 'Sesi 1 Pasien C',
          isFromDoctor: false,
          senderId: patientCUid,
          receiverId: doctorAUid,
          patientId: patientCUid,
          patientName: 'Pasien C',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 11, 30, 15, 0),
        );

        // Selesaikan sesi Pasien A
        await ChatService().completeConsultation(chatDocPatA);

        // Pasien A memulai sesi baru pukul 16.00 -> masuk antrian paling belakang
        await ChatService().startNewSession(chatDocPatA);
        await ChatService().sendMessage(
          chatId: chatDocPatA,
          text: 'Sesi baru Pasien A',
          isFromDoctor: false,
          senderId: patientAUid,
          receiverId: doctorAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 11, 30, 16, 0),
        );

        expect(
          ChatService().conversations.map((c) => c.patientName).toList(),
          equals(['Pasien B', 'Pasien C', 'Pasien A']),
        );
      },
    );

    test(
      'Doctor FIFO preserves arrival order when multiple patients message in the same millisecond',
      () async {
        final sameInstant = DateTime(2026, 11, 30, 13, 0, 0);
        await ChatService().sendMessage(
          chatId: chatDocPatA,
          text: 'Pertama',
          isFromDoctor: false,
          senderId: patientAUid,
          receiverId: doctorAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          sentAt: sameInstant,
        );
        await ChatService().sendMessage(
          chatId: chatDocPatB,
          text: 'Kedua',
          isFromDoctor: false,
          senderId: patientBUid,
          receiverId: doctorAUid,
          patientId: patientBUid,
          patientName: 'Pasien B',
          doctorId: doctorAUid,
          sentAt: sameInstant,
        );
        await ChatService().sendMessage(
          chatId: chatDocPatC,
          text: 'Ketiga',
          isFromDoctor: false,
          senderId: patientCUid,
          receiverId: doctorAUid,
          patientId: patientCUid,
          patientName: 'Pasien C',
          doctorId: doctorAUid,
          sentAt: sameInstant,
        );

        expect(
          ChatService().conversations.map((c) => c.patientName).toList(),
          equals(['Pasien A', 'Pasien B', 'Pasien C']),
        );
      },
    );

    testWidgets(
      'Patient chat list keeps WhatsApp latest-message sorting when doctors reply',
      (tester) async {
        final repo = DoctorRepository();
        await repo.addDoctor(
          const DoctorModel(
            uid: doctorCUid,
            id: doctorCUid,
            name: 'dr. Dokter C',
            email: 'c@osteocare.com',
            specialist: 'Sp. Orthopaedi',
            isActive: true,
          ),
        );
        await repo.addDoctor(
          const DoctorModel(
            uid: doctorBUid,
            id: doctorBUid,
            name: 'dr. Dokter B',
            email: 'b@osteocare.com',
            specialist: 'Sp. Orthopaedi',
            isActive: true,
          ),
        );
        await repo.addDoctor(
          const DoctorModel(
            uid: doctorAUid,
            id: doctorAUid,
            name: 'dr. Dokter A',
            email: 'a@osteocare.com',
            specialist: 'Sp. Orthopaedi',
            isActive: true,
          ),
        );

        UserService().setCurrentUserForTesting(
          const UserModel(
            uid: patientAUid,
            name: 'Pasien A',
            email: 'pasien_a@gmail.com',
            role: 'patient',
          ),
        );

        final chatWithDocA = ChatService.formatChatId(
          doctorId: doctorAUid,
          patientId: patientAUid,
        );
        final chatWithDocB = ChatService.formatChatId(
          doctorId: doctorBUid,
          patientId: patientAUid,
        );

        // Dokter A membalas pukul 13.00
        await ChatService().sendMessage(
          chatId: chatWithDocA,
          text: 'Halo, ini balasan Dokter A',
          isFromDoctor: true,
          senderId: doctorAUid,
          receiverId: patientAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          doctorName: 'dr. Dokter A',
          sentAt: DateTime(2026, 11, 30, 13, 0),
        );

        // Dokter B membalas pukul 14.00
        await ChatService().sendMessage(
          chatId: chatWithDocB,
          text: 'Halo, ini balasan Dokter B',
          isFromDoctor: true,
          senderId: doctorBUid,
          receiverId: patientAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorBUid,
          doctorName: 'dr. Dokter B',
          sentAt: DateTime(2026, 11, 30, 14, 0),
        );

        expect(
          ChatService().patientConversations.map((c) => c.doctorName).toList(),
          equals(['dr. Dokter B', 'dr. Dokter A']),
        );

        await tester.pumpWidget(
          const MaterialApp(
            home: DoctorListPage(),
          ),
        );
        await tester.pumpAndSettle();

        final docBY = tester.getTopLeft(find.text('dr. Dokter B')).dy;
        final docAY = tester.getTopLeft(find.text('dr. Dokter A')).dy;
        final docCY = tester.getTopLeft(find.text('dr. Dokter C')).dy;
        expect(docBY, lessThan(docAY));
        expect(docAY, lessThan(docCY));

        // Dokter A membalas lagi pukul 14.30 -> otomatis naik ke urutan 1
        await ChatService().sendMessage(
          chatId: chatWithDocA,
          text: 'Balasan terbaru Dokter A',
          isFromDoctor: true,
          senderId: doctorAUid,
          receiverId: patientAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          doctorName: 'dr. Dokter A',
          sentAt: DateTime(2026, 11, 30, 14, 30),
        );
        await tester.pumpAndSettle();

        final updatedDocAY = tester.getTopLeft(find.text('dr. Dokter A')).dy;
        final updatedDocBY = tester.getTopLeft(find.text('dr. Dokter B')).dy;
        expect(updatedDocAY, lessThan(updatedDocBY));

        await repo.deleteDoctor(doctorAUid);
        await repo.deleteDoctor(doctorBUid);
        await repo.deleteDoctor(doctorCUid);
      },
    );
  });
}
