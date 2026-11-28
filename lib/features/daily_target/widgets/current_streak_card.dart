import 'package:flutter/material.dart';
import 'package:oste/features/daily_target/services/daily_target_service.dart';

/// Card Current Streak bertema Butter Yellow dengan Maskot Bone & Shield
class CurrentStreakCard extends StatelessWidget {
  const CurrentStreakCard({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: DailyTargetService(),
      builder: (context, _) {
        final service = DailyTargetService();
        final streak = service.currentStreak;
        final isCompleted = service.isTodayCompleted;
        final bool isPurpleTier = streak >= 30;

        // Palet hangat premium Butter Yellow (atau Ungu lembut untuk streak >= 30)
        final List<Color> cardGradientColors = isPurpleTier
            ? const [
                Color(0xFFEDE9FE),
                Color(0xFFD8B4FE),
                Color(0xFFC084FC),
                Color(0xFFA855F7),
              ]
            : const [
                Color(0xFFFFF4C7),
                Color(0xFFF7C948),
                Color(0xFFF6B93B),
                Color(0xFFF4A62A),
              ];

        final Color shadowColor = isPurpleTier
            ? const Color(0xFF8B5CF6).withValues(alpha: 0.26)
            : const Color(0xFFF4A62A).withValues(alpha: 0.28);

        final Color flameIconColor = isCompleted
            ? (isPurpleTier
                ? const Color(0xFF7C3AED)
                : const Color(0xFFF4A62A))
            : const Color(0xFF94A3B8);

        final Color numberFillColor = isPurpleTier
            ? const Color(0xFF4C1D95)
            : const Color(0xFF6B3A0B);

        return Container(
          width: double.infinity,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              colors: cardGradientColors,
              stops: const [0.0, 0.36, 0.72, 1.0],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.55),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: shadowColor,
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Stack(
            children: [
              // 1. Dekorasi cahaya lembut, wave bawah, & sparkle halus
              Positioned.fill(
                child: CustomPaint(
                  painter: _StreakCardBackdropPainter(
                    isPurpleTier: isPurpleTier,
                  ),
                ),
              ),

              // 2. Konten Utama: Maskot Bone (Kiri) + Info Current Streak (Kanan)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 18, 18, 20),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final double mascotSize =
                        constraints.maxWidth < 310 ? 104 : 122;
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // ── Sisi Kiri: Logo Api & Tulang OsteoCare ───────────
                        SizedBox(
                          width: mascotSize,
                          height: mascotSize + 4,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              // Halo cahaya lembut agar logo api tetap menonjol di atas Butter Yellow
                              Container(
                                width: mascotSize * 0.92,
                                height: mascotSize * 0.92,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      Colors.white.withValues(alpha: 0.45),
                                      Colors.white.withValues(alpha: 0.12),
                                      Colors.white.withValues(alpha: 0.0),
                                    ],
                                    stops: const [0.0, 0.65, 1.0],
                                  ),
                                ),
                              ),
                              Image.asset(
                                'assets/images/streak_flame_bone.png',
                                width: mascotSize * 0.95,
                                height: mascotSize,
                                fit: BoxFit.contain,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),

                        // ── Sisi Kanan: Pill Current Streak & Angka Utama ────
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Pill Badge "🔥 Current Streak"
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.90),
                                  borderRadius: BorderRadius.circular(24),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFD99B1E)
                                          .withValues(alpha: 0.16),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.local_fire_department_rounded,
                                      size: 18,
                                      color: flameIconColor,
                                    ),
                                    const SizedBox(width: 5),
                                    const Flexible(
                                      child: Text(
                                        'Current Streak',
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF3F2305),
                                          letterSpacing: -0.2,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 12),

                              // Angka Streak Besar Coklat Tua + Outline Putih Tipis + Sparkle
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(
                                          right: 8, top: 8),
                                      child: SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CustomPaint(
                                          painter: _MiniSparklePainter(
                                            color: isPurpleTier
                                                ? const Color(0xFF7C3AED)
                                                : const Color(0xFFF4A62A),
                                          ),
                                        ),
                                      ),
                                    ),
                                    _OutlinedStreakNumber(
                                      text: '$streak',
                                      fillColor: numberFillColor,
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(
                                          left: 6, bottom: 26),
                                      child: SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CustomPaint(
                                          painter: _ThreeRayBurstPainter(
                                            color: isPurpleTier
                                                ? const Color(0xFF7C3AED)
                                                : const Color(0xFFE59500),
                                          ),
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
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Angka streak dengan warna coklat tua + outline putih tipis (single Text widget di pohon widget)
class _OutlinedStreakNumber extends StatelessWidget {
  final String text;
  final Color fillColor;

  const _OutlinedStreakNumber({
    required this.text,
    required this.fillColor,
  });

  @override
  Widget build(BuildContext context) {
    final baseStyle = DefaultTextStyle.of(context).style.copyWith(
          fontSize: 64,
          fontWeight: FontWeight.w900,
          height: 1.0,
          letterSpacing: -1.5,
        );

    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: CustomPaint(
            painter: _TextStrokePainter(
              text: text,
              style: baseStyle,
            ),
          ),
        ),
        Text(
          text,
          maxLines: 1,
          style: baseStyle.copyWith(color: fillColor),
        ),
      ],
    );
  }
}

