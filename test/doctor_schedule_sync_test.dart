import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/features/admin/doctors/edit_doctor_page.dart';
import 'package:oste/features/consultation/doctor_profile_page.dart';
import 'package:oste/models/doctor_model.dart';
import 'package:oste/models/doctor_schedule_model.dart';
import 'package:oste/models/user_model.dart';
import 'package:oste/services/doctor_repository.dart';
import 'package:oste/services/doctor_schedule_service.dart';
import 'package:oste/services/user_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const doctorUid = 'doc_sync_test_001';
  const otherDoctorUid = 'doc_sync_test_002';
  const adminUid = 'admin_sync_test_001';
  const patientUid = 'patient_sync_test_001';

  const adminUser = UserModel(
    uid: adminUid,
    name: 'Admin Osteo',
    email: 'admin@osteocare.com',
    role: 'admin',
  );

  const doctorUser = UserModel(
    uid: doctorUid,
    name: 'dr. Intan Permata, Sp.OT',
    email: 'intan@osteocare.com',
    role: 'doctor',
    specialist: 'Sp. Orthopaedi & Traumatologi',
  );

  const patientUser = UserModel(
    uid: patientUid,
    name: 'Budi Pasien',
    email: 'budi@gmail.com',
    role: 'patient',
  );

  setUp(() {
    DoctorScheduleService().clearForTesting();
    UserService().setCurrentUserForTesting(null);
  });

  tearDown(() {
    DoctorScheduleService().clearForTesting();
    UserService().setCurrentUserForTesting(null);
  });

  group('Admin -> Patient Doctor Schedule Sync Tests', () {
    test('Admin can update doctor schedule via DoctorScheduleService', () async {
      UserService().setCurrentUserForTesting(adminUser);

      final updated = DoctorSchedule(
        doctorId: doctorUid,
        doctorName: 'dr. Intan Permata, Sp.OT',
        isActive: true,
        date: '2026-11-29',
        startTime: '09:30',
        endTime: '15:00',
        repeatDays: const [1, 3, 5],
        note: 'Jadwal diperbarui admin',
        updatedAt: DateTime(2026, 11, 29, 10, 0),
      );

      await DoctorScheduleService().saveSchedule(updated);

      final resolved = DoctorScheduleService().getSchedule(doctorUid);
      expect(resolved.doctorId, doctorUid);
      expect(resolved.startTime, '09:30');
      expect(resolved.endTime, '15:00');
      expect(resolved.repeatDays, [1, 3, 5]);
      expect(resolved.getRepeatDaysFormatted(), 'Senin, Rabu, Jumat');
      expect(resolved.getFormattedTimeRange(), '09.30 - 15.00');
    });

    test('Patient cannot save schedule and doctor cannot edit another doctor schedule', () async {
      UserService().setCurrentUserForTesting(patientUser);
      expect(
        () => DoctorScheduleService().saveSchedule(
          DoctorSchedule(
            doctorId: doctorUid,
            doctorName: 'dr. Intan',
            date: '2026-11-29',
          ),
        ),
        throwsException,
      );

      UserService().setCurrentUserForTesting(doctorUser);
      expect(
        () => DoctorScheduleService().saveSchedule(
          DoctorSchedule(
            doctorId: otherDoctorUid,
            doctorName: 'dr. Lain',
            date: '2026-11-29',
          ),
        ),
        throwsException,
      );
    });

    test('Stale doctor_presence schedule does not overwrite newer Admin schedule from doctor_schedules/users', () {
      final tOld = DateTime(2026, 11, 29, 9, 0);
      final tNew = DateTime(2026, 11, 29, 10, 0);
      final tNewerDoctor = DateTime(2026, 11, 29, 11, 0);

      // 1. Admin updates schedule in doctor_schedules & users at 10:00
      DoctorScheduleService().applyRemoteScheduleForTesting(
        doctorUid,
        DoctorSchedule(
          doctorId: doctorUid,
          doctorName: 'dr. Intan',
          isActive: true,
          date: '2026-11-29',
          startTime: '10:00',
          endTime: '14:00',
          repeatDays: const [2, 4],
          updatedAt: tNew,
        ),
        source: 'doctor_schedules',
      );

      // 2. Doctor goes online/offline and stale doctor_presence snapshot (09:00) arrives
      DoctorScheduleService().applyRemoteScheduleForTesting(
        doctorUid,
        DoctorSchedule(
          doctorId: doctorUid,
          doctorName: 'dr. Intan',
          isActive: true,
          date: '2026-11-29',
          startTime: '08:00',
          endTime: '12:00',
          repeatDays: const [1, 2, 3, 4, 5, 6],
          updatedAt: tOld,
        ),
        source: 'doctor_presence',
      );

      // Must keep Admin's newer schedule!
      var current = DoctorScheduleService().getSchedule(doctorUid);
      expect(current.startTime, '10:00');
      expect(current.endTime, '14:00');
      expect(current.repeatDays, [2, 4]);

      // 3. Also stale untimestamped doctor_presence must not overwrite timestamped schedule
      DoctorScheduleService().applyRemoteScheduleForTesting(
        doctorUid,
        const DoctorSchedule(
          doctorId: doctorUid,
          doctorName: 'dr. Intan',
          isActive: false,
          date: '2026-11-29',
          startTime: '07:00',
          endTime: '09:00',
          repeatDays: [1],
        ),
        source: 'doctor_presence',
      );
      current = DoctorScheduleService().getSchedule(doctorUid);
      expect(current.startTime, '10:00');

      // 4. When doctor later updates their own schedule at 11:00, it IS accepted
      DoctorScheduleService().applyRemoteScheduleForTesting(
        doctorUid,
        DoctorSchedule(
          doctorId: doctorUid,
          doctorName: 'dr. Intan',
          isActive: false,
          date: '2026-11-29',
          startTime: '13:00',
          endTime: '17:00',
          repeatDays: const [1, 5],
          updatedAt: tNewerDoctor,
        ),
        source: 'doctor_presence',
      );
      current = DoctorScheduleService().getSchedule(doctorUid);
      expect(current.startTime, '13:00');
      expect(current.endTime, '17:00');
      expect(current.isActive, isFalse);
    });

    test('DoctorModel.fromMap safely handles Map schedule field from Firestore', () {
      final model = DoctorModel.fromMap(doctorUid, {
        'uid': doctorUid,
        'name': 'dr. Intan Permata, Sp.OT',
        'role': 'doctor',
        'isActive': true,
        'schedule': {
          'doctorId': doctorUid,
          'startTime': '09:30',
          'endTime': '15:00',
          'repeatDays': [1, 3, 5],
          'isActive': true,
        },
      });

      expect(model.availableDays, ['Senin', 'Rabu', 'Jumat']);
      expect(model.jamMulai, '09.30');
      expect(model.jamSelesai, '15.00');
      expect(model.schedules, 'Senin, Rabu, Jumat, 09.30 - 15.00');
    });

    testWidgets('DoctorRepository.updateDoctor updates DoctorProfilePage in real-time while preserving isActive', (tester) async {
      final repo = DoctorRepository();
      const baseDoctor = DoctorModel(
        uid: doctorUid,
        id: doctorUid,
        name: 'dr. Intan Permata, Sp.OT',
        email: 'intan@osteocare.com',
        specialist: 'Sp. Orthopaedi & Traumatologi',
        availableDays: ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'],
        jamMulai: '08.00',
        jamSelesai: '12.00',
        isActive: true,
      );

      await repo.addDoctor(baseDoctor);

      // Suppose doctor had previously toggled practice status to false and added a note
      UserService().setCurrentUserForTesting(doctorUser);
      await DoctorScheduleService().saveSchedule(
        DoctorSchedule(
          doctorId: doctorUid,
          doctorName: baseDoctor.name,
          isActive: false,
          date: '2026-11-29',
          startTime: '08:00',
          endTime: '12:00',
          repeatDays: const [1, 2, 3, 4, 5],
          note: 'Catatan dokter',
          updatedAt: DateTime(2026, 11, 29, 9, 0),
        ),
      );

      // Patient opens DoctorProfilePage
      UserService().setCurrentUserForTesting(patientUser);
      await tester.pumpWidget(
        MaterialApp(
          home: DoctorProfilePage(doctor: baseDoctor),
        ),
      );
      await tester.pump();
      expect(find.text('Senin - Jumat (08.00 - 12.00 WIB)'), findsOneWidget);
      expect(find.text('Tidak Praktik'), findsOneWidget);

      // Admin updates schedule via DoctorRepository.updateDoctor
      UserService().setCurrentUserForTesting(adminUser);
      await repo.updateDoctor(
        baseDoctor.copyWith(
          availableDays: const ['Senin', 'Rabu', 'Jumat'],
          jamMulai: '09.30',
          jamSelesai: '15.00',
          schedules: 'Senin, Rabu, Jumat, 09.30 - 15.00',
          todaySchedule: const ['09.30', '15.00'],
        ),
      );
      await tester.pump();

      // Patient UI reflects Admin's updated schedule immediately and preserves doctor's status & note
      expect(find.text('Senin, Rabu, Jumat (09.30 - 15.00 WIB)'), findsOneWidget);
      expect(find.text('Tidak Praktik'), findsOneWidget);
      expect(find.text('Catatan: Catatan dokter'), findsOneWidget);
    });

    testWidgets('EditDoctorPage opens Hari Praktik dialog when tapped and initializes from DoctorScheduleService', (tester) async {
      DoctorScheduleService().applyRemoteScheduleForTesting(
        doctorUid,
        DoctorSchedule(
          doctorId: doctorUid,
          doctorName: 'dr. Intan Permata, Sp.OT',
          isActive: true,
          date: '2026-11-29',
          startTime: '10:00',
          endTime: '14:30',
          repeatDays: const [1, 3, 5],
          updatedAt: DateTime(2026, 11, 29, 10, 0),
        ),
        source: 'doctor_schedules',
      );

      const doctor = DoctorModel(
        uid: doctorUid,
        id: doctorUid,
        name: 'dr. Intan Permata, Sp.OT',
        email: 'intan@osteocare.com',
        specialist: 'Sp. Orthopaedi & Traumatologi',
        availableDays: ['Senin', 'Selasa'],
        jamMulai: '08.00',
        jamSelesai: '12.00',
        isActive: true,
      );

      await tester.pumpWidget(
        const MaterialApp(
          home: EditDoctorPage(doctor: doctor),
        ),
      );
      await tester.pump();

      // Initialized from synced DoctorScheduleService
      expect(find.text('Senin, Rabu, Jumat'), findsOneWidget);
      expect(find.text('10.00'), findsOneWidget);
      expect(find.text('14.30'), findsOneWidget);

      // Tapping Hari Praktik opens the multi-select dialog
      await tester.ensureVisible(find.text('Senin, Rabu, Jumat'));
      await tester.tap(find.text('Senin, Rabu, Jumat'));
      await tester.pumpAndSettle();

      expect(find.text('Pilih Hari Praktik'), findsOneWidget);
    });
  });
}
