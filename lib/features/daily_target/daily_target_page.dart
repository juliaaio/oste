import 'package:flutter/material.dart';
import 'package:oste/features/daily_target/daily_target_history_page.dart';
import 'package:oste/features/daily_target/services/daily_target_service.dart';
import 'package:oste/features/daily_target/widgets/current_streak_card.dart';
import 'package:oste/features/daily_target/widgets/daily_target_checklist_card.dart';
import 'package:oste/features/daily_target/widgets/daily_target_history_entry_card.dart';
import 'package:oste/features/daily_target/widgets/daily_target_progress_card.dart';

/// Halaman Utama Fitur Daily Target OsteoCare sesuai Desain Gambar 1
class DailyTargetPage extends StatelessWidget {
  const DailyTargetPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFCFBF9),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: Color(0xFF1E293B),
            size: 24,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Daily Target',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: Color(0xFF1E293B),
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: Stack(
        children: [
          // Dekorasi Gelombang Butter Yellow Lembut di Bagian Bawah
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 90,
            child: IgnorePointer(
              child: CustomPaint(
                painter: _BottomWavePainter(),
              ),
            ),
          ),

          // Konten Utama
          ListenableBuilder(
            listenable: DailyTargetService(),
            builder: (context, _) {
              final service = DailyTargetService();
              final todayRec = service.todayRecord;
              final isCompleted = service.isTodayCompleted;

              return SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── 1. Card Current Streak ───────────────────────────
                    const CurrentStreakCard(),

                    const SizedBox(height: 16),

                    // ── 2. Card Progress Hari Ini ─────────────────────────
                    // Sesuai instruksi: Tampilan "progress" hanya muncul ketika
                    // pengguna sudah mencentang dan menekan tombol "Selesai"
                    AnimatedCrossFade(
                      duration: const Duration(milliseconds: 400),
                      crossFadeState: isCompleted
                          ? CrossFadeState.showFirst
                          : CrossFadeState.showSecond,
                      firstChild: Column(
                        children: [
                          DailyTargetProgressCard(
                            completedCount: todayRec.completedCount,
                            totalCount: todayRec.totalCount,
                            percentage: todayRec.progressPercentage,
                            ratio: todayRec.progressRatio,
                          ),
                          const SizedBox(height: 16),
                        ],
                      ),
                      secondChild: const SizedBox.shrink(),
                    ),

                    // ── 3. Card Target Hari Ini & Checklist ───────────────
                    DailyTargetChecklistCard(
                      dateText: todayRec.formattedDate,
                      items: todayRec.items,
                      isCompleted: isCompleted,
                      onToggleItem: (itemId) {
                        final currentVal = todayRec.items
                            .firstWhere((i) => i.id == itemId)
                            .isCompleted;
                        service.toggleItem(itemId, !currentVal);
                      },
                      onFinishPressed: () async {
                        await service.saveToday();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Row(
                                children: const [
                                  Icon(
                                    Icons.local_fire_department_rounded,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      'Target harian disimpan! Streak Anda bertambah 🔥',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              backgroundColor: const Color(0xFFF59E0B),
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              duration: const Duration(seconds: 3),
                            ),
                          );
                        }
                      },
                    ),

                    const SizedBox(height: 16),

                    // ── 4. Menu Riwayat Daily Target (Bawah) ──────────────
                    DailyTargetHistoryEntryCard(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const DailyTargetHistoryPage(),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 60),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// CustomPainter untuk menggambar gelombang kuning lembut di bagian bawah
class _BottomWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint1 = Paint()
      ..color = const Color(0xFFFDE68A).withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;

    final path1 = Path();
    path1.moveTo(0, size.height * 0.55);
    path1.quadraticBezierTo(
      size.width * 0.35,
      size.height * 0.2,
      size.width * 0.65,
      size.height * 0.6,
    );
    path1.quadraticBezierTo(
      size.width * 0.85,
      size.height * 0.85,
      size.width,
      size.height * 0.45,
    );
    path1.lineTo(size.width, size.height);
    path1.lineTo(0, size.height);
    path1.close();
    canvas.drawPath(path1, paint1);

    final paint2 = Paint()
      ..color = const Color(0xFFF7C948).withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;

    final path2 = Path();
    path2.moveTo(0, size.height * 0.7);
    path2.quadraticBezierTo(
      size.width * 0.4,
      size.height * 0.45,
      size.width * 0.75,
      size.height * 0.75,
    );
    path2.quadraticBezierTo(
      size.width * 0.9,
      size.height * 0.9,
      size.width,
      size.height * 0.65,
    );
    path2.lineTo(size.width, size.height);
    path2.lineTo(0, size.height);
    path2.close();
    canvas.drawPath(path2, paint2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
