import 'package:flutter/material.dart';
import 'package:oste/features/admin/articles/admin_articles_page.dart';
import 'package:oste/features/admin/chat/admin_doctor_list_page.dart';
import 'package:oste/features/admin/education/admin_education_page.dart';
import 'package:oste/features/admin/widgets/admin_bottom_navigation_bar.dart';
import 'package:oste/services/article_repository.dart';
import 'package:oste/services/article_service.dart';
import 'package:oste/services/chat_service.dart';
import 'package:oste/services/doctor_repository.dart';
import 'package:oste/services/exercise_video_repository.dart';
import 'package:oste/services/user_service.dart';

/// Palet warna tema Admin Osteo: Modern, Clean, & Premium
class _AdminColors {
  static const Color primaryYellow = Color(0xFFF7C948);
  static const Color softButterYellow = Color(0xFFFFF9E5);
  static const Color amberDark = Color(0xFFD97706);
  static const Color yellowCardBg = Color(0xFFFFF7D6);
  static const Color yellowBorder = Color(0xFFFDE68A);

  static const Color background = Color(0xFFFAF9F5);
  static const Color cardSurface = Colors.white;
  static const Color cardBorder = Color(0xFFF1F5F9);
  static const Color searchBorder = Color(0xFFE2E8F0);

  static const Color textMain = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMuted = Color(0xFF94A3B8);

  static const Color badgeGreen = Color(0xFF16A34A);
  static const Color badgeGreenBg = Color(0xFFDCFCE7);
  static const Color badgeBlue = Color(0xFF2563EB);
  static const Color badgeBlueBg = Color(0xFFDBEAFE);
  static const Color badgeOrange = Color(0xFFEA580C);
  static const Color badgeOrangeBg = Color(0xFFFFEDD5);
  static const Color badgePurple = Color(0xFF7C3AED);
  static const Color badgePurpleBg = Color(0xFFF3E8FF);
}

/// Painter logo tulang Osteo miring dengan outline dan fill butter yellow
class _BoneLogoPainter extends CustomPainter {
  final Color outlineColor;
  final Color fillColor;

  const _BoneLogoPainter({
    required this.outlineColor,
    required this.fillColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.save();
    canvas.translate(w * 0.5, h * 0.5);
    canvas.rotate(-0.65);

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;

    final strokePaint = Paint()
      ..color = outlineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final shaftRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset.zero, width: w * 0.54, height: h * 0.28),
      Radius.circular(h * 0.14),
    );

    final leftX = -w * 0.26;
    final rightX = w * 0.26;
    final bumpR = h * 0.17;
    final bumpY = h * 0.12;

    final path = Path()
      ..addRRect(shaftRect)
      ..addOval(
          Rect.fromCircle(center: Offset(leftX, -bumpY), radius: bumpR))
      ..addOval(Rect.fromCircle(center: Offset(leftX, bumpY), radius: bumpR))
      ..addOval(
          Rect.fromCircle(center: Offset(rightX, -bumpY), radius: bumpR))
      ..addOval(Rect.fromCircle(center: Offset(rightX, bumpY), radius: bumpR));

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _BoneLogoPainter oldDelegate) =>
      outlineColor != oldDelegate.outlineColor ||
      fillColor != oldDelegate.fillColor;
}

/// Halaman Dashboard Admin Osteo: Modern, Bersih, & Konsisten dengan POV User
class AdminDashboardPage extends StatefulWidget {
  const AdminDashboardPage({super.key});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  @override
  void initState() {
    super.initState();
    final adminUid = UserService().currentUser?.uid ?? 'admin_osteo';
    ChatService().startListeningPatientConversations(adminUid);
    ArticleService().seedDefaultArticlesIfEmpty();
    DoctorRepository().seedDefaultDoctorsIfEmpty();
    ExerciseVideoRepository().ensureListener();
  }

