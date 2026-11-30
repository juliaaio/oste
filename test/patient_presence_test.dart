import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/features/consultation/chat_page.dart';
import 'package:oste/features/doctor_dashboard/doctor_chat_list_tab.dart';
import 'package:oste/models/doctor_model.dart';
import 'package:oste/models/user_model.dart';
import 'package:oste/services/chat_service.dart';
import 'package:oste/services/doctor_presence_service.dart';
import 'package:oste/services/patient_presence_service.dart';
import 'package:oste/services/user_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PatientPresenceService Unit Tests', () {
    const patientUid = 'patient_test_123';

    setUp(() {
      PatientPresenceService().clearForTesting();
    });

    tearDown(() {
      PatientPresenceService().clearForTesting();
    });

    test('PatientPresenceService is a singleton', () {
      final s1 = PatientPresenceService();
      final s2 = PatientPresenceService();
      expect(identical(s1, s2), isTrue);
    });

    test('isOnline returns fallback if patient not in cache', () {
      expect(PatientPresenceService().isOnline('unknown_patient', fallback: true), isTrue);
      expect(PatientPresenceService().isOnline('unknown_patient', fallback: false), isFalse);
    });

    test('Setting status updates isOnline and triggers notification', () {
      bool notified = false;
      PatientPresenceService().addListener(() {
        notified = true;
      });

      PatientPresenceService().setMockStatus(patientUid, true);
      expect(PatientPresenceService().isOnline(patientUid), isTrue);
      expect(notified, isTrue);

      notified = false;
      PatientPresenceService().setMockStatus(patientUid, false);
      expect(PatientPresenceService().isOnline(patientUid), isFalse);
      expect(notified, isTrue);
    });
  });

  group('DoctorChatListTab & ChatPage Real-time Presence Tests', () {
    const doctorUid = 'firebase_uid_doc_intan_001';
    const patientId = 'firebase_uid_patient_siti_001';
    const patientName = 'Siti Rahmawati';
    const doctor = DoctorModel(
      uid: doctorUid,
      id: doctorUid,
      name: 'dr. Intan Permata, Sp.OT',
      email: 'intan@osteocare.com',
      specialist: 'Dokter Spesialis Orthopedi',
      isActive: true,
    );

    setUp(() {
      ChatService().clearForTesting();
      PatientPresenceService().clearForTesting();
      DoctorPresenceService().setOnline(doctor.uid);
      UserService().setCurrentUserForTesting(
        const UserModel(
          uid: doctorUid,
          name: 'dr. Intan Permata, Sp.OT',
          email: 'intan@osteocare.com',
          role: 'doctor',
        ),
      );
    });

    tearDown(() {
      ChatService().clearForTesting();
      PatientPresenceService().clearForTesting();
      UserService().setCurrentUserForTesting(null);
    });

    testWidgets(
        'DoctorChatListTab updates badge and indicator from Offline to Online when patient comes online',
        (tester) async {
      await ChatService().sendMessage(
        chatId: ChatService.formatChatId(doctorId: doctorUid, patientId: patientId),
        text: 'Halo dokter',
        isFromDoctor: false,
        senderId: patientId,
        receiverId: doctorUid,
        patientId: patientId,
        patientName: patientName,
        doctorId: doctorUid,
        doctorName: doctor.name,
      );

      // Pasien awalnya offline
      PatientPresenceService().setMockStatus(
        patientId,
        false,
        lastSeen: DateTime.now(),
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: DoctorChatListTab(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chat Pasien'), findsOneWidget);
      expect(find.text(patientName), findsOneWidget);
      expect(find.text('Offline'), findsNothing);
      expect(find.textContaining('Terakhir dilihat'), findsOneWidget);

      // Pasien sekarang online di aplikasi
      PatientPresenceService().setMockStatus(patientId, true);
      await tester.pumpAndSettle();

      // Badge teks Online harus ada dan tepat di bawah nama
      expect(find.text('Online'), findsWidgets);
    });

    testWidgets(
        'ChatPage in Doctor POV reacts dynamically when patient goes from Online to Last Seen without showing Offline',
        (tester) async {
      // Pasien awalnya online
      PatientPresenceService().setMockStatus(patientId, true);

      await tester.pumpWidget(
        MaterialApp(
          home: ChatPage(
            doctor: doctor,
            chatId: 'chat_${doctorUid}_$patientId',
            patientId: patientId,
            patientName: patientName,
            patientInitial: 'S',
            isDoctorPOV: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(patientName), findsOneWidget);
      expect(find.text('Online'), findsOneWidget);

      // Pasien menutup aplikasi / keluar (set offline)
      final offlineTime = DateTime.now();
      PatientPresenceService().setMockStatus(
        patientId,
        false,
        lastSeen: offlineTime,
      );
      await tester.pumpAndSettle();

      // Status langsung berganti menjadi Terakhir dilihat tanpa teks Offline
      expect(find.text('Offline'), findsNothing);
      expect(find.text('Online'), findsNothing);
      expect(
        find.text(PatientPresenceService().formatLastSeenText(patientId)),
        findsOneWidget,
      );
    });
  });
}

