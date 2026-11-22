import 'package:flutter/material.dart';

/// Card Navigasi ke Halaman Riwayat Daily Target (di bagian bawah)
class DailyTargetHistoryEntryCard extends StatelessWidget {
  final VoidCallback onTap;

  const DailyTargetHistoryEntryCard({
    super.key,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: const Color(0xFFF1F5F9),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 14,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // Ikon Jam / Riwayat dengan Lingkaran Emas Lembut
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFFFFFBEB),
                border: Border.all(
                  color: const Color(0xFFFDE68A),
                  width: 1.2,
                ),
              ),
              child: const Center(
                child: Icon(
                  Icons.access_time_filled_rounded,
                  size: 22,
                  color: Color(0xFFD97706),
                ),
              ),
            ),
            const SizedBox(width: 14),

            // Judul & Subtitle
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    'Riwayat Daily Target',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1E293B),
                      letterSpacing: -0.2,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Lihat catatan target harian sebelumnya',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),

            // Panah Chevron Kanan
            const Icon(
              Icons.chevron_right_rounded,
              size: 24,
              color: Color(0xFFD97706),
            ),
          ],
        ),
      ),
    );
  }
}
