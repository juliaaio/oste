import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/features/consultation/chat_page.dart';
import 'package:oste/features/consultation/consultation_summary_page.dart';
import 'package:oste/models/consultation_history_model.dart';
import 'package:oste/models/doctor_model.dart';
import 'package:oste/models/user_model.dart';
import 'package:oste/services/chat_service.dart';
import 'package:oste/services/user_service.dart';

void main() {
  const doctorUid = 'firebase_uid_doc_soap_001';
  const patientUid = 'firebase_uid_pat_soap_001';

  const mockDoctor = DoctorModel(
    uid: doctorUid,
    id: doctorUid,
    name: 'dr. Andi Wijaya, Sp.OT',
    email: 'andi@osteocare.com',
    specialist: 'Sp. Orthopaedi & Traumatologi',
    isActive: true,
  );

  const mockDoctorUser = UserModel(
    uid: doctorUid,
    name: 'dr. Andi Wijaya, Sp.OT',
    email: 'andi@osteocare.com',
    role: 'doctor',
  );

  group('ConsultationSummary & SoapNote Model Tests', () {
    test('SoapNote validates all 4 required fields', () {
      const incomplete = SoapNote(
        subjective: 'Nyeri lutut',
        objective: '',
        assessment: 'Osteoarthritis ringan',
        plan: 'Edukasi & fisioterapi',
      );
      expect(incomplete.isValid, isFalse);

      const complete = SoapNote(
        subjective: 'Nyeri lutut',
        objective: 'Pembengkakan ringan di lutut kanan',
        assessment: 'Osteoarthritis ringan',
        plan: 'Edukasi latihan ringan dan kontrol 2 minggu',
      );
      expect(complete.isValid, isTrue);

      final parsed = SoapNote.fromMap(complete.toMap());
      expect(parsed.subjective, equals(complete.subjective));
      expect(parsed.objective, equals(complete.objective));
      expect(parsed.assessment, equals(complete.assessment));
      expect(parsed.plan, equals(complete.plan));
    });

    test('ConsultationSummary serializes and parses all fields including SOAP', () {
      final start = DateTime(2026, 11, 30, 10, 0);
      final end = DateTime(2026, 11, 30, 10, 25);
      const soap = SoapNote(
        subjective: 'Nyeri pinggang 3 hari',
        objective: 'Nyeri tekan paravertebral lumbal',
        assessment: 'Low Back Pain mekanik',
        plan: 'Kompres hangat, peregangan ringan, paracetamol bila nyeri',
      );

      final summary = ConsultationSummary(
        consultationId: 'session_123',
        doctorId: doctorUid,
        patientId: patientUid,
        createdAt: start,
        completedAt: end,
        status: 'Completed',
        soap: soap,
        chatId: 'chat_${doctorUid}_$patientUid',
        patientName: 'Budi Hartono',
      );

      expect(summary.durationLabel, equals('25 menit'));

      final map = summary.toFirestore();
      expect(map['consultationId'], equals('session_123'));
      expect(map['doctorId'], equals(doctorUid));
      expect(map['patientId'], equals(patientUid));
      expect(map['status'], equals('Completed'));
      expect(map['chatId'], equals('chat_${doctorUid}_$patientUid'));
      expect(map['soap'], isA<Map<String, dynamic>>());

      final restored = ConsultationSummary.fromMap('session_123', map);
      expect(restored.consultationId, equals('session_123'));
      expect(restored.soap.subjective, equals(soap.subjective));
      expect(restored.soap.objective, equals(soap.objective));
      expect(restored.soap.assessment, equals(soap.assessment));
      expect(restored.soap.plan, equals(soap.plan));
    });
  });

  group('Doctor SOAP Flow & Detail Widget Tests', () {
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
      'Doctor taps Selesaikan Konsultasi -> confirms Lanjutkan -> fills SOAP -> saves -> chat becomes Read Only',
      (tester) async {
        UserService().setCurrentUserForTesting(mockDoctorUser);

        // Pasien mengirim pesan pertama lalu dokter membalas agar status aktif
        await ChatService().sendMessage(
          chatId: chatId,
          text: 'Dok, lutut saya nyeri sejak 3 hari.',
          isFromDoctor: false,
          senderId: patientUid,
          receiverId: doctorUid,
          patientId: patientUid,
          patientName: 'Budi Hartono',
          doctorId: doctorUid,
          doctorName: mockDoctor.name,
        );
        await ChatService().sendMessage(
          chatId: chatId,
          text: 'Apakah ada bengkak?',
          isFromDoctor: true,
          senderId: doctorUid,
          receiverId: patientUid,
          patientId: patientUid,
          patientName: 'Budi Hartono',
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
              isDoctorPOV: true,
              initialStatus: 'active',
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Tekan tombol "Selesaikan Konsultasi"
        expect(find.text('Selesaikan Konsultasi'), findsOneWidget);
        await tester.tap(find.text('Selesaikan Konsultasi'));
        await tester.pumpAndSettle();

        // 2. Dialog konfirmasi muncul dengan "Apakah konsultasi telah selesai?"
        expect(find.text('Apakah konsultasi telah selesai?'), findsOneWidget);
        expect(find.text('Batal'), findsOneWidget);
        expect(find.text('Lanjutkan'), findsOneWidget);

        // 3. Pilih Lanjutkan -> Form SOAP tampil
        await tester.tap(find.text('Lanjutkan'));
        await tester.pumpAndSettle();

        expect(find.text('Ringkasan Konsultasi (SOAP)'), findsOneWidget);
        expect(find.text('Subjective (S)'), findsOneWidget);
        expect(find.text('Objective (O)'), findsOneWidget);
        expect(find.text('Assessment (A)'), findsOneWidget);
        expect(find.text('Plan (P)'), findsOneWidget);

        // 4. Validasi wajib diisi: tekan Simpan saat kosong
        await tester.tap(find.text('Simpan Ringkasan Konsultasi'));
        await tester.pumpAndSettle();
        expect(find.text('Subjective (S) wajib diisi'), findsOneWidget);

        // 5. Isi seluruh field SOAP
        final fields = find.byType(TextFormField);
        await tester.enterText(fields.at(0), 'Nyeri lutut kanan 3 hari');
        await tester.enterText(fields.at(1), 'Tampak sedikit bengkak ringan');
        await tester.enterText(fields.at(2), 'Suspek Osteoarthritis awal');
        await tester.enterText(fields.at(3), 'Kompres dingin, hindari beban berat');

        await tester.tap(find.text('Simpan Ringkasan Konsultasi'));
        await tester.pumpAndSettle();

        // 6. Setelah disimpan: status completed, banner tampil, input chat nonaktif
        expect(find.text('Konsultasi telah selesai'), findsWidgets);
        final chatInput = tester.widget<TextField>(find.byType(TextField).last);
        expect(chatInput.enabled, isFalse);
      },
    );

    testWidgets(
      'ConsultationSummaryPage displays SOAP details and Lihat Riwayat Chat opens read-only ChatPage',
      (tester) async {
        final start = DateTime(2026, 11, 30, 9, 0);
        final end = DateTime(2026, 11, 30, 9, 20);
        const soap = SoapNote(
          subjective: 'Nyeri pergelangan tangan',
          objective: 'Rentang gerak sedikit terbatas',
          assessment: 'Tendinitis ringan',
          plan: 'Istirahatkan sendi dan kompres hangat',
        );

        final consultation = ConsultationHistory(
          id: 'session_soap_detail',
          sessionId: 'session_soap_detail',
          chatId: chatId,
          doctor: mockDoctor,
          patientId: patientUid,
          patientName: 'Budi Hartono',
          createdAt: start,
          completedAt: end,
          soap: soap,
          diagnosis: soap.assessment,
          summary: soap.subjective,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ConsultationSummaryPage(
              consultation: consultation,
              isDoctorPOV: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Budi Hartono'), findsOneWidget);
        expect(find.text('Durasi: 20 menit'), findsOneWidget);
        expect(find.text('Subjective (S)'), findsOneWidget);
        expect(
          find.text(
            'Keterangan yang Anda sampaikan kepada dokter, seperti keluhan, gejala yang dirasakan, atau riwayat kesehatan.',
          ),
          findsOneWidget,
        );
        expect(find.text('Objective (O)'), findsOneWidget);
        expect(
          find.text(
            'Hasil pemeriksaan dokter atau data medis yang diperoleh saat konsultasi, seperti hasil pemeriksaan fisik atau pengukuran.',
          ),
          findsOneWidget,
        );
        expect(find.text('Assessment (A)'), findsOneWidget);
        expect(
          find.text(
            'Kesimpulan dokter mengenai kondisi atau kemungkinan diagnosis berdasarkan keluhan dan hasil pemeriksaan.',
          ),
          findsOneWidget,
        );
        expect(find.text('Plan (P)'), findsOneWidget);
        expect(
          find.text(
            'Rencana penanganan yang diberikan dokter, seperti obat, pemeriksaan lanjutan, perubahan gaya hidup, atau jadwal kontrol berikutnya.',
          ),
          findsOneWidget,
        );
        expect(find.text('Lihat Riwayat Chat'), findsOneWidget);

        await tester.tap(find.text('Lihat Riwayat Chat'));
        await tester.pumpAndSettle();

        // ChatPage terbuka dalam mode Read Only
        expect(find.text('Konsultasi telah selesai'), findsOneWidget);
        final chatInput = tester.widget<TextField>(find.byType(TextField));
        expect(chatInput.enabled, isFalse);
      },
    );

    testWidgets(
      'ConsultationSummaryPage (Patient POV) displays patient-friendly descriptions under each SOAP title',
      (tester) async {
        final start = DateTime(2026, 11, 30, 9, 0);
        final end = DateTime(2026, 11, 30, 9, 20);
        const soap = SoapNote(
          subjective: 'Nyeri pergelangan tangan',
          objective: 'Rentang gerak sedikit terbatas',
          assessment: 'Tendinitis ringan',
          plan: 'Istirahatkan sendi dan kompres hangat',
        );

        final consultation = ConsultationHistory(
          id: 'session_soap_patient_detail',
          sessionId: 'session_soap_patient_detail',
          chatId: '',
          doctor: mockDoctor,
          patientId: patientUid,
          patientName: 'Budi Hartono',
          createdAt: start,
          completedAt: end,
          soap: soap,
          diagnosis: soap.assessment,
          summary: soap.subjective,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: ConsultationSummaryPage(
              consultation: consultation,
              isDoctorPOV: false,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Subjective (S)'), findsOneWidget);
        expect(
          find.text(
            'Keterangan yang Anda sampaikan kepada dokter, seperti keluhan, gejala yang dirasakan, atau riwayat kesehatan.',
          ),
          findsOneWidget,
        );
        expect(find.text('Nyeri pergelangan tangan'), findsOneWidget);

        expect(find.text('Objective (O)'), findsOneWidget);
        expect(
          find.text(
            'Hasil pemeriksaan dokter atau data medis yang diperoleh saat konsultasi, seperti hasil pemeriksaan fisik atau pengukuran.',
          ),
          findsOneWidget,
        );
        expect(find.text('Rentang gerak sedikit terbatas'), findsOneWidget);

        expect(find.text('Assessment (A)'), findsOneWidget);
        expect(
          find.text(
            'Kesimpulan dokter mengenai kondisi atau kemungkinan diagnosis berdasarkan keluhan dan hasil pemeriksaan.',
          ),
          findsOneWidget,
        );
        expect(find.text('Tendinitis ringan'), findsOneWidget);

        expect(find.text('Plan (P)'), findsOneWidget);
        expect(
          find.text(
            'Rencana penanganan yang diberikan dokter, seperti obat, pemeriksaan lanjutan, perubahan gaya hidup, atau jadwal kontrol berikutnya.',
          ),
          findsOneWidget,
        );
        expect(find.text('Istirahatkan sendi dan kompres hangat'), findsOneWidget);

        // Pastikan tiap 4 bagian SOAP memisahkan card Butter Yellow (#FFF4CC)
        // dengan card putih catatan dokter (radius 14)
        final butterYellowCards = find.byWidgetPredicate((widget) {
          if (widget is Container && widget.decoration is BoxDecoration) {
            final deco = widget.decoration as BoxDecoration;
            return deco.color == const Color(0xFFFFF4CC) &&
                deco.borderRadius == BorderRadius.circular(16);
          }
          return false;
        });
        expect(butterYellowCards, findsNWidgets(4));

        final doctorContentCards = find.byWidgetPredicate((widget) {
          if (widget is Container && widget.decoration is BoxDecoration) {
            final deco = widget.decoration as BoxDecoration;
            return deco.color == Colors.white &&
                deco.borderRadius == BorderRadius.circular(14);
          }
          return false;
        });
        expect(doctorContentCards, findsNWidgets(4));
      },
    );
  });
}
