import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/features/consultation/doctor_card.dart';
import 'package:oste/features/doctor_dashboard/doctor_dashboard_page.dart';
import 'package:oste/models/doctor_model.dart';
import 'package:oste/models/user_model.dart';
import 'package:oste/services/doctor_presence_service.dart';
import 'package:oste/services/user_service.dart';

void main() {
  group('Doctor Presence Automatic System Tests', () {
    const testDoctorUid = 'firebase_uid_doctor_abc123';

    setUp(() {
      UserService().setCurrentUserForTesting(
        const UserModel(
          uid: testDoctorUid,
          name: 'dr. Test Presence, Sp.OT',
          email: 'doctor.presence@osteo.id',
          role: 'doctor',
          specialist: 'Sp. Orthopaedi & Traumatologi',
        ),
      );
    });

    tearDown(() {
      UserService().setCurrentUserForTesting(null);
    });

    test('setOnline sets status online and setOffline sets status offline with lastSeen WhatsApp format', () async {
      final presence = DoctorPresenceService();

      await presence.setOnline(testDoctorUid, doctorId: testDoctorUid);
      expect(presence.isOnline(testDoctorUid), isTrue);

      await presence.setOffline(testDoctorUid);
      expect(presence.isOnline(testDoctorUid), isFalse);
      expect(presence.getLastSeen(testDoctorUid), isNotNull);

      final text = presence.formatLastSeenText(testDoctorUid);
      expect(text, startsWith('Terakhir dilihat hari ini pukul '));
      expect(
        RegExp(r'^Terakhir dilihat hari ini pukul \d{2}\.\d{2}$').hasMatch(text),
        isTrue,
      );
    });

    testWidgets('DoctorCard displays Online when online and Terakhir dilihat hari ini pukul HH.mm when offline',
        (tester) async {
      final presence = DoctorPresenceService();
      const doctor = DoctorModel(
        uid: testDoctorUid,
        id: testDoctorUid,
        name: 'dr. Test Presence, Sp.OT',
        specialist: 'Sp. Orthopaedi & Traumatologi',
        imageUrl: 'https://example.com/photo.jpg',
        isActive: true,
      );

      await presence.setOnline(testDoctorUid, doctorId: testDoctorUid);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DoctorCard(doctor: doctor, onTap: () {}),
          ),
        ),
      );

      expect(find.text('Online'), findsOneWidget);

      await presence.setOffline(testDoctorUid);
      await tester.pump();

      final expectedText = presence.formatLastSeenText(testDoctorUid);
      expect(find.text(expectedText), findsOneWidget);
      expect(find.text('Online'), findsNothing);
      expect(find.text('Offline'), findsNothing);
    });

    testWidgets('DoctorDashboardPage lifecycle transitions presence automatically',
        (tester) async {
      final presence = DoctorPresenceService();

      await tester.pumpWidget(
        const MaterialApp(
          home: DoctorDashboardPage(),
        ),
      );
      await tester.pump();

      expect(presence.isOnline(testDoctorUid), isTrue);

      // Valid Flutter lifecycle transitions:
      // resumed -> inactive -> hidden -> paused -> hidden -> inactive -> resumed
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      expect(presence.isOnline(testDoctorUid), isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(presence.isOnline(testDoctorUid), isFalse);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(presence.isOnline(testDoctorUid), isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.detached);
      await tester.pump();
      expect(presence.isOnline(testDoctorUid), isFalse);
    });
  });
}
