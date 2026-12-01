import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../models/doctor_model.dart';
import '../../../services/doctor_repository.dart';
import '../doctors/add_doctor_page.dart';
import '../doctors/admin_doctor_detail_page.dart';
import '../doctors/edit_doctor_page.dart';
import '../widgets/admin_bottom_navigation_bar.dart';

/// Palet warna tema Admin Kelola Dokter Osteo: Modern, Clean, & Premium
class _AdminDoctorColors {
  static const Color primaryYellow = Color(0xFFF7C948);
  static const Color softButterYellow = Color(0xFFFFF9E5);
  static const Color yellowCardBg = Color(0xFFFFF7D6);
  static const Color yellowBorder = Color(0xFFFDE68A);
  static const Color amberDark = Color(0xFFD97706);

  static const Color background = Color(0xFFFAF9F5);
  static const Color cardSurface = Colors.white;
  static const Color cardBorder = Color(0xFFF1F5F9);
  static const Color searchBorder = Color(0xFFE2E8F0);

  static const Color textMain = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMuted = Color(0xFF94A3B8);

  static const Color activeGreen = Color(0xFF16A34A);
  static const Color activeGreenBg = Color(0xFFDCFCE7);
  static const Color inactiveRed = Color(0xFFDC2626);
  static const Color inactiveRedBg = Color(0xFFFEE2E2);

  static const Color editIcon = Color(0xFF1E293B);
  static const Color deleteIcon = Color(0xFFEF4444);
}

/// Halaman Kelola Dokter untuk POV Admin
class AdminDoctorListPage extends StatefulWidget {
  const AdminDoctorListPage({super.key});

  @override
  State<AdminDoctorListPage> createState() => _AdminDoctorListPageState();
}

class _AdminDoctorListPageState extends State<AdminDoctorListPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    DoctorRepository().ensureListener();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmDeleteDoctor(
    BuildContext context,
    DoctorModel doctor,
  ) async {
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
            color: _AdminDoctorColors.textMain,
          ),
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus "${doctor.name}"? Data konsultasi dokter ini akan dinonaktifkan.',
          style: const TextStyle(
            fontSize: 13.5,
            color: _AdminDoctorColors.textSecondary,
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
                color: _AdminDoctorColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _AdminDoctorColors.deleteIcon,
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

    if (confirmed == true && mounted) {
      try {
        await DoctorRepository().deleteDoctor(doctor.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Data "${doctor.name}" berhasil dihapus.'),
              backgroundColor: _AdminDoctorColors.activeGreen,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal menghapus dokter: $e'),
              backgroundColor: _AdminDoctorColors.deleteIcon,
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = DoctorRepository();

    return Scaffold(
      backgroundColor: _AdminDoctorColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header & Search Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Row Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              width: 4,
                              height: 20,
                              decoration: BoxDecoration(
                                color: _AdminDoctorColors.primaryYellow,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Kelola Dokter',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: _AdminDoctorColors.textMain,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        flex: 0,
                        child: AnimatedBuilder(
                          animation: repo,
                          builder: (context, _) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _AdminDoctorColors.cardBorder,
                                  width: 1.2,
                                ),
                              ),
                              child: Text(
                                '${repo.activeCount} Dokter',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: _AdminDoctorColors.textSecondary,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Kelola profil, jadwal praktik, dan spesialisasi dokter',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: _AdminDoctorColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Search Bar Input
                  Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _AdminDoctorColors.cardBorder,
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF1E293B).withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: _AdminDoctorColors.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: _AdminDoctorColors.textMain,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Cari dokter atau spesialisasi...',
                              hintStyle: TextStyle(
                                fontSize: 13,
                                color: _AdminDoctorColors.textMuted,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                        if (_searchQuery.isNotEmpty)
                          GestureDetector(
                            onTap: () => _searchController.clear(),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: _AdminDoctorColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Tombol Tambah Dokter (Butter Yellow Pill)
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: double.infinity,
                      minHeight: 46,
                    ),
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AddDoctorPage(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _AdminDoctorColors.primaryYellow,
                        foregroundColor: _AdminDoctorColors.textMain,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_rounded, size: 20),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Tambah Dokter Baru',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),

            // Daftar Card Dokter
            Expanded(
              child: AnimatedBuilder(
                animation: repo,
                builder: (context, _) {
                  // Hanya tampilkan dokter yang aktif (isActive == true).
                  // Dokter yang dihapus (isActive: false) tidak muncul di list.
                  final activeDoctors = repo.activeDoctors;
                  final filtered = _searchQuery.isEmpty
                      ? activeDoctors
                      : activeDoctors.where((d) {
                          return d.name.toLowerCase().contains(_searchQuery) ||
                              d.specialist.toLowerCase().contains(_searchQuery) ||
                              d.hospital.toLowerCase().contains(_searchQuery);
                        }).toList();

                  if (filtered.isEmpty) {
                    return Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 16,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.person_search_rounded,
                                  size: 36,
                                  color: _AdminDoctorColors.textMuted,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Tidak ada data dokter ditemukan',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: _AdminDoctorColors.textMain,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Coba kata kunci lain atau tambahkan dokter baru',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: _AdminDoctorColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final doctor = filtered[index];
                      return _buildDoctorCard(context, doctor);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AdminBottomNavigationBar(currentIndex: 1),
    );
  }

  // ===========================================================================
  // MODERN DOCTOR CARD: Foto, Nama, Spesialis, Status Online, Tombol Navigasi
  // ===========================================================================
  Widget _buildDoctorCard(BuildContext context, DoctorModel doctor) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _AdminDoctorColors.cardBorder,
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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          // Saat card ditekan buka halaman Detail Dokter
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AdminDoctorDetailPage(doctor: doctor),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                // 1. Foto Dokter
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: _AdminDoctorColors.yellowBorder,
                      width: 1.8,
                    ),
                  ),
                  child: ClipOval(
                    child: _buildDoctorAvatarImage(doctor.imageUrl),
                  ),
                ),
                const SizedBox(width: 14),

                // 2. Info Dokter
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doctor.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: _AdminDoctorColors.textMain,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        doctor.specialist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: _AdminDoctorColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Info Rumah Sakit / Tempat Praktik
                      Row(
                        children: [
                          const Icon(
                            Icons.local_hospital_outlined,
                            size: 13,
                            color: _AdminDoctorColors.amberDark,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              doctor.hospital,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _AdminDoctorColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // 3. Tombol Aksi: Edit, Hapus, & Chevron Detail
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Tombol Edit
                    IconButton(
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: _AdminDoctorColors.editIcon,
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => EditDoctorPage(doctor: doctor),
                          ),
                        );
                      },
                      tooltip: 'Edit Dokter',
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(6),
                    ),
                    const SizedBox(width: 4),

                    // Tombol Hapus
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: _AdminDoctorColors.deleteIcon,
                      ),
                      onPressed: () => _confirmDeleteDoctor(context, doctor),
                      tooltip: 'Hapus Dokter',
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(6),
                    ),
                    const SizedBox(width: 4),

                    // Ikon Panah Navigasi
                    const Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: _AdminDoctorColors.textSecondary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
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
          size: 32,
          color: Color(0xFF94A3B8),
        ),
      ),
    );
  }
}
