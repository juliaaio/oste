import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/features/doctor_dashboard/doctor_history_tab.dart';
import 'package:oste/features/history/models/history_model.dart';
import 'package:oste/models/consultation_history_model.dart';
import 'package:oste/models/user_model.dart';
import 'package:oste/services/consultation_history_service.dart';
import 'package:oste/services/user_service.dart';

void main() {
  group('Doctor Patient History & Filtering Logic', () {
    final now = DateTime(2026, 11, 30, 12, 0);

    final sampleConsultations = <ConsultationHistory>[
      ConsultationHistory(
        id: 'c1',
        doctorId: 'doc_1',
        patientId: 'pat_a',
        patientName: 'Andi Wijaya',
        consultationStatus: 'completed',
        completedAt: now.subtract(const Duration(days: 1)),
      ),
      ConsultationHistory(
        id: 'c2',
        doctorId: 'doc_1',
        patientId: 'pat_a',
        patientName: 'Andi Wijaya',
        consultationStatus: 'completed',
        completedAt: now,
      ),
      ConsultationHistory(
        id: 'c3',
        doctorId: 'doc_1',
        patientId: 'pat_b',
        patientName: 'Budi Santoso',
        consultationStatus: 'active',
        createdAt: now,
      ),
      ConsultationHistory(
        id: 'c4',
        doctorId: 'doc_2',
        patientId: 'pat_c',
        patientName: 'Citra Lestari',
        consultationStatus: 'completed',
        completedAt: now,
      ),
      ConsultationHistory(
        id: 'c5',
        doctorId: 'doc_1_legacy',
        patientId: 'pat_d',
        patientName: 'Dewi Kartika',
        consultationStatus: 'completed',
        completedAt: now.subtract(const Duration(hours: 3)),
      ),
    ];

    test('extractDoctorPatientIds returns unique patientIds only for completed consultations of current doctor', () {
      final patientIds = ConsultationHistoryService.extractDoctorPatientIds(
        consultations: sampleConsultations,
        doctorIds: {'doc_1', 'doc_1_legacy'},
      );

      expect(patientIds, equals({'pat_a', 'pat_d'}));
      expect(patientIds.contains('pat_b'), isFalse); // active only
      expect(patientIds.contains('pat_c'), isFalse); // other doctor
    });

    test('extractDoctorPatientIds returns empty when doctorIds is empty', () {
      final patientIds = ConsultationHistoryService.extractDoctorPatientIds(
        consultations: sampleConsultations,
        doctorIds: const {},
      );

      expect(patientIds, isEmpty);
    });

    test('filterCompletedConsultationsForDoctor scopes by doctorId and optional patientId without mixing doctors', () {
      final allDoc1 =
          ConsultationHistoryService.filterCompletedConsultationsForDoctor(
        consultations: sampleConsultations,
        doctorIds: {'doc_1'},
      );
      expect(allDoc1.map((c) => c.id).toList(), equals(['c2', 'c1']));

      final onlyPatA =
          ConsultationHistoryService.filterCompletedConsultationsForDoctor(
        consultations: sampleConsultations,
        doctorIds: {'doc_1'},
        patientId: 'pat_a',
      );
      expect(onlyPatA.map((c) => c.id).toList(), equals(['c2', 'c1']));

      final patCForDoc1 =
          ConsultationHistoryService.filterCompletedConsultationsForDoctor(
        consultations: sampleConsultations,
        doctorIds: {'doc_1'},
        patientId: 'pat_c',
      );
      expect(patCForDoc1, isEmpty);
    });

    test('filterScreeningsForDoctor only shows screenings of patients who completed >= 1 consultation with doctor', () {
      final screenings = <HistoryModel>[
        HistoryModel.fromScreening(
          id: 's1',
          tanggal: now.subtract(const Duration(days: 2)),
          waktu: '09:00',
          probabilitas: 25,
          status: 'Risiko Rendah',
          isPositive: false,
          patientId: 'pat_a',
          patientName: 'Andi Wijaya',
        ),
        HistoryModel.fromScreening(
          id: 's2',
          tanggal: now,
          waktu: '10:00',
          probabilitas: 70,
          status: 'Risiko Tinggi',
          isPositive: true,
          patientId: 'pat_a',
          patientName: 'Andi Wijaya',
        ),
        HistoryModel.fromScreening(
          id: 's3',
          tanggal: now,
          waktu: '11:00',
          probabilitas: 40,
          status: 'Risiko Sedang',
          isPositive: false,
          patientId: 'pat_b', // active consultation only, never completed
          patientName: 'Budi Santoso',
        ),
        HistoryModel.fromScreening(
          id: 's4',
          tanggal: now,
          waktu: '12:00',
          probabilitas: 80,
          status: 'Risiko Tinggi',
          isPositive: true,
          patientId: 'pat_c', // consulted with doc_2, not doc_1
          patientName: 'Citra Lestari',
        ),
      ];

      final allowedPatientIds =
          ConsultationHistoryService.extractDoctorPatientIds(
        consultations: sampleConsultations,
        doctorIds: {'doc_1'},
      );

      final visibleScreenings =
          ConsultationHistoryService.filterScreeningsForDoctor(
        screenings: screenings,
        allowedPatientIds: allowedPatientIds,
      );

      expect(visibleScreenings.map((s) => s.id).toList(), equals(['s2', 's1']));
    });

    test('filterByPatientNameSearch only searches within doctor-scoped items consistently', () {
      final allowedPatientIds =
          ConsultationHistoryService.extractDoctorPatientIds(
        consultations: sampleConsultations,
        doctorIds: {'doc_1', 'doc_1_legacy'},
      );
      final doctorConsultations =
          ConsultationHistoryService.filterCompletedConsultationsForDoctor(
        consultations: sampleConsultations,
        doctorIds: {'doc_1', 'doc_1_legacy'},
      );
      expect(allowedPatientIds, equals({'pat_a', 'pat_d'}));

      // Searching for a patient of another doctor returns empty
      final searchOtherDoctorPatient =
          ConsultationHistoryService.filterByPatientNameSearch<ConsultationHistory>(
        items: doctorConsultations,
        query: 'Citra',
        resolvePatientName: (c) => c.patientName,
      );
      expect(searchOtherDoctorPatient, isEmpty);

      // Searching for doctor's own patient returns matching records consistently
      final searchOwnPatient =
          ConsultationHistoryService.filterByPatientNameSearch<ConsultationHistory>(
        items: doctorConsultations,
        query: '  dewi ',
        resolvePatientName: (c) => c.patientName,
      );
      expect(searchOwnPatient.map((c) => c.id).toList(), equals(['c5']));
    });

    test('ConsultationHistory.fromMap remains backward compatible with legacy data without soap', () {
      final legacy = ConsultationHistory.fromMap('legacy_1', {
        'doctorId': 'doc_1',
        'patientId': 'pat_a',
        'patientName': 'Andi Wijaya',
        'diagnosis': 'Osteopenia ringan',
        'summary': 'Nyeri lutut ringan',
      });

      expect(legacy.consultationStatus, equals('completed'));
      expect(legacy.soap, isNull);
      expect(legacy.diagnosis, equals('Osteopenia ringan'));
    });

    testWidgets(
      'DoctorHistoryTab updates immediately when ConsultationHistoryService adds a new completed consultation without restarting',
      (tester) async {
        ConsultationHistoryService().clear();
        UserService().setCurrentUserForTesting(
          const UserModel(
            uid: 'doc_realtime_1',
            name: 'dr. Realtime Tester',
            email: 'doc_rt@osteocare.com',
            role: 'doctor',
          ),
        );
        addTearDown(() {
          ConsultationHistoryService().clear();
          UserService().setCurrentUserForTesting(null);
        });

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: DoctorHistoryTab(),
            ),
          ),
        );
        await tester.pump();

        // Pindah ke tab Konsultasi
        await tester.tap(find.text('Konsultasi'));
        await tester.pumpAndSettle();

        expect(find.text('Belum ada riwayat konsultasi'), findsOneWidget);

        // Simulasikan konsultasi selesai masuk ke ConsultationHistoryService saat halaman tetap terbuka
        ConsultationHistoryService().addConsultation(
          ConsultationHistory(
            id: 'rt_session_1',
            sessionId: 'rt_session_1',
            doctorId: 'doc_realtime_1',
            patientId: 'pat_rt_1',
            patientName: 'Siti Realtime',
            patientNorm: 'RM-2026-00010',
            diagnosis: 'Osteopenia Lumbal',
            consultationStatus: 'completed',
            completedAt: DateTime(2026, 12, 2, 11, 0),
          ),
          syncToFirestore: false,
        );

        await tester.pumpAndSettle();

        expect(find.text('Belum ada riwayat konsultasi'), findsNothing);
        expect(find.text('Siti Realtime'), findsOneWidget);
        expect(find.text('No. RM: RM-2026-00010'), findsOneWidget);
        expect(find.text('Osteopenia Lumbal'), findsOneWidget);
      },
    );
  });
}
