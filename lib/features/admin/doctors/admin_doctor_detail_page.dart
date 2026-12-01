import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../models/doctor_model.dart';
import '../../../services/doctor_repository.dart';
import '../widgets/admin_bottom_navigation_bar.dart';
import 'edit_doctor_page.dart';

/// Palet warna tema Detail Dokter Admin: Sesuai Identitas Visual Osteo & Referensi Screenshot
class _DetailDoctorColors {
  static const Color primaryYellow = Color(0xFFF7C948);
  static const Color softButterYellow = Color(0xFFFFF9E5);
  static const Color badgeYellowBg = Color(0xFFFFF7D6);
  static const Color amberDark = Color(0xFFD97706);
  static const Color amberText = Color(0xFFB45309);

  static const Color background = Colors.white;
  static const Color cardSurface = Colors.white;
  static const Color cardBorder = Color(0xFFF1F5F9);
  static const Color dividerColor = Color(0xFFF8FAFC);

  static const Color textMain = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMuted = Color(0xFF94A3B8);

  static const Color deleteRed = Color(0xFFEF4444);
}

/// Halaman Detail Dokter (Admin) sesuai desain screenshot referensi
class AdminDoctorDetailPage extends StatelessWidget {
  final DoctorModel doctor;

  const AdminDoctorDetailPage({
    super.key,
    required this.doctor,
  });

