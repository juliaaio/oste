import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:oste/features/daily_target/daily_target_history_page.dart';
import 'package:oste/features/daily_target/services/daily_target_service.dart';
import 'package:oste/features/daily_target/widgets/current_streak_card.dart';
import 'package:oste/features/daily_target/widgets/daily_target_checklist_card.dart';
import 'package:oste/features/daily_target/widgets/daily_target_history_entry_card.dart';
import 'package:oste/features/daily_target/widgets/daily_target_progress_card.dart';
import 'package:oste/features/daily_target/widgets/daily_target_success_card.dart';

/// Halaman Utama Fitur Daily Target OsteoCare dengan tema Butter Yellow lembut
class DailyTargetPage extends StatefulWidget {
  const DailyTargetPage({super.key});

  @override
  State<DailyTargetPage> createState() => _DailyTargetPageState();
}

class _DailyTargetPageState extends State<DailyTargetPage> {
  String? _confirmedFullDate;
  bool _userToggledItem = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final todayRec = DailyTargetService().todayRecord;
    if (todayRec.totalCount > 0 &&
        todayRec.completedCount >= todayRec.totalCount &&
        todayRec.isCompleted) {
      _confirmedFullDate = todayRec.dateStr;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFBE8),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: Color(0xFF1E293B),
            size: 24,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Flexible(
              child: Padding(
                padding: EdgeInsets.only(top: 2),
                child: Text(
                  'Daily Target',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                    letterSpacing: -0.3,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 2),
            SizedBox(
              width: 16,
              height: 16,
              child: CustomPaint(
                painter: _TitleBurstPainter(),
              ),
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          // 1. Soft Butter Yellow gradient base background
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFFFFFBE8),
                    Color(0xFFFFF8D6),
                    Color(0xFFFFF6CC),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),

          // 2. Dekorasi organik lembut & siluet bone halus di latar belakang
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _ButterBackgroundPainter(),
              ),
            ),
          ),

          // 3. Dekorasi Gelombang Butter Yellow Lembut di Bagian Bawah
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 110,
            child: IgnorePointer(
              child: CustomPaint(
                painter: _BottomWavePainter(),
              ),
            ),
          ),

          // 4. Konten Utama
          SafeArea(
            child: ListenableBuilder(
              listenable: DailyTargetService(),
              builder: (context, _) {
                final service = DailyTargetService();
                final todayRec = service.todayRecord;
                final isCompleted = service.isTodayCompleted;
                final bool isAllTargetsDone = todayRec.totalCount > 0 &&
                    todayRec.completedCount >= todayRec.totalCount;
                final bool showSuccessCard = isAllTargetsDone &&
                    isCompleted &&
                    (_confirmedFullDate == todayRec.dateStr ||
                        !_userToggledItem);

                return SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── 1. Card Current Streak ───────────────────────────
                      const CurrentStreakCard(),

                      const SizedBox(height: 16),

                      // ── 2. Card Apresiasi / Checklist Target Hari Ini ────
                      if (showSuccessCard) ...[
                        // Saat seluruh target (100%) selesai hari ini:
                        // Tampilkan Success Card di bagian atas & sembunyikan checklist editable
                        const DailyTargetSuccessCard(),
                        const SizedBox(height: 16),
                      ],

                      // ── 3. Card Progress Hari Ini ────────────────────────
                      // Tampilan progress muncul ketika user sudah menekan "Simpan"
                      // atau seluruh target (100%) sudah terpenuhi dan disimpan
                      AnimatedCrossFade(
                        duration: const Duration(milliseconds: 400),
                        crossFadeState: (isCompleted || showSuccessCard)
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

                      if (!showSuccessCard) ...[
                        // ── 4. Card Target Hari Ini & Checklist (Editable) ─
                        // Tetap ditampilkan selama progress belum mencapai 100%
                        DailyTargetChecklistCard(
                          dateText: todayRec.formattedDate,
                          items: todayRec.items,
                          isCompleted: isCompleted,
                          onToggleItem: (itemId) {
                            _userToggledItem = true;
                            final currentVal = todayRec.items
                                .firstWhere((i) => i.id == itemId)
                                .isCompleted;
                            service.toggleItem(itemId, !currentVal);
                          },
                          onFinishPressed: () async {
                            if (_isSaving) return;
                            _isSaving = true;
                            try {
                              await service.saveToday();
                              final updatedRec = service.todayRecord;
                              final bool allDoneAfterSave =
                                  updatedRec.totalCount > 0 &&
                                      updatedRec.completedCount >=
                                          updatedRec.totalCount;
                              if (allDoneAfterSave && mounted) {
                                setState(() {
                                  _confirmedFullDate = updatedRec.dateStr;
                                });
                              }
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
                                            'Berhasil simpan! Streak bertambah 🔥',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    backgroundColor: const Color(0xFFF4A62A),
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    duration: const Duration(seconds: 3),
                                  ),
                                );
                              }
                            } catch (e) {
                              if (context.mounted) {
                                final msg = e is FirebaseException
                                    ? 'Gagal menyimpan ke Firestore (${e.code}): ${e.message ?? ''}'
                                    : 'Gagal menyimpan target harian: $e';
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(msg),
                                    backgroundColor: const Color(0xFFDC2626),
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    duration: const Duration(seconds: 4),
                                  ),
                                );
                              }
                            } finally {
                              _isSaving = false;
                            }
                          },
                        ),

                        const SizedBox(height: 16),
                      ],

                      // ── 5. Menu Riwayat Daily Target (Bawah) ─────────────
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
          ),
        ],
      ),
    );
  }
}

