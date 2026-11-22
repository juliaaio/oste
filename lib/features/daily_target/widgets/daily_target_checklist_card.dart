import 'package:flutter/material.dart';
import 'package:oste/features/daily_target/models/daily_target_item.dart';

/// Card Target Hari Ini dengan checklist interaktif dan tombol Selesai
class DailyTargetChecklistCard extends StatelessWidget {
  final String dateText;
  final List<DailyTargetItem> items;
  final bool isCompleted;
  final ValueChanged<String> onToggleItem;
  final VoidCallback onFinishPressed;
  final bool isReadOnly;

  const DailyTargetChecklistCard({
    super.key,
    required this.dateText,
    required this.items,
    required this.isCompleted,
    required this.onToggleItem,
    required this.onFinishPressed,
    this.isReadOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    // Tombol Selesai muncul jika setidaknya ada 1 checklist yang dicentang
    final hasAnyChecked = items.any((i) => i.isCompleted);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Card: Ikon Clipboard & Judul & Tanggal
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Center(
                  child: Icon(
                    Icons.assignment_rounded,
                    size: 20,
                    color: Color(0xFFD97706),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Target Hari Ini',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF1E293B),
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (!isReadOnly && dateText.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      dateText,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Daftar 5 Item Target
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = items[index];

              return InkWell(
                onTap: isReadOnly
                    ? null
                    : () => onToggleItem(item.id),
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: item.isCompleted
                          ? const Color(0xFFFDE68A)
                          : const Color(0xFFE2E8F0),
                      width: item.isCompleted ? 1.2 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: [
                      // Wadah Ikon dengan Background Pastel
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: item.bgColor,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(
                            item.iconEmoji,
                            style: const TextStyle(fontSize: 20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Judul Target
                      Expanded(
                        child: Text(
                          item.title,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: item.isCompleted
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: item.isCompleted
                                ? const Color(0xFF1E293B)
                                : const Color(0xFF475569),
                          ),
                        ),
                      ),

                      // Checkbox Kustom Sesuai Desain
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: item.isCompleted
                              ? const Color(0xFFF59E0B)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: item.isCompleted
                                ? const Color(0xFFF59E0B)
                                : const Color(0xFFCBD5E1),
                            width: 1.5,
                          ),
                        ),
                        child: item.isCompleted
                            ? const Icon(
                                Icons.check_rounded,
                                size: 18,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          // Tombol Selesai
          // Muncul jika bukan read-only dan pengguna telah mencentang target
          if (!isReadOnly && hasAnyChecked) ...[
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: onFinishPressed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF7C948), // Butter Yellow sesuai mockup
                  foregroundColor: const Color(0xFF1E293B),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
                child: const Text(
                  'Selesai',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
