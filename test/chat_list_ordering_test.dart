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

    test(
      'Doctor priority sorting: unreplied on top, replied below, sorted by first patient message time in each group',
      () async {
        const patientDUid = 'pat_order_d';
        final chatDocPatD =
            ChatService.formatChatId(doctorId: doctorAUid, patientId: patientDUid);

        // Awal: A (07.00), B (08.00), C (09.00), D (10.00) -> [A, B, C, D]
        await ChatService().sendMessage(
          chatId: chatDocPatA,
          text: 'Halo dok A',
          isFromDoctor: false,
          senderId: patientAUid,
          receiverId: doctorAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 12, 1, 7, 0),
        );
        await ChatService().sendMessage(
          chatId: chatDocPatB,
          text: 'Halo dok B',
          isFromDoctor: false,
          senderId: patientBUid,
          receiverId: doctorAUid,
          patientId: patientBUid,
          patientName: 'Pasien B',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 12, 1, 8, 0),
        );
        await ChatService().sendMessage(
          chatId: chatDocPatC,
          text: 'Halo dok C',
          isFromDoctor: false,
          senderId: patientCUid,
          receiverId: doctorAUid,
          patientId: patientCUid,
          patientName: 'Pasien C',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 12, 1, 9, 0),
        );
        await ChatService().sendMessage(
          chatId: chatDocPatD,
          text: 'Halo dok D',
          isFromDoctor: false,
          senderId: patientDUid,
          receiverId: doctorAUid,
          patientId: patientDUid,
          patientName: 'Pasien D',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 12, 1, 10, 0),
        );
        expect(
          ChatService().conversations.map((c) => c.patientName).toList(),
          equals(['Pasien A', 'Pasien B', 'Pasien C', 'Pasien D']),
        );

        // Kondisi 1: A mengirim pesan lagi sebelum dokter membalas -> tetap [A, B, C, D]
        await ChatService().sendMessage(
          chatId: chatDocPatA,
          text: 'Pesan tambahan A',
          isFromDoctor: false,
          senderId: patientAUid,
          receiverId: doctorAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 12, 1, 10, 5),
        );
        expect(
          ChatService().conversations.map((c) => c.patientName).toList(),
          equals(['Pasien A', 'Pasien B', 'Pasien C', 'Pasien D']),
        );

        // Kondisi 4: Dokter membalas A -> [B, C, D, A]
        await ChatService().sendMessage(
          chatId: chatDocPatA,
          text: 'Balasan dokter untuk A',
          isFromDoctor: true,
          senderId: doctorAUid,
          receiverId: patientAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 12, 1, 10, 10),
        );
        expect(
          ChatService().conversations.map((c) => c.patientName).toList(),
          equals(['Pasien B', 'Pasien C', 'Pasien D', 'Pasien A']),
        );

        // Kondisi 5: Dokter membalas C -> [B, D, A, C]
        await ChatService().sendMessage(
          chatId: chatDocPatC,
          text: 'Balasan dokter untuk C',
          isFromDoctor: true,
          senderId: doctorAUid,
          receiverId: patientCUid,
          patientId: patientCUid,
          patientName: 'Pasien C',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 12, 1, 10, 15),
        );
        expect(
          ChatService().conversations.map((c) => c.patientName).toList(),
          equals(['Pasien B', 'Pasien D', 'Pasien A', 'Pasien C']),
        );

        // Kondisi 6: Dokter membalas B -> belum dibalas [D], sudah dibalas berdasarkan waktu chat pertama [A (07.00), B (08.00), C (09.00)]
        await ChatService().sendMessage(
          chatId: chatDocPatB,
          text: 'Balasan dokter untuk B',
          isFromDoctor: true,
          senderId: doctorAUid,
          receiverId: patientBUid,
          patientId: patientBUid,
          patientName: 'Pasien B',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 12, 1, 10, 20),
        );
        // Kondisi 5 (Point 5): Pasien A mengirim pesan lagi (10.25) setelah sebelumnya dibalas dokter
        // -> doctorWaitingForReply = true, waitingSince = 10.25 -> masuk kembali ke kelompok menunggu di bawah D (10.00)
        await ChatService().sendMessage(
          chatId: chatDocPatA,
          text: 'Dok, saya kirim pesan lagi setelah dibalas',
          isFromDoctor: false,
          senderId: patientAUid,
          receiverId: doctorAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 12, 1, 10, 25),
        );
        expect(
          ChatService().conversations.map((c) => c.patientName).toList(),
          equals(['Pasien D', 'Pasien A', 'Pasien B', 'Pasien C']),
        );

        // Pasien A kirim pesan lagi (10.30) sebelum dokter membalas pesan 10.25 -> waitingSince tetap 10.25 (Point 3)
        await ChatService().sendMessage(
          chatId: chatDocPatA,
          text: 'Pesan tambahan lagi A',
          isFromDoctor: false,
          senderId: patientAUid,
          receiverId: doctorAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 12, 1, 10, 30),
        );
        expect(
          ChatService().conversations.map((c) => c.patientName).toList(),
          equals(['Pasien D', 'Pasien A', 'Pasien B', 'Pasien C']),
        );

        // Dokter membalas D (10.35) -> D pindah ke kelompok bawah, hanya A yang menunggu -> A di paling atas
        await ChatService().sendMessage(
          chatId: chatDocPatD,
          text: 'Balasan dokter untuk D',
          isFromDoctor: true,
          senderId: doctorAUid,
          receiverId: patientDUid,
          patientId: patientDUid,
          patientName: 'Pasien D',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 12, 1, 10, 35),
        );
        expect(
          ChatService().conversations.map((c) => c.patientName).toList(),
          equals(['Pasien A', 'Pasien B', 'Pasien C', 'Pasien D']),
        );
        expect(
          ChatService().activeConversations.map((c) => c.patientName).toList(),
          equals(['Pasien A', 'Pasien B', 'Pasien C', 'Pasien D']),
        );
      },
    );

    test(
      'Doctor sorting ignores updatedAt/unreadCount/lastSeen and applies across Tab All, Active, Complete',
      () {
        final list = [
          ConversationSummary(
            chatId: 'comp_2',
            patientId: 'p_comp_2',
            patientName: 'Selesai 2',
            patientInitial: 'S',
            lastMessage: 'Selesai kedua',
            time: '10:00',
            isOnline: true,
            unreadCount: 0,
            lastSenderRole: 'doctor',
            consultationStatus: 'completed',
            status: 'closed',
            startedAt: DateTime(2026, 12, 1, 9, 30),
            updatedAt: DateTime(2026, 12, 1, 9, 40),
            endedAt: DateTime(2026, 12, 1, 9, 40),
          ),
          ConversationSummary(
            chatId: 'act_2',
            patientId: 'p_act_2',
            patientName: 'Aktif 2',
            patientInitial: 'A',
            lastMessage: 'Pesan lanjutan aktif 2',
            time: '12:00',
            isOnline: true,
            unreadCount: 5,
            lastSenderRole: 'patient',
            consultationStatus: 'active',
            startedAt: DateTime(2026, 12, 1, 8, 30),
            updatedAt: DateTime(2026, 12, 1, 12, 0),
          ),
          ConversationSummary(
            chatId: 'unr_2',
            patientId: 'p_unr_2',
            patientName: 'Belum 2',
            patientInitial: 'B',
            lastMessage: 'Pesan pasien 2',
            time: '08:00',
            isOnline: false,
            unreadCount: 1,
            lastSenderRole: 'patient',
            consultationStatus: 'unread',
            startedAt: DateTime(2026, 12, 1, 8, 0),
            updatedAt: DateTime(2026, 12, 1, 8, 0),
          ),
          ConversationSummary(
            chatId: 'comp_1',
            patientId: 'p_comp_1',
            patientName: 'Selesai 1',
            patientInitial: 'S',
            lastMessage: 'Selesai pertama',
            time: '11:30',
            isOnline: false,
            unreadCount: 0,
            lastSenderRole: 'doctor',
            consultationStatus: 'completed',
            status: 'closed',
            startedAt: DateTime(2026, 12, 1, 6, 30),
            updatedAt: DateTime(2026, 12, 1, 11, 30),
            endedAt: DateTime(2026, 12, 1, 11, 30),
          ),
          ConversationSummary(
            chatId: 'unr_1',
            patientId: 'p_unr_1',
            patientName: 'Belum 1',
            patientInitial: 'B',
            lastMessage: 'Pesan lanjutan pasien 1',
            time: '11:55',
            isOnline: true,
            unreadCount: 9,
            lastSenderRole: 'patient',
            consultationStatus: 'unread',
            startedAt: DateTime(2026, 12, 1, 7, 0),
            updatedAt: DateTime(2026, 12, 1, 11, 55),
          ),
          ConversationSummary(
            chatId: 'act_1',
            patientId: 'p_act_1',
            patientName: 'Aktif 1',
            patientInitial: 'A',
            lastMessage: 'Balasan dokter ke-1',
            time: '09:10',
            isOnline: false,
            unreadCount: 0,
            lastSenderRole: 'doctor',
            consultationStatus: 'active',
            startedAt: DateTime(2026, 12, 1, 7, 30),
            updatedAt: DateTime(2026, 12, 1, 9, 10),
          ),
        ];

        ChatService.sortDoctorConversationsFifoInPlace(list);

        // Kelompok 1 (doctorWaitingForReply == true): Belum 1 (07.00), Belum 2 (08.00), Aktif 2 (menunggu balasan lagi)
        // Kelompok 2 (doctorWaitingForReply == false): Selesai 1 (06.30), Aktif 1 (07.30), Selesai 2 (09.30)
        expect(
          list.map((c) => c.patientName).toList(),
          equals(['Belum 1', 'Belum 2', 'Aktif 2', 'Selesai 1', 'Aktif 1', 'Selesai 2']),
        );
        // Tab Active: Aktif 2 (menunggu balasan dokter) di atas Aktif 1 (sudah dibalas dokter)
        expect(
          list
              .where((c) => c.consultationStatus == 'active')
              .map((c) => c.patientName)
              .toList(),
          equals(['Aktif 2', 'Aktif 1']),
        );
        // Tab Complete: Selesai 1 (06.30), Selesai 2 (09.30)
        expect(
          list
              .where((c) => c.consultationStatus == 'completed')
              .map((c) => c.patientName)
              .toList(),
          equals(['Selesai 1', 'Selesai 2']),
        );
      },
    );

    test(
      'Doctor sorting moves chat back to waiting group even when local messages cache is stale',
      () async {
        // Dokter sebelumnya membalas Pasien A (mengisi _localMessages dengan balasan dokter terakhir)
        await ChatService().sendMessage(
          chatId: chatDocPatA,
          text: 'Halo dok A',
          isFromDoctor: false,
          senderId: patientAUid,
          receiverId: doctorAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 12, 1, 7, 0),
        );
        await ChatService().sendMessage(
          chatId: chatDocPatA,
          text: 'Balasan dokter untuk A',
          isFromDoctor: true,
          senderId: doctorAUid,
          receiverId: patientAUid,
          patientId: patientAUid,
          patientName: 'Pasien A',
          doctorId: doctorAUid,
          sentAt: DateTime(2026, 12, 1, 8, 0),
        );

        // Simulasikan snapshot Firestore datang ketika pasien mengirim pesan baru dari perangkat lain
        // (sementara _localMessages masih berisi pesan dokter sebagai pesan terakhir)
        final snapshotList = [
          ConversationSummary(
            chatId: chatDocPatB,
            patientId: patientBUid,
            patientName: 'Pasien B',
            patientInitial: 'B',
            lastMessage: 'Balasan dokter untuk B',
            time: '09:00',
            isOnline: false,
            lastSenderRole: 'doctor',
            consultationStatus: 'active',
            startedAt: DateTime(2026, 12, 1, 6, 0),
            updatedAt: DateTime(2026, 12, 1, 9, 0),
          ),
          ConversationSummary(
            chatId: chatDocPatA,
            patientId: patientAUid,
            patientName: 'Pasien A',
            patientInitial: 'A',
            lastMessage: 'Pesan baru pasien A dari HP pasien',
            time: '10:00',
            isOnline: true,
            lastSenderRole: 'patient',
            consultationStatus: 'active',
            startedAt: DateTime(2026, 12, 1, 7, 0),
            updatedAt: DateTime(2026, 12, 1, 10, 0),
          ),
        ];

        ChatService.sortDoctorConversationsFifoInPlace(snapshotList);

        // Pasien A harus tetap masuk kelompok waiting (di atas Pasien B yang sudah dibalas)
        expect(
          snapshotList.map((c) => c.patientName).toList(),
          equals(['Pasien A', 'Pasien B']),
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