class _TextStrokePainter extends CustomPainter {
  final String text;
  final TextStyle style;

  const _TextStrokePainter({
    required this.text,
    required this.style,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Drop shadow lembut di bawah outline
    final shadowPainter = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7.0
            ..strokeJoin = StrokeJoin.round
            ..color = const Color(0xFFB4690E).withValues(alpha: 0.22)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0),
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    shadowPainter.paint(canvas, const Offset(0, 3));

    // Outline putih tipis & rapi
    final strokePainter = TextPainter(
      text: TextSpan(
        text: text,
        style: style.copyWith(
          foreground: Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5.5
            ..strokeJoin = StrokeJoin.round
            ..color = Colors.white,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    strokePainter.paint(canvas, Offset.zero);
  }

  @override
  bool shouldRepaint(covariant _TextStrokePainter oldDelegate) {
    return oldDelegate.text != text || oldDelegate.style != style;
  }
}

/// Dekorasi latar belakang card: efek cahaya hangat, gelombang lembut bawah, & sparkle putih
class _StreakCardBackdropPainter extends CustomPainter {
  final bool isPurpleTier;

  const _StreakCardBackdropPainter({required this.isPurpleTier});

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Soft radial glow di tengah kiri & kanan
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Colors.white.withValues(alpha: 0.42),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.48, size.height * 0.45),
          radius: size.width * 0.52,
        ),
      );
    canvas.drawRect(Offset.zero & size, glowPaint);

    // 2. Diagonal soft ribbon sweep di bagian atas
    final topRibbonPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..style = PaintingStyle.fill;
    final topRibbon = Path()
      ..moveTo(size.width * 0.14, 0)
      ..quadraticBezierTo(
        size.width * 0.46,
        size.height * 0.20,
        size.width * 0.85,
        0,
      )
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.24)
      ..quadraticBezierTo(
        size.width * 0.48,
        size.height * 0.34,
        0,
        size.height * 0.12,
      )
      ..lineTo(0, 0)
      ..close();
    canvas.drawPath(topRibbon, topRibbonPaint);

    // 3. Wave lembut lapisan 1 di bagian bawah card
    final waveColor1 = isPurpleTier
        ? const Color(0xFF9333EA).withValues(alpha: 0.24)
        : const Color(0xFFF2B729).withValues(alpha: 0.46);
    final wave1 = Path()
      ..moveTo(0, size.height * 0.72)
      ..quadraticBezierTo(
        size.width * 0.22,
        size.height * 0.90,
        size.width * 0.48,
        size.height * 0.84,
      )
      ..quadraticBezierTo(
        size.width * 0.78,
        size.height * 0.76,
        size.width,
        size.height * 0.56,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(wave1, Paint()..color = waveColor1);

    // 4. Wave lembut lapisan 2 di bagian bawah card
    final waveColor2 = isPurpleTier
        ? const Color(0xFF7C3AED).withValues(alpha: 0.30)
        : const Color(0xFFF4A62A).withValues(alpha: 0.50);
    final wave2 = Path()
      ..moveTo(0, size.height * 0.84)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.96,
        size.width * 0.62,
        size.height * 0.84,
      )
      ..quadraticBezierTo(
        size.width * 0.84,
        size.height * 0.76,
        size.width,
        size.height * 0.68,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(wave2, Paint()..color = waveColor2);

    // 5. Efek sparkle bintang putih tipis di pojok kanan bawah
    final whiteSparkle = Paint()
      ..color = Colors.white.withValues(alpha: 0.80)
      ..style = PaintingStyle.fill;
    _drawFourPointStar(
      canvas,
      Offset(size.width - 26, size.height - 24),
      8.0,
      whiteSparkle,
    );
    _drawFourPointStar(
      canvas,
      Offset(size.width - 42, size.height - 14),
      3.5,
      whiteSparkle,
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
  bool shouldRepaint(covariant _StreakCardBackdropPainter oldDelegate) {
    return oldDelegate.isPurpleTier != isPurpleTier;
  }
}

/// Painter bintang sparkle 4 sudut kecil
class _MiniSparklePainter extends CustomPainter {
  final Color color;

  const _MiniSparklePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.45;
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - r, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _MiniSparklePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Painter 3 garis aksen burst di samping angka streak
class _ThreeRayBurstPainter extends CustomPainter {
  final Color color;

  const _ThreeRayBurstPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(size.width * 0.12, size.height * 0.42),
      Offset(size.width * 0.30, size.height * 0.08),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.36, size.height * 0.56),
      Offset(size.width * 0.78, size.height * 0.24),
      paint,
    );
    canvas.drawLine(
      Offset(size.width * 0.44, size.height * 0.78),
      Offset(size.width * 0.88, size.height * 0.70),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _ThreeRayBurstPainter oldDelegate) =>
      oldDelegate.color != color;
}
