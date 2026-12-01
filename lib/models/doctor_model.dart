import 'package:cloud_firestore/cloud_firestore.dart';

/// Data model tunggal dan terpadu untuk data dokter di OSTEOCARE.
/// Digunakan bersama oleh POV Admin (CRUD & Manajemen Dokter)
/// dan POV Pasien (Daftar Dokter, Profil, Jadwal, Rating, dan Konsultasi).
/// Identitas utama menggunakan Firebase Authentication UID pada koleksi `users/{uid}`.
class DoctorModel {
  final String uid;
  final String id;
  final String role;
  final String name;
  final String specialist;
  final String imageUrl;
  final String biography;
  final String email;
  final String phone;
  final String schedules;
  final double rating;
  final int reviewCount;
  final int patientCount;
  final bool isActive;
  final bool isOnline;
  final int experienceYears;
  final String hospital;
  final List<String> availableDays;
  final List<String> todaySchedule;
  final int consultationFee;
  final String consultationFeeFormatted;
  final String nomorStr;
  final String nomorSip;
  final String jamMulai;
  final String jamSelesai;

  const DoctorModel({
    String? uid,
    String? id,
    this.role = 'doctor',
    required this.name,
    String? specialist,
    String? speciality,
    double? rating,
    bool? isOnline,
    String? imageUrl,
    String? photoUrl,
    String? photo,
    int? experienceYears,
    int? experience,
    int? patientCount,
    int? reviewCount,
    String? hospital,
    String? practicePlace,
    String? biography,
    String? about,
    this.email = '',
    this.phone = '',
    this.consultationFee = 50000,
    this.consultationFeeFormatted = 'Rp 50.000',
    String? schedules,
    String? schedule,
    List<String>? todaySchedule,
    List<String>? availableHours,
    this.availableDays = const [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat'
    ],
    this.isActive = true,
    String? nomorStr,
    String? nomorSip,
    String? jamMulai,
    String? jamSelesai,
  })  : uid = uid ?? id ?? '',
        id = id ?? uid ?? '',
        specialist =
            specialist ?? speciality ?? 'Sp. Orthopaedi & Traumatologi',
        imageUrl = imageUrl ??
            photoUrl ??
            photo ??
            'https://images.unsplash.com/photo-1622253692010-333f2da6031d?auto=format&fit=crop&w=400&q=80',
        rating = rating ?? 4.9,
        isOnline = isOnline ?? false,
        experienceYears = experienceYears ?? experience ?? 8,
        patientCount = patientCount ?? reviewCount ?? 120,
        reviewCount = reviewCount ?? patientCount ?? 120,
        hospital = hospital ?? practicePlace ?? 'RS. Hayati II',
        biography = biography ??
            about ??
            'Dokter spesialis orthopedi yang berfokus pada pencegahan, diagnosis, dan penanganan gangguan tulang, termasuk osteoporosis.',
        schedules = schedules ?? schedule ?? 'Senin - Jumat, 08.00 - 16.00',
        todaySchedule = availableHours ??
            todaySchedule ??
            const ['08.00', '13.00', '16.00'],
        nomorStr = nomorStr ?? 'STR/001234/2020',
        nomorSip = nomorSip ?? 'SIP/445/2020',
        jamMulai = jamMulai ?? '08.00',
        jamSelesai = jamSelesai ?? '16.00';

  // ===========================================================================
  // ALIAS GETTER UNTUK KONSISTENSI DUA ARAH (ADMIN & PASIEN)
  // ===========================================================================

  /// Alias speciality <-> specialist
  String get speciality => specialist;

  /// Alias photo / photoUrl <-> imageUrl
  String get photo => imageUrl;
  String get photoUrl => imageUrl;

  /// Alias about <-> biography
  String get about => biography;

  /// Alias schedule <-> schedules
  String get schedule => schedules;

  /// Alias experience <-> experienceYears
  int get experience => experienceYears;

  /// Alias practicePlace <-> hospital
  String get practicePlace => hospital;

  /// Alias availableHours <-> todaySchedule
  List<String> get availableHours => todaySchedule;

  /// Alias hari_praktik
  List<String> get hariPraktik => availableDays;

  /// Format jam praktik ringkas (contoh: 08.00 - 16.00)
  String get jamPraktikFormatted => '$jamMulai - $jamSelesai';

  /// Format ringkasan hari praktik (contoh: Senin - Jumat atau Senin, Rabu, Jumat)
  String get hariPraktikFormatted {
    if (availableDays.isEmpty) return 'Senin - Jumat';
    if (availableDays.length == 5 &&
        availableDays.contains('Senin') &&
        availableDays.contains('Jumat')) {
      return 'Senin - Jumat';
    }
    return availableDays.join(', ');
  }

