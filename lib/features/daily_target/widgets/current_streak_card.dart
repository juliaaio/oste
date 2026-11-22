import 'package:flutter/material.dart';
import 'package:oste/features/daily_target/services/daily_target_service.dart';

/// Card Current Streak dengan visualisasi api dinamis sesuai desain acuan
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
        final activeColor = service.activeFlameColor;
        final cardGradient = service.streakCardGradient;
        final last7Days = service.last7DaysStatus;

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
          decoration: BoxDecoration(
            gradient: cardGradient,
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: (streak >= 30
                        ? const Color(0xFF7C3AED)
                        : const Color(0xFFFF7043))
                    .withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Baris Atas: Ikon Api Utama & Angka Streak
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Ikon Api Utama dengan Efek Cahaya / Sparkles
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      // Sparkle bintang kiri atas
                      Positioned(
                        top: 2,
                        left: 2,
                        child: Icon(
                          Icons.auto_awesome,
                          size: 14,
                          color: Colors.white.withValues(alpha: 0.8),
                        ),
                      ),
                      // Lingkaran luar putih lembut
                      Container(
                        width: 76,
                        height: 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.20),
                        ),
                      ),
                      // Lingkaran dalam dengan glow
                      Container(
                        width: 62,
                        height: 62,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Icon(
                            Icons.local_fire_department_rounded,
                            size: 42,
                            // Aturan warna api:
                            // Jika hari ini belum mengisi -> Abu-abu (#9E9E9E)
                            // Jika sudah mengisi: 1-29 -> Oranye, 30-49 -> Ungu
                            color: isCompleted
                                ? activeColor
                                : const Color(0xFF9E9E9E),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 18),

                  // Angka Streak & Label "Current Streak"
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$streak',
                          style: const TextStyle(
                            fontSize: 44,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: -1,
                            height: 1.0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Current Streak',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // Pill 7 Hari di Bagian Bawah Card Streak
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List.generate(7, (index) {
                    final bool isDayCompleted = index < last7Days.length
                        ? last7Days[index]
                        : false;

                    return Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDayCompleted
                            ? (streak >= 30
                                ? const Color(0xFFF3E8FF)
                                : const Color(0xFFFFF7ED))
                            : const Color(0xFFF1F5F9),
                      ),
                      child: Center(
                        child: Icon(
                          Icons.local_fire_department_rounded,
                          size: 20,
                          color: isDayCompleted
                              ? activeColor
                              : const Color(0xFFCBD5E1), // Abu-abu jika tidak selesai
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