/// Aksen 3 garis burst emas kecil di sudut kanan atas judul "Daily Target"
class _TitleBurstPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFF4A62A)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(size.width * 0.15, size.height * 0.42),
      Offset(size.width * 0.35, size.height * 0.10),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.38, size.height * 0.58),
      Offset(size.width * 0.78, size.height * 0.28),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.48, size.height * 0.80),
      Offset(size.width * 0.88, size.height * 0.74),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Dekorasi latar organik lembut: soft wave, radial glow, siluet tulang & sparkle halus
class _ButterBackgroundPainter extends CustomPainter {
  const _ButterBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Diagonal wave lembut di pojok kiri atas
    final topWavePaint = Paint()
      ..color = const Color(0xFFFFEEAC).withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;

    final topWave = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width * 0.56, 0)
      ..quadraticBezierTo(
        size.width * 0.34,
        size.height * 0.08,
        0,
        size.height * 0.15,
      )
      ..close();
    canvas.drawPath(topWave, topWavePaint);

    // 2. Organic soft blob di sisi tengah kanan
    final midBlobPaint = Paint()
      ..color = const Color(0xFFFFEEAD).withValues(alpha: 0.38)
      ..style = PaintingStyle.fill;

    final midBlob = Path()
      ..moveTo(size.width, size.height * 0.30)
      ..quadraticBezierTo(
        size.width * 0.84,
        size.height * 0.37,
        size.width * 0.90,
        size.height * 0.47,
      )
      ..quadraticBezierTo(
        size.width * 0.96,
        size.height * 0.54,
        size.width,
        size.height * 0.56,
      )
      ..close();
    canvas.drawPath(midBlob, midBlobPaint);

    // 3. Siluet ikon tulang sangat tipis di pojok kanan atas
    canvas.save();
    canvas.translate(size.width - 28, 72);
    canvas.rotate(-0.65);
    final boneOutlinePaint = Paint()
      ..color = const Color(0xFFEED98B).withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final miniBone = Path()
      ..moveTo(-5, -14)
      ..cubicTo(-11, -19, -2, -23, 0, -17)
      ..cubicTo(2, -23, 11, -19, 5, -14)
      ..cubicTo(4, -5, 4, 5, 5, 14)
      ..cubicTo(11, 19, 2, 23, 0, 17)
      ..cubicTo(-2, 23, -11, 19, -5, 14)
      ..cubicTo(-4, 5, -4, -5, -5, -14)
      ..close();
    canvas.drawPath(miniBone, boneOutlinePaint);
    canvas.restore();

    // 4. Sparkle kecil di sisi kiri tengah & bawah kanan
    final sparklePaint = Paint()
      ..color = const Color(0xFFF6C445).withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;
    _drawFourPointSparkle(
      canvas,
      Offset(22, size.height * 0.56),
      6.5,
      sparklePaint,
    );
    _drawFourPointSparkle(
      canvas,
      Offset(size.width - 24, size.height * 0.68),
      5.0,
      sparklePaint,
    );
  }

  void _drawFourPointSparkle(
    Canvas canvas,
    Offset center,
    double radius,
    Paint paint,
  ) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - radius)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// CustomPainter untuk menggambar gelombang kuning butter lembut di bagian bawah
class _BottomWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint1 = Paint()
      ..color = const Color(0xFFFDE68A).withValues(alpha: 0.48)
      ..style = PaintingStyle.fill;

    final path1 = Path()
      ..moveTo(0, size.height * 0.48)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height * 0.28,
        size.width * 0.56,
        size.height * 0.58,
      )
      ..quadraticBezierTo(
        size.width * 0.80,
        size.height * 0.78,
        size.width,
        size.height * 0.42,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path1, paint1);

    final paint2 = Paint()
      ..color = const Color(0xFFF7C948).withValues(alpha: 0.30)
      ..style = PaintingStyle.fill;

    final path2 = Path()
      ..moveTo(0, size.height * 0.66)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.44,
        size.width * 0.72,
        size.height * 0.72,
      )
      ..quadraticBezierTo(
        size.width * 0.88,
        size.height * 0.84,
        size.width,
        size.height * 0.62,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path2, paint2);

    // Burst sparkle kecil di kanan bawah di atas wave
    final burstPaint = Paint()
      ..color = const Color(0xFFF4A62A).withValues(alpha: 0.75)
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final bx = size.width - 36;
    final by = size.height * 0.30;
    canvas.drawLine(Offset(bx, by), Offset(bx - 4, by - 9), burstPaint);
    canvas.drawLine(Offset(bx + 5, by + 1), Offset(bx + 7, by - 9), burstPaint);
    canvas.drawLine(Offset(bx + 9, by + 5), Offset(bx + 15, by + 1), burstPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