  /// Format tarif konsultasi
  String get feeFormatted => consultationFeeFormatted.isNotEmpty
      ? consultationFeeFormatted
      : 'Rp ${consultationFee.toString().replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}';

  // ===========================================================================
  // COPYWITH, TO MAP, & FACTORY CONSTRUCTORS
  // ===========================================================================

  DoctorModel copyWith({
    String? uid,
    String? id,
    String? role,
    String? name,
    String? specialist,
    String? speciality,
    double? rating,
    bool? isOnline,
    String? imageUrl,
    String? photoUrl,
    String? photo,
    int? experienceYears,
    int? experience,
    int? patientCount,
    int? reviewCount,
    String? hospital,
    String? practicePlace,
    String? biography,
    String? about,
    String? email,
    String? phone,
    int? consultationFee,
    String? consultationFeeFormatted,
    String? schedules,
    String? schedule,
    List<String>? todaySchedule,
    List<String>? availableHours,
    List<String>? availableDays,
    bool? isActive,
    String? nomorStr,
    String? nomorSip,
    String? jamMulai,
    String? jamSelesai,
  }) {
    final resolvedUid = uid ?? id ?? this.uid;
    return DoctorModel(
      uid: resolvedUid,
      id: resolvedUid,
      role: role ?? this.role,
      name: name ?? this.name,
      specialist: specialist ?? speciality ?? this.specialist,
      rating: rating ?? this.rating,
      isOnline: isOnline ?? this.isOnline,
      imageUrl: imageUrl ?? photoUrl ?? photo ?? this.imageUrl,
      experienceYears: experienceYears ?? experience ?? this.experienceYears,
      patientCount: patientCount ?? this.patientCount,
      reviewCount: reviewCount ?? this.reviewCount,
      hospital: hospital ?? practicePlace ?? this.hospital,
      biography: biography ?? about ?? this.biography,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      consultationFee: consultationFee ?? this.consultationFee,
      consultationFeeFormatted:
          consultationFeeFormatted ?? this.consultationFeeFormatted,
      schedules: schedules ?? schedule ?? this.schedules,
      todaySchedule: availableHours ?? todaySchedule ?? this.todaySchedule,
      availableDays: availableDays ?? this.availableDays,
      isActive: isActive ?? this.isActive,
      nomorStr: nomorStr ?? this.nomorStr,
      nomorSip: nomorSip ?? this.nomorSip,
      jamMulai: jamMulai ?? this.jamMulai,
      jamSelesai: jamSelesai ?? this.jamSelesai,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'id': id,
      'role': role,
      'nama': name,
      'name': name,
      'foto': imageUrl,
      'photoUrl': imageUrl,
      'imageUrl': imageUrl,
      'photo': imageUrl,
      'spesialis': specialist,
      'specialist': specialist,
      'speciality': specialist,
      'rumah_sakit': hospital,
      'hospital': hospital,
      'practicePlace': hospital,
      'pengalaman': experienceYears,
      'experienceYears': experienceYears,
      'experience': experienceYears,
      'nomorSTR': nomorStr,
      'nomor_str': nomorStr,
      'nomorStr': nomorStr,
      'nomorSIP': nomorSip,
      'nomor_sip': nomorSip,
      'nomorSip': nomorSip,
      'hari_praktik': availableDays,
      'availableDays': availableDays,
      'jam_mulai': jamMulai,
      'jamMulai': jamMulai,
      'jam_selesai': jamSelesai,
      'jamSelesai': jamSelesai,
      'deskripsi': biography,
      'biography': biography,
      'about': biography,
      'schedules': schedules,
      'schedule': schedules,
      'todaySchedule': todaySchedule,
      'availableHours': todaySchedule,
      'rating': rating,
      'isOnline': isOnline,
      'patientCount': patientCount,
      'reviewCount': reviewCount,
      'email': email,
      'phone': phone,
      'consultationFee': consultationFee,
      'consultationFeeFormatted': consultationFeeFormatted,
      'isActive': isActive,
    };
  }

