import 'package:flutter/material.dart';

/// Card apresiasi saat seluruh target harian (100%) telah selesai
class DailyTargetSuccessCard extends StatelessWidget {
  const DailyTargetSuccessCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: const Color(0xFFF5D061),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF4B400).withValues(alpha: 0.14),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Dekorasi confetti & sparkle lembut di latar belakang card
          const Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _SuccessConfettiPainter(),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Ilustrasi Medali Trophy Emas dengan Lingkaran Glow Lembut
                Container(
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFFFF8DC),
                        Color(0xFFFDE68A),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    border: Border.all(
                      color: const Color(0xFFF7C948),
                      width: 2.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFF4A62A).withValues(alpha: 0.22),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.emoji_events_rounded,
                      size: 44,
                      color: Color(0xFFE09100),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Judul Apresiasi
                const Text(
                  '🎉 Daily Target Selesai',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF1E293B),
                    letterSpacing: -0.3,
                  ),
                ),

                const SizedBox(height: 10),

                // Deskripsi Ramah & Memotivasi
                const Text(
                  'Kerja bagus! Semua target hari ini berhasil kamu selesaikan.\nPertahankan kebiasaan baik ini dan jangan lupa kembali besok untuk menyelesaikan target berikutnya.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF475569),
                    height: 1.5,
                  ),
                ),

                const SizedBox(height: 16),

                // Badge Penanda 100% Tercapai
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8DC),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFFFDE68A),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(
                        Icons.verified_rounded,
                        size: 18,
                        color: Color(0xFFD97706),
                      ),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Semua target hari ini tercapai',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Dekorasi confetti & bintang sparkle halus bertema Butter Yellow
class _SuccessConfettiPainter extends CustomPainter {
  const _SuccessConfettiPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final softGoldPaint = Paint()
      ..color = const Color(0xFFF7C948).withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;

    final coralPaint = Paint()
      ..color = const Color(0xFFFB7185).withValues(alpha: 0.30)
      ..style = PaintingStyle.fill;

    final mintPaint = Paint()
      ..color = const Color(0xFF34D399).withValues(alpha: 0.30)
      ..style = PaintingStyle.fill;

    // Sparkles di kiri dan kanan bagian atas
    _drawFourPointStar(
      canvas,
      Offset(size.width * 0.14, size.height * 0.18),
      7.5,
      softGoldPaint,
    );
    _drawFourPointStar(
      canvas,
      Offset(size.width * 0.86, size.height * 0.20),
      8.5,
      softGoldPaint,
    );
    _drawFourPointStar(
      canvas,
      Offset(size.width * 0.24, size.height * 0.32),
      4.5,
      coralPaint,
    );
    _drawFourPointStar(
      canvas,
      Offset(size.width * 0.78, size.height * 0.35),
      5.0,
      mintPaint,
    );

    // Titik confetti bulat lembut
    canvas.drawCircle(
      Offset(size.width * 0.10, size.height * 0.42),
      3.5,
      mintPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.90, size.height * 0.44),
      3.5,
      coralPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.80, size.height * 0.12),
      3.0,
      coralPaint,
    );
    canvas.drawCircle(
      Offset(size.width * 0.20, size.height * 0.11),
      3.0,
      mintPaint,
    );
  }

  void _drawFourPointStar(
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
