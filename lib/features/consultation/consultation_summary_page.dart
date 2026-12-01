import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:oste/core/widgets/doctor_avatar_image.dart';
import 'package:oste/features/consultation/chat_page.dart';
import 'package:oste/features/dashboard/dashboard_page.dart';
import 'package:oste/models/chat_message.dart';
import 'package:oste/models/consultation_history_model.dart';
import 'package:oste/models/doctor_model.dart';
import 'package:oste/services/consultation_history_service.dart';
import 'package:oste/services/user_service.dart';

/// Halaman Ringkasan Konsultasi Medis Reusable
/// Dapat menampilkan riwayat yang tersimpan (Read-Only) atau hasil konsultasi baru
class ConsultationSummaryPage extends StatefulWidget {
  final Doctor? doctor;
  final List<ChatMessage>? messages;
  final ConsultationHistory? consultation;
  final bool isDoctorPOV;

  const ConsultationSummaryPage({
    super.key,
    this.doctor,
    this.messages,
    this.consultation,
    this.isDoctorPOV = false,
  }) : assert(consultation != null || doctor != null,
            'Harus menyertakan consultation atau doctor');

  @override
  State<ConsultationSummaryPage> createState() =>
      _ConsultationSummaryPageState();
}

class _ConsultationSummaryPageState extends State<ConsultationSummaryPage> {
  late final Doctor _doctor;
  late final String _date;
  late final String _time;
  late final String _diagnosis;
  late final String _doctorRecommendation;
  late final String _nutritionRecommendation;
  late final String _doctorNotes;
  late final String _followUpAdvice;
  late final String _summary;
  late final List<ChatMessage> _messages;
  late final bool _isFromExistingRecord;

  /// NORM pasien — hanya diisi saat isDoctorPOV dan ada consultation.patientId
  String _patientNorm = '';

  @override
  void initState() {
    super.initState();

    if (widget.consultation != null) {
      final c = widget.consultation!;
      _doctor = c.doctor;
      _date = c.date;
      _time = c.time;
      _diagnosis = c.diagnosis;
      _doctorRecommendation = c.doctorRecommendation;
      _nutritionRecommendation = c.nutritionRecommendation;
      _doctorNotes = c.doctorNotes;
      _followUpAdvice = c.followUpAdvice;
      _summary = c.summary;
      _messages = c.messages;
      _isFromExistingRecord = true;

      // Ambil NORM pasien dari Firestore untuk tampilan POV dokter
      if (widget.isDoctorPOV) {
        final pid = c.patientId;
        if (pid.isNotEmpty) {
          FirebaseFirestore.instance.collection('users').doc(pid).get().then((doc) {
            if (mounted) {
              setState(() {
                _patientNorm = doc.data()?['norm']?.toString() ?? '';
              });
            }
          }).catchError((_) {});
        }
      }
    } else {
      _doctor = widget.doctor!;
      _messages = widget.messages ?? [];
      _isFromExistingRecord = false;

      final now = DateTime.now();
      _date = _formatDateIndonesian(now);
      _time = _formatTimeIndonesian(now);

      _diagnosis =
          'Indikasi Osteoporosis Ringan dengan Penurunan Densitas Tulang Lumbar';
      _doctorRecommendation =
          '• Latihan fisik beban ringan (jalan santai/senam tulang) 30 menit setiap hari.\n• Hindari mengangkat beban berat secara mendadak dan posisi bungkuk berlebih.\n• Lakukan pemeriksaan kepadatan tulang (BMD scan) berkala jika keluhan berlanjut.';
      _nutritionRecommendation =
          '• Penuhi asupan kalsium 1.000 - 1.200 mg per hari (susu rendah lemak, yogurt, brokoli, tahu/tempe).\n• Asupan Vitamin D3 1.000 IU/hari & berjemur sinar matahari pagi 15-20 menit.\n• Batasi konsumsi kafein, garam berlebih, dan minuman berkarbonasi.';
      _doctorNotes =
          'Sesi konsultasi berjalan dengan baik. Pasien disarankan menjaga postur ergonomis saat beraktivitas dan rutin memantau asupan kalsium.';
      _followUpAdvice =
          '• Lakukan kontrol berkala atau evaluasi lanjutan dalam 1-3 bulan ke depan.\n• Segera kunjungi fasilitas kesehatan jika mengalami nyeri tulang/sendi akut atau pembengkakan.';
      _summary =
          'Konsultasi kesehatan tulang dan edukasi pencegahan osteoporosis.';
    }
  }