  factory DoctorModel.fromMap(String id, Map<String, dynamic> map) {
    final resolvedUid =
        (map['uid'] as String?)?.trim().isNotEmpty == true
            ? (map['uid'] as String).trim()
            : id;

    final rawScheduleMap =
        map['schedule'] is Map ? map['schedule'] as Map : null;

    List<String> daysFromScheduleMap() {
      final rawRepeat = rawScheduleMap?['repeatDays'];
      if (rawRepeat is! List) return const [];
      const dayNames = [
        'Senin',
        'Selasa',
        'Rabu',
        'Kamis',
        'Jumat',
        'Sabtu',
        'Minggu',
      ];
      return rawRepeat
          .map((e) => int.tryParse(e.toString()) ?? 0)
          .where((d) => d >= 1 && d <= 7)
          .map((d) => dayNames[d - 1])
          .toList();
    }

    final mapDays = daysFromScheduleMap();
    final days = (map['hari_praktik'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        (map['availableDays'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        (mapDays.isNotEmpty
            ? mapDays
            : const ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat']);

    final jMulai = (map['jam_mulai'] as String? ??
            map['jamMulai'] as String? ??
            rawScheduleMap?['startTime']?.toString().replaceAll(':', '.') ??
            '08.00')
        .trim();
    final jSelesai = (map['jam_selesai'] as String? ??
            map['jamSelesai'] as String? ??
            rawScheduleMap?['endTime']?.toString().replaceAll(':', '.') ??
            '16.00')
        .trim();

    String resolveImageUrl() {
      for (final candidate in [
        map['photoUrl'],
        map['imageUrl'],
        map['foto'],
        map['photo'],
        map['avatarUrl'],
      ]) {
        final v = candidate?.toString().trim() ?? '';
        if (v.isNotEmpty) return v;
      }
      return 'https://images.unsplash.com/photo-1622253692010-333f2da6031d?auto=format&fit=crop&w=400&q=80';
    }

    return DoctorModel(
      uid: resolvedUid,
      id: resolvedUid,
      role: (map['role'] as String?)?.trim().isNotEmpty == true
          ? (map['role'] as String).trim()
          : 'doctor',
      name: (map['nama'] as String? ?? map['name'] as String? ?? '').trim(),
      specialist: (map['spesialis'] as String? ??
              map['specialist'] as String? ??
              map['speciality'] as String? ??
              'Sp. Orthopaedi & Traumatologi')
          .trim(),
      imageUrl: resolveImageUrl(),
      rating: (map['rating'] as num?)?.toDouble() ?? 4.9,
      isOnline: map['isOnline'] as bool? ?? false,
      experienceYears: (map['pengalaman'] as num? ??
              map['experienceYears'] as num? ??
              map['experience'] as num? ??
              10)
          .toInt(),
      patientCount: (map['patientCount'] as num? ??
              map['reviewCount'] as num? ??
              120)
          .toInt(),
      reviewCount: (map['reviewCount'] as num? ??
              map['patientCount'] as num? ??
              120)
          .toInt(),
      hospital: (map['rumah_sakit'] as String? ??
              map['hospital'] as String? ??
              map['practicePlace'] as String? ??
              'RS. Hayati II')
          .trim(),
      biography: (map['deskripsi'] as String? ??
              map['biography'] as String? ??
              map['about'] as String? ??
              'Dokter spesialis orthopedi yang berfokus pada pencegahan, diagnosis, dan penanganan gangguan tulang, termasuk osteoporosis.')
          .trim(),
      email: (map['email'] as String? ?? '').trim(),
      phone: (map['phone'] as String? ?? '').trim(),
      consultationFee: (map['consultationFee'] as num?)?.toInt() ?? 50000,
      consultationFeeFormatted:
          (map['consultationFeeFormatted'] as String? ?? 'Rp 50.000').trim(),
      schedules: (map['schedules'] is String
              ? map['schedules'] as String
              : (map['schedule'] is String
                  ? map['schedule'] as String
                  : '${days.join(', ')}, $jMulai - $jSelesai'))
          .trim(),
      todaySchedule: (map['todaySchedule'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          (map['availableHours'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const ['08.00', '13.00', '16.00'],
      availableDays: days,
      isActive: map['isActive'] as bool? ?? true,
      nomorStr: (map['nomorSTR'] as String? ??
              map['nomor_str'] as String? ??
              map['nomorStr'] as String? ??
              'STR/001234/2020')
          .trim(),
      nomorSip: (map['nomorSIP'] as String? ??
              map['nomor_sip'] as String? ??
              map['nomorSip'] as String? ??
              'SIP/445/2020')
          .trim(),
      jamMulai: jMulai,
      jamSelesai: jSelesai,
    );
  }

  factory DoctorModel.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    return DoctorModel.fromMap(doc.id, data);
  }
}

/// Type alias untuk mempertahankan kompatibilitas kode dokter yang lama
typedef Doctor = DoctorModel;
