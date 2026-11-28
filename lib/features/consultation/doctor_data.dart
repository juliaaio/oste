import 'package:oste/models/doctor_model.dart';
import 'package:oste/services/doctor_repository.dart';

/// Data dokter tidak lagi menggunakan data dummy statis (`doc_1`, `doc_2`, dst.).
/// Seluruh data dokter diambil secara realtime dari Firestore koleksi `users`
/// dengan filter `role == "doctor"` dan `isActive == true`.
const List<DoctorModel> initialDoctorList = [];

/// Getter dokter aktif yang terhubung langsung ke single source of truth [DoctorRepository].
/// Pasien hanya melihat dokter yang berstatus aktif (`isActive == true`).
List<DoctorModel> get doctorList => DoctorRepository().activeDoctors;