  Future<void> _makePhoneCall(BuildContext context, String phone) async {
    final cleanPhone = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleanPhone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nomor telepon dokter belum tersedia.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    final uri = Uri.parse('tel:$cleanPhone');
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri);
      }
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak dapat melakukan panggilan.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDelete(BuildContext context, DoctorModel doc) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        title: const Text(
          'Hapus Data Dokter?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: _DetailDoctorColors.textMain,
          ),
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus data "${doc.name}" dari sistem Osteo? Tindakan ini tidak dapat dibatalkan.',
          style: const TextStyle(
            fontSize: 13.5,
            color: _DetailDoctorColors.textSecondary,
            height: 1.45,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: _DetailDoctorColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _DetailDoctorColors.deleteRed,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Hapus',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      try {
        await DoctorRepository().deleteDoctor(doc.id);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Dokter "${doc.name}" berhasil dihapus.'),
              backgroundColor: const Color(0xFF16A34A),
              behavior: SnackBarBehavior.floating,
            ),
          );
          Navigator.pop(context);
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal menghapus dokter: $e'),
              backgroundColor: _DetailDoctorColors.deleteRed,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: DoctorRepository(),
      builder: (context, _) {
        final currentDoctor =
            DoctorRepository().getDoctorById(doctor.id) ?? doctor;

        return Scaffold(
          backgroundColor: _DetailDoctorColors.background,
          appBar: AppBar(
            backgroundColor: _DetailDoctorColors.background,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: _DetailDoctorColors.textMain,
                size: 22,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            title: const Text(
              'Detail Dokter',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: _DetailDoctorColors.textMain,
                letterSpacing: -0.3,
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFE2E8F0),
                      width: 1.2,
                    ),
                  ),
                  child: IconButton(
                    icon: const Icon(
                      Icons.phone_outlined,
                      size: 18,
                      color: _DetailDoctorColors.textMain,
                    ),
                    onPressed: () => _makePhoneCall(context, currentDoctor.phone),
                    padding: EdgeInsets.zero,
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),

                  // 1. Header Profil Dokter: Foto, Nama, Spesialis, Rumah Sakit
                  _buildDoctorProfileHeader(currentDoctor),
                  const SizedBox(height: 20),

                  // 2. Baris 3 Kartu Metrik (Pengalaman, Rating, Jadwal)
                  _buildMetricCardsRow(currentDoctor),
                  const SizedBox(height: 24),

                  // 3. Section "Informasi Dokter"
                  const Text(
                    'Informasi Dokter',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: _DetailDoctorColors.textMain,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // 4. Card Informasi Dokter (STR, SIP, Deskripsi)
                  _buildDoctorInfoCard(currentDoctor),
                  const SizedBox(height: 28),

                  // 5. Tombol Aksi: Edit Dokter & Hapus Dokter
                  _buildActionButtons(context, currentDoctor),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
          bottomNavigationBar: const AdminBottomNavigationBar(currentIndex: 1),
        );
      },
    );
  }

  // ===========================================================================
  // 1. PROFIL DOKTER HEADER (Sesuai Screenshot Referensi)
  // ===========================================================================
  Widget _buildDoctorProfileHeader(DoctorModel doc) {
    return Column(
      children: [
        // Foto Dokter Besar dengan Border Halus
        Center(
          child: Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: _DetailDoctorColors.primaryYellow,
                width: 2.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: _DetailDoctorColors.primaryYellow.withValues(alpha: 0.18),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipOval(
              child: _buildDoctorAvatarImage(doc.imageUrl),
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Badge Spesialisasi Kuning Butter (Sesuai Referensi)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: _DetailDoctorColors.badgeYellowBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFFDE68A),
              width: 1,
            ),
          ),
          child: Text(
            doc.specialist,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: _DetailDoctorColors.amberText,
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Nama Dokter
        Text(
          doc.name,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w900,
            color: _DetailDoctorColors.textMain,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 8),

        // Rumah Sakit / Tempat Praktik
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.local_hospital_outlined,
                size: 15,
                color: _DetailDoctorColors.textSecondary,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    doc.hospital,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _DetailDoctorColors.textMain,
                    ),
                  ),
                  const Text(
                    'Poli Ortopedi & Kesehatan Tulang',
                    style: TextStyle(
                      fontSize: 11,
                      color: _DetailDoctorColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ===========================================================================
  // 2. TIGA KARTU METRIK: Pengalaman, Rating, & Jadwal Praktik
  // ===========================================================================
  Widget _buildMetricCardsRow(DoctorModel doc) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Pengalaman
          Expanded(
            child: _buildMetricItem(
              icon: Icons.work_outline_rounded,
              title: '${doc.experienceYears} Tahun',
              subtitle: 'Pengalaman',
            ),
          ),
          const SizedBox(width: 10),

          // 2. Rating & Ulasan
          Expanded(
            child: _buildMetricItem(
              icon: Icons.star_outline_rounded,
              title: '${doc.rating}'.replaceAll('.', ','),
              subtitle: '(${doc.reviewCount} Ulasan)',
            ),
          ),
          const SizedBox(width: 10),

          // 3. Jadwal Praktik
          Expanded(
            child: _buildMetricItem(
              icon: Icons.calendar_today_outlined,
              title: doc.hariPraktikFormatted,
              subtitle: doc.jamPraktikFormatted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricItem({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _DetailDoctorColors.cardBorder,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 22,
            color: _DetailDoctorColors.primaryYellow,
          ),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: _DetailDoctorColors.textMain,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w500,
              color: _DetailDoctorColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3. CARD INFORMASI DOKTER (Nomor STR, Nomor SIP, Deskripsi)
  // ===========================================================================
  Widget _buildDoctorInfoCard(DoctorModel doc) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _DetailDoctorColors.cardBorder,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.035),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Item 1: Nomor STR
            Row(
              children: [
                const Icon(
                  Icons.description_outlined,
                  size: 20,
                  color: _DetailDoctorColors.textMain,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  flex: 2,
                  child: Text(
                    'Nomor STR',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _DetailDoctorColors.textMain,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Text(
                    doc.nomorStr.isNotEmpty
                        ? doc.nomorStr
                        : 'STR/001234/2020',
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _DetailDoctorColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1, color: _DetailDoctorColors.dividerColor),
            ),

            // Item 2: Nomor SIP
            Row(
              children: [
                const Icon(
                  Icons.description_outlined,
                  size: 20,
                  color: _DetailDoctorColors.textMain,
                ),
                const SizedBox(width: 12),
                const Expanded(
                  flex: 2,
                  child: Text(
                    'Nomor SIP',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _DetailDoctorColors.textMain,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Text(
                    doc.nomorSip.isNotEmpty ? doc.nomorSip : 'SIP/445/2020',
                    textAlign: TextAlign.end,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _DetailDoctorColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1, color: _DetailDoctorColors.dividerColor),
            ),

            // Item 3: Deskripsi
            Row(
              children: const [
                Icon(
                  Icons.info_outline_rounded,
                  size: 20,
                  color: _DetailDoctorColors.textMain,
                ),
                SizedBox(width: 12),
                Text(
                  'Deskripsi',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _DetailDoctorColors.textMain,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              doc.biography.isNotEmpty
                  ? doc.biography
                  : 'Dokter spesialis orthopedi yang berfokus pada pencegahan, diagnosis, dan penanganan gangguan tulang, termasuk osteoporosis.',
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFF475569),
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 4. TOMBOL AKSI: Edit Dokter (Outlined) & Hapus Dokter (Kuning/Merah Sesuai Desain)
  // ===========================================================================
  Widget _buildActionButtons(BuildContext context, DoctorModel doc) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Tombol Edit Dokter
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: OutlinedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => EditDoctorPage(doctor: doc),
                    ),
                  );
                },
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  side: const BorderSide(
                    color: _DetailDoctorColors.primaryYellow,
                    width: 1.4,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: _DetailDoctorColors.amberDark,
                    ),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Edit Dokter',
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: _DetailDoctorColors.textMain,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Tombol Hapus Dokter (Kuning Butter sesuai screenshot)
          Expanded(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: ElevatedButton(
                onPressed: () => _confirmDelete(context, doc),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _DetailDoctorColors.primaryYellow,
                  foregroundColor: _DetailDoctorColors.textMain,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: _DetailDoctorColors.textMain,
                    ),
                    SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Hapus Dokter',
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: _DetailDoctorColors.textMain,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDoctorAvatarImage(String imageUrl) {
    if (imageUrl.startsWith('http://') || imageUrl.startsWith('https://')) {
      return Image.network(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => Image.asset(
          'assets/images/doctors/dr1.jpg',
          fit: BoxFit.cover,
        ),
      );
    }
    final path = (imageUrl.isNotEmpty && imageUrl.startsWith('assets/'))
        ? imageUrl
        : 'assets/images/doctors/dr1.jpg';
    return Image.asset(
      path,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Image.asset(
        'assets/images/doctors/dr1.jpg',
        fit: BoxFit.cover,
      ),
    );
  }

  Widget _buildFallbackAvatar() {
    return Container(
      color: const Color(0xFFF1F5F9),
      child: const Center(
        child: Icon(
          Icons.person_rounded,
          size: 48,
          color: Color(0xFF94A3B8),
        ),
      ),
    );
  }
}
