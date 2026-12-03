import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:oste/features/profile/edit_page.dart';
import 'package:oste/features/profile/profile_page.dart';
import 'package:oste/models/user_model.dart';
import 'package:oste/services/satusehat_service.dart';
import 'package:oste/services/user_service.dart';

void main() {
  group('UserModel SATUSEHAT Identity & Backward Compatibility', () {
    test('serializes and parses all SATUSEHAT fields cleanly', () {
      final user = UserModel(
        uid: 'uid_pat_1',
        name: 'Budi Santoso',
        email: 'budi@example.com',
        phone: '081234567890',
        gender: 'Laki-laki',
        birthDate: '15 Mei 1998',
        norm: 'RM-2026-00001',
        nik: '3171123456780001',
        birthPlace: 'Jakarta',
        address: 'Jl. Merdeka No. 10',
        province: 'DKI Jakarta',
        city: 'Jakarta Pusat',
        district: 'Tanah Abang',
        village: 'Gelora',
        rt: '001',
        rw: '002',
        postalCode: '10270',
        maritalStatus: 'Menikah',
        contactName: 'Siti Santoso',
        contactPhone: '081987654321',
        ihsNumber: 'P100000123',
        satusehatStatus: 'synced',
        satusehatSyncedAt: DateTime(2026, 12, 2, 22, 0),
      );

      expect(user.hasSatuSehatIdentityComplete, isTrue);
      expect(user.isSatuSehatSynced, isTrue);

      final map = user.toFirestore();
      expect(map['nik'], equals('3171123456780001'));
      expect(map['birth_place'], equals('Jakarta'));
      expect(map['ihs_number'], equals('P100000123'));
      expect(map['satusehat_status'], equals('synced'));

      final parsed = UserModel.fromMap('uid_pat_1', map);
      expect(parsed.nik, equals('3171123456780001'));
      expect(parsed.birthPlace, equals('Jakarta'));
      expect(parsed.address, equals('Jl. Merdeka No. 10'));
      expect(parsed.province, equals('DKI Jakarta'));
      expect(parsed.city, equals('Jakarta Pusat'));
      expect(parsed.district, equals('Tanah Abang'));
      expect(parsed.village, equals('Gelora'));
      expect(parsed.rt, equals('001'));
      expect(parsed.rw, equals('002'));
      expect(parsed.postalCode, equals('10270'));
      expect(parsed.maritalStatus, equals('Menikah'));
      expect(parsed.contactName, equals('Siti Santoso'));
      expect(parsed.contactPhone, equals('081987654321'));
      expect(parsed.ihsNumber, equals('P100000123'));
      expect(parsed.satusehatStatus, equals('synced'));
    });

    test('legacy user without SATUSEHAT fields remains valid with safe defaults', () {
      final legacy = UserModel.fromMap('legacy_uid', {
        'name': 'Pasien Lama',
        'email': 'lama@example.com',
        'role': 'patient',
      });

      expect(legacy.nik, isEmpty);
      expect(legacy.ihsNumber, isEmpty);
      expect(legacy.satusehatStatus, isEmpty);
      expect(legacy.isSatuSehatSynced, isFalse);
      expect(legacy.hasSatuSehatIdentityComplete, isFalse);
      expect(legacy.toFirestore().containsKey('nik'), isFalse);
      expect(legacy.toFirestore().containsKey('ihs_number'), isFalse);
    });
  });

  group('SatuSehatService & UserService Sync Logic', () {
    const baseUser = UserModel(
      uid: 'uid_pat_sync',
      name: 'Siti Aminah',
      email: 'siti@example.com',
      phone: '081234567899',
      gender: 'Perempuan',
      birthDate: '10 Januari 1995',
      role: 'patient',
      nik: '3273123456780001',
      birthPlace: 'Bandung',
      address: 'Jl. Asia Afrika No. 5',
      province: 'Jawa Barat',
      city: 'Bandung',
      district: 'Sumur Bandung',
      village: 'Braga',
      rt: '002',
      rw: '003',
      postalCode: '40111',
      contactName: 'Ahmad Amin',
      contactPhone: '085511223344',
    );

    tearDown(() {
      UserService().setCurrentUserForTesting(null);
    });

    test('does not re-call FastAPI when already synced', () async {
      int callCount = 0;
      final mockClient = MockClient((req) async {
        callCount++;
        return http.Response('{}', 200);
      });

      final syncedUser = baseUser.copyWith(
        ihsNumber: 'P999999',
        satusehatStatus: 'synced',
      );
      UserService().setCurrentUserForTesting(syncedUser);

      final res = await UserService().syncSatuSehatPatient(
        httpClient: mockClient,
        baseUrlsOverride: ['http://127.0.0.1:8000'],
      );

      expect(callCount, equals(0));
      expect(res.success, isTrue);
      expect(res.ihsNumber, equals('P999999'));
    });

    test('sends only identity fields and saves IHS & synced status on success', () async {
      late Map<String, dynamic> sentJson;
      final mockClient = MockClient((req) async {
        expect(req.url.path, equals('/satusehat/patient/sync'));
        sentJson = json.decode(req.body) as Map<String, dynamic>;
        return http.Response(
          json.encode({
            'success': true,
            'status': 'synced',
            'source': 'created',
            'ihs_number': 'P02478375538',
            'nik': '3273123456780001',
            'message': 'Patient berhasil didaftarkan ke SATUSEHAT Sandbox.',
          }),
          200,
        );
      });

      UserService().setCurrentUserForTesting(baseUser);
      final res = await UserService().syncSatuSehatPatient(
        httpClient: mockClient,
        baseUrlsOverride: ['http://127.0.0.1:8000'],
      );

      expect(res.success, isTrue);
      expect(res.ihsNumber, equals('P02478375538'));
      expect(sentJson['nik'], equals('3273123456780001'));
      expect(sentJson['postal_code'], equals('40111'));
      expect(sentJson['contact_name'], equals('Ahmad Amin'));
      expect(sentJson['contact_phone'], equals('085511223344'));
      expect(sentJson['contact_phone'], isNot(equals(sentJson['phone'])));
      expect(sentJson.containsKey('screening'), isFalse);
      expect(sentJson.containsKey('consultation'), isFalse);
      expect(sentJson.containsKey('client_secret'), isFalse);

      final updated = UserService().currentUser!;
      expect(updated.ihsNumber, equals('P02478375538'));
      expect(updated.satusehatStatus, equals('synced'));
      expect(updated.satusehatLastError, isEmpty);
    });

    test('marks failed status with error message and permits safe retry', () async {
      int attempt = 0;
      final mockClient = MockClient((req) async {
        attempt++;
        if (attempt == 1) {
          return http.Response(
            json.encode({
              'success': false,
              'status': 'failed',
              'error_type': 'dukcapil_error',
              'detail': 'Data NIK tidak cocok dengan Dukcapil',
            }),
            422,
          );
        }
        return http.Response(
          json.encode({
            'success': true,
            'status': 'synced',
            'source': 'existing',
            'ihs_number': 'P02478375539',
            'message': 'OK',
          }),
          200,
        );
      });

      UserService().setCurrentUserForTesting(baseUser);
      final first = await UserService().syncSatuSehatPatient(
        httpClient: mockClient,
        baseUrlsOverride: ['http://127.0.0.1:8000'],
      );
      expect(first.success, isFalse);
      expect(UserService().currentUser?.satusehatStatus, equals('failed'));
      expect(
        UserService().currentUser?.satusehatLastError,
        contains('Dukcapil'),
      );

      // Retry aman
      final second = await UserService().syncSatuSehatPatient(
        forceRetry: true,
        httpClient: mockClient,
        baseUrlsOverride: ['http://127.0.0.1:8000'],
      );
      expect(second.success, isTrue);
      expect(UserService().currentUser?.ihsNumber, equals('P02478375539'));
      expect(UserService().currentUser?.satusehatStatus, equals('synced'));
    });
  });

  group('EditPage & ProfilePage SATUSEHAT UI Tests', () {
    tearDown(() {
      UserService().setCurrentUserForTesting(null);
    });

    testWidgets('EditPage displays all SATUSEHAT fields and validates 16-digit NIK when identity is entered', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: EditPage()));

      expect(find.text('Identitas Kependudukan (SATUSEHAT)'), findsOneWidget);
      expect(find.text('NIK (16 digit)'), findsOneWidget);
      expect(find.text('Tempat Lahir'), findsOneWidget);
      expect(find.text('Alamat Sesuai KTP'), findsOneWidget);
      expect(find.text('Provinsi'), findsOneWidget);
      expect(find.text('Kota/Kabupaten'), findsOneWidget);
      expect(find.text('Kecamatan'), findsOneWidget);
      expect(find.text('Desa/Kelurahan'), findsOneWidget);
      expect(find.text('RT'), findsOneWidget);
      expect(find.text('RW'), findsOneWidget);
      expect(find.text('Kode Pos (Opsional)'), findsOneWidget);
      expect(find.text('Status Pernikahan (Opsional)'), findsOneWidget);
      expect(find.text('Nama Kontak Keluarga/Darurat (Opsional)'), findsOneWidget);
      expect(find.text('Nomor HP Kontak Keluarga/Darurat (Opsional)'), findsOneWidget);

      final nikField = find.ancestor(
        of: find.byIcon(Icons.credit_card_rounded),
        matching: find.byType(TextFormField),
      );
      await tester.ensureVisible(nikField);
      await tester.enterText(nikField, '12345');

      final saveBtn = find.text('Simpan Perubahan');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.text('NIK wajib 16 digit angka'), findsOneWidget);
      expect(find.text('Tempat Lahir wajib diisi'), findsOneWidget);
    });

    testWidgets('ProfilePage displays IHS number, SATUSEHAT status, and retry button when failed', (tester) async {
      UserService().setCurrentUserForTesting(
        const UserModel(
          uid: 'uid_pat_ui',
          name: 'Andi Pratama',
          email: 'andi@example.com',
          role: 'patient',
          norm: 'RM-2026-00012',
          nik: '3171123456780009',
          gender: 'Laki-laki',
          birthDate: '12 Mei 1990',
          birthPlace: 'Jakarta',
          address: 'Jl. Melati No. 1',
          province: 'DKI Jakarta',
          city: 'Jakarta Selatan',
          district: 'Tebet',
          village: 'Tebet Barat',
          rt: '001',
          rw: '002',
          satusehatStatus: 'failed',
          satusehatLastError: 'Timeout',
        ),
      );

      await tester.pumpWidget(const MaterialApp(home: ProfilePage(showBottomNav: false)));
      await tester.pumpAndSettle();

      expect(find.text('No. IHS (SATUSEHAT)'), findsOneWidget);
      expect(find.text('Status SATUSEHAT'), findsOneWidget);
      expect(find.text('Gagal'), findsOneWidget);
      expect(find.text('Sinkronkan Ulang SATUSEHAT'), findsOneWidget);

      // Setelah status menjadi synced, tombol retry hilang dan IHS tampil
      UserService().setCurrentUserForTesting(
        UserService().currentUser!.copyWith(
          ihsNumber: 'P888777666',
          satusehatStatus: 'synced',
          satusehatLastError: '',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('P888777666'), findsOneWidget);
      expect(find.text('Tersinkronisasi'), findsOneWidget);
      expect(find.text('Sinkronkan Ulang SATUSEHAT'), findsNothing);
    });
  });
}
