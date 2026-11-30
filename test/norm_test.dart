import 'package:flutter_test/flutter_test.dart';
import 'package:oste/models/user_model.dart';
import 'package:oste/services/user_service.dart';

void main() {
  group('NORM (Nomor Rekam Medis) Otomatis', () {
    test('formatNorm formats year and 5-digit zero-padded sequence', () {
      expect(UserService.formatNorm(2026, 1), equals('RM-2026-00001'));
      expect(UserService.formatNorm(2026, 42), equals('RM-2026-00042'));
      expect(UserService.formatNorm(2026, 99999), equals('RM-2026-99999'));
      expect(UserService.formatNorm(2026, 123456), equals('RM-2026-123456'));
    });

    test('isValidNorm validates RM-YYYY-NNNNN format', () {
      expect(UserService.isValidNorm('RM-2026-00001'), isTrue);
      expect(UserService.isValidNorm('RM-2026-123456'), isTrue);
      expect(UserService.isValidNorm(''), isFalse);
      expect(UserService.isValidNorm('RM-26-00001'), isFalse);
      expect(UserService.isValidNorm('RM-2026-001'), isFalse);
      expect(UserService.isValidNorm('2026-00001'), isFalse);
    });

    test('counterDocIdForYear uses yearly counter document ID', () {
      expect(
        UserService.counterDocIdForYear(2026),
        equals('patient_norm_2026'),
      );
    });

    test('UserModel parses and serializes norm while preserving uid as primary ID', () {
      final user = UserModel.fromMap('firebase-uid-001', {
        'name': 'Siti Aminah',
        'email': 'siti@example.com',
        'phone': '081234567890',
        'role': 'patient',
        'norm': 'RM-2026-00001',
      });

      expect(user.uid, equals('firebase-uid-001'));
      expect(user.norm, equals('RM-2026-00001'));
      expect(user.toFirestore()['norm'], equals('RM-2026-00001'));
      expect(user.toFirestore()['uid'], equals('firebase-uid-001'));
    });

    test('UserModel backward compatibility: legacy patient without norm defaults to empty and omits norm in toFirestore', () {
      final legacy = UserModel.fromMap('legacy-uid-999', {
        'name': 'Pasien Lama',
        'email': 'lama@example.com',
        'role': 'patient',
      });

      expect(legacy.uid, equals('legacy-uid-999'));
      expect(legacy.norm, equals(''));
      expect(legacy.toFirestore().containsKey('norm'), isFalse);
    });

    test('NORM remains unchanged when patient updates name, email, or phone', () {
      const original = UserModel(
        uid: 'firebase-uid-002',
        name: 'Budi Santoso',
        email: 'budi@example.com',
        phone: '081111111111',
        role: 'patient',
        norm: 'RM-2026-00007',
      );

      final updated = original.copyWith(
        name: 'Budi Santoso Wijaya',
        email: 'budi.baru@example.com',
        phone: '082222222222',
      );

      expect(updated.uid, equals('firebase-uid-002'));
      expect(updated.norm, equals('RM-2026-00007'));
      expect(updated.name, equals('Budi Santoso Wijaya'));
      expect(updated.email, equals('budi.baru@example.com'));
      expect(updated.phone, equals('082222222222'));
    });
  });
}
