import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/features/consultation/doctor_card.dart';
import 'package:oste/features/consultation/doctor_list_page.dart';
import 'package:oste/features/consultation/doctor_profile_page.dart';
import 'package:oste/models/doctor_model.dart';
import 'package:oste/services/doctor_repository.dart';
import 'package:oste/services/doctor_review_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Doctor Architecture Integration & POV Tests', () {
    late DoctorRepository repo;
    const testDoctorUid = 'firebase_uid_test_doc_001';

    setUp(() {
      repo = DoctorRepository();
    });

    test('Point 1: Repository starts empty without dummy seed doctors', () {
      expect(repo.allDoctors.any((d) => d.id == 'doc_1'), isFalse);
    });

    test('Point 3: Add doctor with Firebase UID reflects immediately in Admin & Patient view', () async {
      const newTestDoctor = DoctorModel(
        uid: testDoctorUid,
        id: testDoctorUid,
        name: 'dr. Dokter Baru Integrasi, Sp.OT',
        email: 'baru.integrasi@osteocare.com',
        specialist: 'Spesialis Rekonstruksi Tulang',
        hospital: 'RS Orthopedi',
        experienceYears: 7,
        consultationFee: 85000,
        consultationFeeFormatted: 'Rp 85.000',
        imageUrl: 'https://example.com/test_doctor.jpg',
        biography: 'Dokter pengujian integrasi baru.',
        schedules: 'Senin - Rabu, 10:00 - 15:00',
        todaySchedule: ['10.00', '13.00'],
        availableDays: ['Senin', 'Selasa', 'Rabu'],
        isActive: true,
      );

      await repo.addDoctor(newTestDoctor);

      final adminCheck = repo.allDoctors.firstWhere((d) => d.uid == testDoctorUid);
      expect(adminCheck.name, equals('dr. Dokter Baru Integrasi, Sp.OT'));

      final patientCheck = repo.activeDoctors.where((d) => d.uid == testDoctorUid);
      expect(patientCheck.isNotEmpty, isTrue);
    });

    test('Point 4: Edit doctor professional profile syncs to Patient view', () async {
      const updatedDoctor = DoctorModel(
        uid: testDoctorUid,
        id: testDoctorUid,
        name: 'dr. Dokter Baru Diperbarui, Sp.OT(K)',
        email: 'baru.integrasi@osteocare.com',
        specialist: 'Spesialis Tulang Dewasa & Anak',
        hospital: 'RS Siloam',
        experienceYears: 12,
        nomorStr: 'STR-998877',
        nomorSip: 'SIP-112233',
        imageUrl: 'https://example.com/updated_photo.jpg',
        biography: 'Biografi dokter yang telah diperbarui.',
        isActive: true,
      );

      await repo.updateDoctorProfile(updatedDoctor);

      final patientDoctor = repo.activeDoctors.firstWhere((d) => d.uid == testDoctorUid);
      expect(patientDoctor.name, equals('dr. Dokter Baru Diperbarui, Sp.OT(K)'));
      expect(patientDoctor.specialist, equals('Spesialis Tulang Dewasa & Anak'));
      expect(patientDoctor.hospital, equals('RS Siloam'));
      expect(patientDoctor.imageUrl, equals('https://example.com/updated_photo.jpg'));
      expect(patientDoctor.experienceYears, equals(12));
    });

    test('Point 5: Toggle doctor active status hides doctor from Patient view', () async {
      await repo.toggleDoctorActiveStatus(testDoctorUid);

      final adminCheck = repo.allDoctors.firstWhere((d) => d.uid == testDoctorUid);
      expect(adminCheck.isActive, isFalse);

      final patientCheck = repo.activeDoctors.where((d) => d.uid == testDoctorUid);
      expect(patientCheck.isEmpty, isTrue);

      // Re-activate for next test
      await repo.toggleDoctorActiveStatus(testDoctorUid);
      expect(repo.activeDoctors.any((d) => d.uid == testDoctorUid), isTrue);
    });

    test('Point 6: Soft-deleting doctor sets isActive = false and removes from Patient view', () async {
      await repo.deleteDoctor(testDoctorUid);

      final adminCheck = repo.allDoctors.firstWhere((d) => d.uid == testDoctorUid);
      expect(adminCheck.isActive, isFalse);
      expect(repo.activeDoctors.any((d) => d.uid == testDoctorUid), isFalse);
    });

    test('Point 7: Doctor reviews, rating calculation and doctor profile compatibility', () async {
      final reviewService = DoctorReviewService();
      await reviewService.saveOrUpdateReview(
        doctorId: testDoctorUid,
        userId: 'user_test_1',
        userName: 'Pasien Uji',
        rating: 5.0,
        comment: 'Sangat profesional dan membantu.',
      );
      final reviews = reviewService.getReviewsForDoctor(testDoctorUid);
      expect(reviews.isNotEmpty, isTrue);

      final rating = reviewService.getAverageRating(testDoctorUid);
      expect(rating, greaterThan(0.0));
      expect(rating, lessThanOrEqualTo(5.0));

      final dist = reviewService.getStarDistributionPercentages(testDoctorUid);
      expect(dist.containsKey(5), isTrue);
    });

    testWidgets('Point 2 & 7: DoctorListPage and DoctorProfilePage render with reactive model without runtime error', (tester) async {
      // Ensure at least one active doctor exists in repository
      await repo.addDoctor(
        const DoctorModel(
          uid: 'firebase_uid_active_doc_002',
          id: 'firebase_uid_active_doc_002',
          name: 'dr. Edwin Pratama, Sp.OT',
          email: 'edwin@osteocare.com',
          specialist: 'Sp. Orthopaedi',
          isActive: true,
        ),
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: DoctorListPage(),
        ),
      );
      await tester.pump();

      expect(find.byType(DoctorListPage), findsOneWidget);
      expect(find.byType(DoctorCard), findsWidgets);

      final sampleDoctor = repo.activeDoctors.first;
      await tester.pumpWidget(
        MaterialApp(
          home: DoctorProfilePage(doctor: sampleDoctor),
        ),
      );
      await tester.pump();

      expect(find.text(sampleDoctor.name), findsOneWidget);
      expect(find.text(sampleDoctor.specialist), findsOneWidget);
      expect(find.text('Chat Sekarang'), findsOneWidget);
      expect(find.text('Riwayat Konsultasi'), findsOneWidget);
    });
  });
}