  @override
  Widget build(BuildContext context) {
    final doctorRepo = DoctorRepository();
    final articleRepo = ArticleRepository();
    final videoRepo = ExerciseVideoRepository();

    return Scaffold(
      backgroundColor: _AdminColors.background,
      body: Stack(
        children: [
          // Background Gradient Halus di Bagian Atas
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 320,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    const Color(0xFFFDE68A).withValues(alpha: 0.35),
                    const Color(0xFFFFF9E5).withValues(alpha: 0.40),
                    _AdminColors.background,
                  ],
                  stops: const [0.0, 0.50, 1.0],
                ),
              ),
            ),
          ),

          // Konten Utama Scrollable
          SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),

                  // 1. Header Bar: Logo Osteo & Profil Admin
                  _buildTopBar(context),
                  const SizedBox(height: 20),

                  // 2. Greeting Card Modern & Elegan
                  _buildGreetingCard(),
                  const SizedBox(height: 22),

                  // 3. Ringkasan Statistik Sistem (4 Summary Cards)
                  _buildSummarySection(doctorRepo, articleRepo, videoRepo),
                  const SizedBox(height: 26),

                  // 4. Menu Pengelolaan Utama
                  _buildManagementSection(context),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const AdminBottomNavigationBar(currentIndex: 0),
    );
  }

  // ===========================================================================
  // 1. TOP BAR: Brand Logo Osteo & Admin Badge
  // ===========================================================================
  Widget _buildTopBar(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: _AdminColors.yellowBorder,
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: _AdminColors.primaryYellow.withValues(alpha: 0.15),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CustomPaint(
                    painter: _BoneLogoPainter(
                      outlineColor: _AdminColors.textMain,
                      fillColor: _AdminColors.primaryYellow,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Osteo',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: _AdminColors.textMain,
                    letterSpacing: -0.4,
                  ),
                ),
                Text(
                  'Portal Manajemen',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _AdminColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),

        // Badge Administrator
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _AdminColors.cardBorder,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.verified_user_rounded,
                size: 15,
                color: _AdminColors.amberDark,
              ),
              SizedBox(width: 5),
              Text(
                'Admin',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _AdminColors.textMain,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // 2. GREETING CARD: Sapaan Hangat & Tanggal
  // ===========================================================================
  Widget _buildGreetingCard() {
    final now = DateTime.now();
    final days = ['Minggu', 'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu'];
    final months = [
      '', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    final dateString = '${days[now.weekday % 7]}, ${now.day} ${months[now.month]} ${now.year}';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: _AdminColors.yellowCardBg,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: _AdminColors.yellowBorder,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.09),
            blurRadius: 18,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Ornamen Lingkaran Halus di Latar Belakang Kanan
          Positioned(
            right: -10,
            bottom: -15,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.4),
              ),
            ),
          ),

          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Chip Tanggal Hari Ini
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _AdminColors.yellowBorder.withValues(alpha: 0.6),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_today_rounded,
                      size: 12,
                      color: _AdminColors.amberDark,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      dateString,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _AdminColors.textMain,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Judul Sapaan
              const Text(
                'Halo, Administrator! 👋',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  color: _AdminColors.textMain,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 6),

              // Deskripsi Singkat
              const Text(
                'Kelola master data dokter, publikasi artikel kesehatan, dan panduan video olahraga terpadu Osteo.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF475569),
                  height: 1.45,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 3. SUMMARY CARDS: 4 Kartu Statistik Terpadu
  // ===========================================================================
  Widget _buildSummarySection(
    DoctorRepository doctorRepo,
    ArticleRepository articleRepo,
    ExerciseVideoRepository videoRepo,
  ) {
    return AnimatedBuilder(
      animation: Listenable.merge([doctorRepo, articleRepo, videoRepo]),
      builder: (context, _) {
        final totalDoctors = doctorRepo.totalCount;
        final totalArticles = articleRepo.totalCount;
        final totalVideos = videoRepo.totalCount;
        final activeDoctors = doctorRepo.activeCount;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Label Section
            const Text(
              'Ringkasan Data',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _AdminColors.textMain,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 12),

            // Grid 2x2 Summary Cards
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    title: 'Total Dokter',
                    value: '$totalDoctors',
                    subtitle: '$activeDoctors Aktif',
                    icon: Icons.medical_services_rounded,
                    iconBg: _AdminColors.badgeBlueBg,
                    iconColor: _AdminColors.badgeBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricCard(
                    title: 'Artikel Medis',
                    value: '$totalArticles',
                    subtitle: 'Terpublikasi',
                    icon: Icons.menu_book_rounded,
                    iconBg: _AdminColors.badgeOrangeBg,
                    iconColor: _AdminColors.badgeOrange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildMetricCard(
                    title: 'Video Olahraga',
                    value: '$totalVideos',
                    subtitle: 'Panduan Aktif',
                    icon: Icons.smart_display_rounded,
                    iconBg: _AdminColors.badgePurpleBg,
                    iconColor: _AdminColors.badgePurple,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildMetricCard(
                    title: 'Status Sistem',
                    value: 'Online',
                    subtitle: 'Sinkron Cloud',
                    icon: Icons.cloud_done_rounded,
                    iconBg: _AdminColors.badgeGreenBg,
                    iconColor: _AdminColors.badgeGreen,
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: _AdminColors.cardBorder,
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: Icon(
                    icon,
                    size: 20,
                    color: iconColor,
                  ),
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: _AdminColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: _AdminColors.textMain,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _AdminColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // 4. MANAGEMENT SECTION: 3 Menu Pengelolaan Utama
  // ===========================================================================
  Widget _buildManagementSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                color: _AdminColors.primaryYellow,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Menu Pengelolaan',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: _AdminColors.textMain,
                letterSpacing: -0.2,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // 1. Kelola Dokter
        _buildActionMenuCard(
          icon: Icons.health_and_safety_rounded,
          iconBg: const Color(0xFFEFF6FF),
          iconColor: const Color(0xFF2563EB),
          title: 'Kelola Dokter',
          subtitle: 'Tambah, edit jadwal, biaya konsultasi, dan pantau status aktif',
          badgeText: 'Konsultasi',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const AdminDoctorListPage(),
              ),
            );
          },
        ),
        const SizedBox(height: 12),

        // 2. Kelola Video Olahraga
        _buildActionMenuCard(
          icon: Icons.ondemand_video_rounded,
          iconBg: const Color(0xFFFEF2F2),
          iconColor: const Color(0xFFDC2626),
          title: 'Kelola Video Olahraga',
          subtitle: 'Kurasi video latihan YouTube untuk pencegahan & penguatan tulang',
          badgeText: 'Edukasi Fisik',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const AdminEducationPage(),
              ),
            );
          },
        ),
        const SizedBox(height: 12),

        // 3. Kelola Artikel
        _buildActionMenuCard(
          icon: Icons.article_rounded,
          iconBg: const Color(0xFFFFFBEB),
          iconColor: const Color(0xFFD97706),
          title: 'Kelola Artikel Kesehatan',
          subtitle: 'Tulis dan publikasikan artikel medis terkini seputar osteoporosis',
          badgeText: 'Artikel Medis',
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const AdminArticlesPage(),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildActionMenuCard({
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String badgeText,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _AdminColors.cardBorder,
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
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Wadah Ikon Besar Modern
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Center(
                    child: Icon(
                      icon,
                      size: 26,
                      color: iconColor,
                    ),
                  ),
                ),
                const SizedBox(width: 14),

                // Judul, Subtitle, & Tag
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: _AdminColors.textMain,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              badgeText,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: _AdminColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
                          color: _AdminColors.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),

                // Panah Navigasi Minimalis
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: _AdminColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
