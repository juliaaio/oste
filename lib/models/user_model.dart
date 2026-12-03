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

  // ── Data Identitas Kependudukan & Integrasi SATUSEHAT ────────────────────
  final String nik;
  final String birthPlace;
  final String address;
  final String province;
  final String city;
  final String district;
  final String village;
  final String rt;
  final String rw;
  final String postalCode;
  final String maritalStatus;
  final String contactName;
  final String contactPhone;
  final String ihsNumber;
  /// Status integrasi SATUSEHAT: '', 'pending', 'synced', 'failed'.
  final String satusehatStatus;
  final String satusehatLastError;
  final DateTime? satusehatSyncedAt;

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
    this.nik = '',
    this.birthPlace = '',
    this.address = '',
    this.province = '',
    this.city = '',
    this.district = '',
    this.village = '',
    this.rt = '',
    this.rw = '',
    this.postalCode = '',
    this.maritalStatus = '',
    this.contactName = '',
    this.contactPhone = '',
    this.ihsNumber = '',
    this.satusehatStatus = '',
    this.satusehatLastError = '',
    this.satusehatSyncedAt,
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

  /// Apakah Nomor IHS SATUSEHAT sudah tersinkronisasi
  bool get isSatuSehatSynced =>
      ihsNumber.trim().isNotEmpty &&
      satusehatStatus.trim().toLowerCase() == 'synced';

  /// Apakah seluruh field wajib identitas KTP untuk SATUSEHAT sudah lengkap
  bool get hasSatuSehatIdentityComplete =>
      RegExp(r'^\d{16}$').hasMatch(nik.trim()) &&
      name.trim().isNotEmpty &&
      gender.trim().isNotEmpty &&
      birthDate.trim().isNotEmpty &&
      birthPlace.trim().isNotEmpty &&
      address.trim().isNotEmpty &&
      province.trim().isNotEmpty &&
      city.trim().isNotEmpty &&
      district.trim().isNotEmpty &&
      village.trim().isNotEmpty &&
      rt.trim().isNotEmpty &&
      rw.trim().isNotEmpty;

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

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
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
      nik: _parseString(data['nik']),
      birthPlace: _parseString(data['birth_place'] ?? data['birthPlace']),
      address: _parseString(data['address'] ?? data['alamat']),
      province: _parseString(data['province'] ?? data['provinsi']),
      city: _parseString(data['city'] ?? data['kota']),
      district: _parseString(data['district'] ?? data['kecamatan']),
      village: _parseString(data['village'] ?? data['kelurahan'] ?? data['desa']),
      rt: _parseString(data['rt']),
      rw: _parseString(data['rw']),
      postalCode: _parseString(data['postal_code'] ?? data['postalCode'] ?? data['kode_pos']),
      maritalStatus: _parseString(data['marital_status'] ?? data['maritalStatus']),
      contactName: _parseString(data['contact_name'] ?? data['contactName']),
      contactPhone: _parseString(data['contact_phone'] ?? data['contactPhone']),
      ihsNumber: _parseString(data['ihs_number'] ?? data['ihsNumber']),
      satusehatStatus: _parseString(data['satusehat_status'] ?? data['satusehatStatus']),
      satusehatLastError: _parseString(data['satusehat_last_error'] ?? data['satusehatLastError']),
      satusehatSyncedAt: _parseDateTime(data['satusehat_synced_at'] ?? data['satusehatSyncedAt']),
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
      if (nik.isNotEmpty) 'nik': nik,
      if (birthPlace.isNotEmpty) 'birth_place': birthPlace,
      if (address.isNotEmpty) 'address': address,
      if (province.isNotEmpty) 'province': province,
      if (city.isNotEmpty) 'city': city,
      if (district.isNotEmpty) 'district': district,
      if (village.isNotEmpty) 'village': village,
      if (rt.isNotEmpty) 'rt': rt,
      if (rw.isNotEmpty) 'rw': rw,
      if (postalCode.isNotEmpty) 'postal_code': postalCode,
      if (maritalStatus.isNotEmpty) 'marital_status': maritalStatus,
      if (contactName.isNotEmpty) 'contact_name': contactName,
      if (contactPhone.isNotEmpty) 'contact_phone': contactPhone,
      if (ihsNumber.isNotEmpty) 'ihs_number': ihsNumber,
      if (satusehatStatus.isNotEmpty) 'satusehat_status': satusehatStatus,
      if (satusehatLastError.isNotEmpty) 'satusehat_last_error': satusehatLastError,
      if (satusehatSyncedAt != null) 'satusehat_synced_at': Timestamp.fromDate(satusehatSyncedAt!),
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
    String? nik,
    String? birthPlace,
    String? address,
    String? province,
    String? city,
    String? district,
    String? village,
    String? rt,
    String? rw,
    String? postalCode,
    String? maritalStatus,
    String? contactName,
    String? contactPhone,
    String? ihsNumber,
    String? satusehatStatus,
    String? satusehatLastError,
    DateTime? satusehatSyncedAt,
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
      nik: nik ?? this.nik,
      birthPlace: birthPlace ?? this.birthPlace,
      address: address ?? this.address,
      province: province ?? this.province,
      city: city ?? this.city,
      district: district ?? this.district,
      village: village ?? this.village,
      rt: rt ?? this.rt,
      rw: rw ?? this.rw,
      postalCode: postalCode ?? this.postalCode,
      maritalStatus: maritalStatus ?? this.maritalStatus,
      contactName: contactName ?? this.contactName,
      contactPhone: contactPhone ?? this.contactPhone,
      ihsNumber: ihsNumber ?? this.ihsNumber,
      satusehatStatus: satusehatStatus ?? this.satusehatStatus,
      satusehatLastError: satusehatLastError ?? this.satusehatLastError,
      satusehatSyncedAt: satusehatSyncedAt ?? this.satusehatSyncedAt,
    );
  }
}