  String _formatDateIndonesian(DateTime dt) {
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  String _formatTimeIndonesian(DateTime dt) {
    final hour = dt.hour.toString().padLeft(2, '0');
    final minute = dt.minute.toString().padLeft(2, '0');
    return '$hour:$minute WIB';
  }

  void _handleBackToDashboard() {
    // Jika merupakan konsultasi baru, otomatis simpan ke ConsultationHistoryService & Firestore
    if (!_isFromExistingRecord) {
      final currentUid = FirebaseAuth.instance.currentUser?.uid ??
          UserService().currentUser?.uid ??
          '';
      final currentUserName = UserService().currentUser?.name ?? '';
      final currentNorm = UserService().currentUser?.norm ?? '';
      final now = DateTime.now();

      final newHistory = ConsultationHistory(
        id: 'hist_${now.millisecondsSinceEpoch}',
        doctor: _doctor,
        date: _date,
        time: _time,
        summary: _summary,
        diagnosis: _diagnosis,
        doctorNotes: _doctorNotes,
        doctorRecommendation: _doctorRecommendation,
        nutritionRecommendation: _nutritionRecommendation,
        followUpAdvice: _followUpAdvice,
        messages: _messages,
        patientId: currentUid,
        patientName: currentUserName,
        patientNorm: currentNorm,
        createdAt: now,
        completedAt: now,
      );

      ConsultationHistoryService().addConsultation(newHistory);
    }

    // Kembali ke Dashboard
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => const DashboardPage(),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: Color(0xFF1E293B),
            size: 24,
          ),
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              _handleBackToDashboard();
            }
          },
        ),
        centerTitle: true,
        title: const Text(
          'Ringkasan Konsultasi',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Color(0xFF1E293B),
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),

                    // Kartu Info Dokter/Pasien & Waktu Konsultasi
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFFF1F5F9),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color:
                                const Color(0xFF0F172A).withValues(alpha: 0.04),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          if (widget.isDoctorPOV &&
                              widget.consultation != null) ...[
                            Row(
                              children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(0xFFFEF3C7),
                                    border: Border.all(
                                      color: const Color(0xFFFDE68A),
                                      width: 1,
                                    ),
                                  ),
                                  child: ClipOval(
                                    child: widget.consultation!.patientPhoto
                                            .isNotEmpty
                                        ? Image.network(
                                            widget.consultation!.patientPhoto,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                Center(
                                              child: Text(
                                                (widget.consultation!
                                                            .patientName
                                                            .isNotEmpty
                                                        ? widget.consultation!
                                                            .patientName[0]
                                                        : 'P')
                                                    .toUpperCase(),
                                                style: const TextStyle(
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.w800,
                                                  color: Color(0xFFB45309),
                                                ),
                                              ),
                                            ),
                                          )
                                        : Center(
                                            child: Text(
                                              (widget.consultation!.patientName
                                                          .isNotEmpty
                                                      ? widget.consultation!
                                                          .patientName[0]
                                                      : 'P')
                                                  .toUpperCase(),
                                              style: const TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFFB45309),
                                              ),
                                            ),
                                          ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.consultation!.patientName
                                                .isNotEmpty
                                            ? widget.consultation!.patientName
                                            : 'Pasien',
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF1E293B),
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      const Text(
                                        'Pasien OsteoCare',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                      if (_patientNorm.isNotEmpty) ...[
                                        const SizedBox(height: 3),
                                        Text(
                                          'No. RM: $_patientNorm',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            color: Color(0xFF94A3B8),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ] else ...[
                            Row(
                              children: [
                                Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(0xFFF1F5F9),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                      width: 1,
                                    ),
                                  ),
                                  child: ClipOval(
                                    child: DoctorAvatarImage(
                                      imageUrl: _doctor.imageUrl,
                                      doctorId: _doctor.uid.isNotEmpty
                                          ? _doctor.uid
                                          : _doctor.id,
                                      width: 54,
                                      height: 54,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _doctor.name,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF1E293B),
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _doctor.specialist,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        _doctor.hospital,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 14),
                          const Divider(
                            color: Color(0xFFF1F5F9),
                            thickness: 1,
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 12,
                              runSpacing: 6,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.calendar_today_rounded,
                                      size: 14,
                                      color: Color(0xFFF59E0B),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        _date,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF475569),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.access_time_rounded,
                                      size: 14,
                                      color: Color(0xFF94A3B8),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        _time,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: Color(0xFF94A3B8),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          if (widget.consultation != null &&
                              (widget.consultation!.soap != null ||
                                  widget.isDoctorPOV)) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                const Icon(
                                  Icons.timer_outlined,
                                  size: 14,
                                  color: Color(0xFF64748B),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Durasi: ${widget.consultation!.durationLabel}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xFF64748B),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    if (widget.consultation?.soap != null) ...[
                      // Seksi SOAP 1: Subjective
                      _buildSoapSectionCard(
                        icon: Icons.chat_bubble_outline_rounded,
                        iconColor: const Color(0xFF3B82F6),
                        iconBgColor: const Color(0xFFEFF6FF),
                        title: 'Subjective (S)',
                        description:
                            'Keterangan yang Anda sampaikan kepada dokter, seperti keluhan, gejala yang dirasakan, atau riwayat kesehatan.',
                        content: Text(
                          widget.consultation!.soap!.subjective,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF1E293B),
                            height: 1.55,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Seksi SOAP 2: Objective
                      _buildSoapSectionCard(
                        icon: Icons.visibility_outlined,
                        iconColor: const Color(0xFFD97706),
                        iconBgColor: Colors.white,
                        title: 'Objective (O)',
                        description:
                            'Hasil pemeriksaan dokter atau data medis yang diperoleh saat konsultasi, seperti hasil pemeriksaan fisik atau pengukuran.',
                        content: Text(
                          widget.consultation!.soap!.objective,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF1E293B),
                            height: 1.55,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Seksi SOAP 3: Assessment
                      _buildSoapSectionCard(
                        icon: Icons.assignment_turned_in_outlined,
                        iconColor: const Color(0xFFE11D48),
                        iconBgColor: const Color(0xFFFFE4E6),
                        title: 'Assessment (A)',
                        description:
                            'Kesimpulan dokter mengenai kondisi atau kemungkinan diagnosis berdasarkan keluhan dan hasil pemeriksaan.',
                        content: Text(
                          widget.consultation!.soap!.assessment,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Seksi SOAP 4: Plan
                      _buildSoapSectionCard(
                        icon: Icons.medical_services_outlined,
                        iconColor: const Color(0xFF16A34A),
                        iconBgColor: const Color(0xFFDCFCE7),
                        title: 'Plan (P)',
                        description:
                            'Rencana penanganan yang diberikan dokter, seperti obat, pemeriksaan lanjutan, perubahan gaya hidup, atau jadwal kontrol berikutnya.',
                        content: Text(
                          widget.consultation!.soap!.plan,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF1E293B),
                            height: 1.55,
                          ),
                        ),
                      ),
                    ] else ...[
                      // Seksi 1: Diagnosis Medis (kompatibilitas data lama)
                      _buildSectionCard(
                        icon: Icons.assignment_turned_in_outlined,
                        iconColor: const Color(0xFFE11D48),
                        iconBgColor: const Color(0xFFFFE4E6),
                        title: 'Diagnosis Medis',
                        content: Text(
                          _diagnosis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                            height: 1.45,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Seksi 2: Rekomendasi Dokter
                      _buildSectionCard(
                        icon: Icons.health_and_safety_outlined,
                        iconColor: const Color(0xFF3B82F6),
                        iconBgColor: const Color(0xFFEFF6FF),
                        title: 'Rekomendasi Dokter',
                        content: Text(
                          _doctorRecommendation,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF475569),
                            height: 1.55,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Seksi 3: Rekomendasi Nutrisi
                      _buildSectionCard(
                        icon: Icons.restaurant_outlined,
                        iconColor: const Color(0xFF16A34A),
                        iconBgColor: const Color(0xFFDCFCE7),
                        title: 'Rekomendasi Nutrisi & Pola Hidup',
                        content: Text(
                          _nutritionRecommendation,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF475569),
                            height: 1.55,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Seksi 4: Catatan Dokter
                      _buildSectionCard(
                        icon: Icons.sticky_note_2_outlined,
                        iconColor: const Color(0xFFD97706),
                        iconBgColor: const Color(0xFFFEF3C7),
                        title: 'Catatan Dokter',
                        content: Text(
                          _doctorNotes,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF475569),
                            height: 1.55,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Seksi 5: Saran Tindak Lanjut
                      _buildSectionCard(
                        icon: Icons.event_repeat_outlined,
                        iconColor: const Color(0xFF8B5CF6),
                        iconBgColor: const Color(0xFFF3E8FF),
                        title: 'Saran Tindak Lanjut',
                        content: Text(
                          _followUpAdvice,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            color: Color(0xFF475569),
                            height: 1.55,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),

            // Tombol bawah: "Lihat Riwayat Chat" (jika ada chatId) atau "Kembali Ke Beranda"
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(minHeight: 48),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7C948),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF7C948).withValues(alpha: 0.45),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(24),
                    onTap: (widget.consultation != null &&
                            widget.consultation!.chatId.isNotEmpty)
                        ? () {
                            final c = widget.consultation!;
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChatPage(
                                  doctor: _doctor,
                                  chatId: c.chatId,
                                  patientId: c.patientId.isNotEmpty
                                      ? c.patientId
                                      : null,
                                  patientName: c.patientName.isNotEmpty
                                      ? c.patientName
                                      : null,
                                  isDoctorPOV: widget.isDoctorPOV,
                                  isReadOnly: true,
                                  initialStatus: 'completed',
                                ),
                              ),
                            );
                          }
                        : _handleBackToDashboard,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Center(
                        child: Text(
                          (widget.consultation != null &&
                                  widget.consultation!.chatId.isNotEmpty)
                              ? 'Lihat Riwayat Chat'
                              : 'Kembali Ke Beranda',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1E293B),
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOuterCardContainer({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
    Color borderColor = const Color(0xFFF1F5F9),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0F172A).withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }

  /// Card SOAP dengan pemisahan visual dua card:
  /// 1. Card Penjelasan SOAP (Butter Yellow) untuk arti komponen SOAP
  /// 2. Card Isi Dokter (Putih) untuk catatan hasil konsultasi dokter
  Widget _buildSoapSectionCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required String description,
    required Widget content,
  }) {
    return _buildOuterCardContainer(
      padding: const EdgeInsets.all(14),
      borderColor: const Color(0xFFE2E8F0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Card Penjelasan SOAP (Butter Yellow)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4CC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: const Color(0xFFF7C948),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFF7C948).withValues(alpha: 0.14),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: iconBgColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Icon(
                      icon,
                      size: 18,
                      color: iconColor,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E293B),
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        description,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
                          color: Color(0xFF475569),
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. Card Isi Dokter (Putih)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: const Color(0xFFE2E8F0),
                width: 1.1,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: content,
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required Widget content,
  }) {
    return _buildOuterCardContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconBgColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Icon(
                    icon,
                    size: 18,
                    color: iconColor,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          content,
        ],
      ),
    );
  }
}
