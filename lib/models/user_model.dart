import 'package:cloud_firestore/cloud_firestore.dart';

/// Model data pengguna aplikasi Osteocare.
///
/// Versi ini menggunakan Firebase UID sebagai identitas utama.
/// Password tidak lagi disimpan secara lokal — dikelola sepenuhnya oleh Firebase Auth.
class UserModel {
  final String uid;
  final String name;
  final String email;
  final String phone;
  final String gender;
  final String birthDate;
  final double? weight;
  final double? height;
  final String role;
  final String specialist;
  /// ID dokter statis (doc_1, doc_2, dst.) yang ditautkan ke akun ini.
  /// Diisi saat dokter pertama kali login dan memilih profil mereka.
  final String linkedDoctorId;
  /// Nomor Rekam Medis (NORM) otomatis untuk pasien, format `RM-YYYY-NNNNN`.
  final String norm;

  const UserModel({
    required this.uid,
    required this.name,
    required this.email,
    this.phone = '',
    this.gender = '',
    this.birthDate = '',
    this.weight,
    this.height,
    this.role = 'patient',
    this.specialist = '',
    this.linkedDoctorId = '',
    this.norm = '',
  });

  /// Mengidentifikasi apakah pengguna memiliki peran dokter terverifikasi
  bool get isDoctor {
    final r = role.trim().toLowerCase();
    return r == 'doctor' || r == 'dokter';
  }

  /// Mengidentifikasi apakah pengguna memiliki peran admin terverifikasi
  bool get isAdmin {
    final r = role.trim().toLowerCase();
    return r == 'admin' || r == 'administrator';
  }

  /// Mengidentifikasi apakah pengguna adalah pasien atau user normal
  bool get isPatient {
    final r = role.trim().toLowerCase();
    return r == 'patient' || r == 'pasien' || r == 'user' || r == 'pengguna';
  }

  /// Apakah pengguna memiliki peran valid yang dikenali di sistem
  bool get hasValidRole => isAdmin || isDoctor || isPatient;

  /// Mengembalikan sapaan singkat berdasarkan nama (kata pertama)
  String get firstName {
    final parts = name.trim().split(' ');
    return parts.isNotEmpty ? parts.first : name;
  }

  // ---------------------------------------------------------------------------
  // Firestore serialization
  // ---------------------------------------------------------------------------

  static String _parseString(dynamic value) {
    if (value == null) return '';
    return value.toString();
  }

  static double? _parseNum(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  /// Buat UserModel dari dokumen Firestore.
  factory UserModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return UserModel.fromMap(doc.id, data);
  }

  /// Buat UserModel dari Map (misalnya dari Firestore data() tanpa DocumentSnapshot).
  factory UserModel.fromMap(String uid, Map<String, dynamic> data) {
    String parsedRole = _parseString(
      data['role'] ??
          data['Role'] ??
          data['ROLE'] ??
          data['user_role'] ??
          data['userRole'] ??
          data['type'],
    ).trim();

    if (parsedRole.isEmpty) {
      if (data['isAdmin'] == true ||
          data['is_admin'] == true ||
          data['admin'] == true) {
        parsedRole = 'admin';
      } else if (data['isDoctor'] == true ||
          data['is_doctor'] == true ||
          data['doctor'] == true ||
          (data['specialist'] != null &&
              data['specialist'].toString().trim().isNotEmpty) ||
          (data['linkedDoctorId'] != null &&
              data['linkedDoctorId'].toString().trim().isNotEmpty) ||
          (data['linked_doctor_id'] != null &&
              data['linked_doctor_id'].toString().trim().isNotEmpty)) {
        parsedRole = 'doctor';
      } else {
        // Default role aman untuk pengguna di koleksi 'users' adalah 'patient'
        parsedRole = 'patient';
      }
    }

    return UserModel(
      uid: uid,
      name: _parseString(data['name']),
      email: _parseString(data['email']),
      phone: _parseString(data['phone']),
      gender: _parseString(data['gender']),
      birthDate: _parseString(data['birth_date'] ?? data['birthDate']),
      weight: _parseNum(data['weight']),
      height: _parseNum(data['height']),
      role: parsedRole,
      specialist: _parseString(data['specialist']),
      linkedDoctorId: _parseString(data['linkedDoctorId']),
      norm: _parseString(data['norm']),
    );
  }

  /// Konversi ke Map untuk disimpan ke Firestore.
  Map<String, dynamic> toFirestore() {
    return {
      'uid': uid,
      'name': name,
      'email': email,
      'phone': phone,
      'gender': gender,
      'birth_date': birthDate,
      'weight': weight,
      'height': height,
      'role': role,
      'specialist': specialist,
      'linkedDoctorId': linkedDoctorId,
      if (norm.isNotEmpty) 'norm': norm,
    };
  }

  /// Konversi ke Map generik.
  Map<String, dynamic> toMap() => toFirestore();

  UserModel copyWith({
    String? uid,
    String? name,
    String? email,
    String? phone,
    String? gender,
    String? birthDate,
    double? weight,
    double? height,
    String? role,
    String? specialist,
    String? linkedDoctorId,
    String? norm,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      gender: gender ?? this.gender,
      birthDate: birthDate ?? this.birthDate,
      weight: weight ?? this.weight,
      height: height ?? this.height,
      role: role ?? this.role,
      specialist: specialist ?? this.specialist,
      linkedDoctorId: linkedDoctorId ?? this.linkedDoctorId,
      norm: norm ?? this.norm,
    );
  }
}
