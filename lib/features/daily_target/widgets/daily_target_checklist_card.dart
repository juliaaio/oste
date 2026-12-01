import 'package:flutter/material.dart';
import 'package:oste/features/daily_target/models/daily_target_item.dart';

/// Card Target Hari Ini dengan checklist modern bertema Butter Yellow dan tombol Selesai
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
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: const Color(0xFFFBF0C9),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFF4B400).withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Card: Ikon Kalender/Target, Judul & Tanggal
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF6D8),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Center(
                  child: Icon(
                    Icons.event_note_rounded,
                    size: 22,
                    color: Color(0xFFD49617),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Target Hari Ini',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E293B),
                        letterSpacing: -0.3,
                      ),
                    ),
                    if (!isReadOnly && dateText.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        dateText,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Daftar Item Target
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              final item = items[index];

              return InkWell(
                onTap: isReadOnly ? null : () => onToggleItem(item.id),
                borderRadius: BorderRadius.circular(18),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: item.isCompleted
                        ? const Color(0xFFFFFDF5)
                        : const Color(0xFFFAFAFC),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: item.isCompleted
                          ? const Color(0xFFF5D061)
                          : const Color(0xFFE8ECF2),
                      width: item.isCompleted ? 1.4 : 1.0,
                    ),
                    boxShadow: item.isCompleted
                        ? [
                            BoxShadow(
                              color: const Color(0xFFF7C948)
                                  .withValues(alpha: 0.10),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    children: [
                      // Wadah Ikon dengan Background Pastel (sedikit diperbesar & lebih rapi)
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: item.bgColor,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Center(
                          child: Text(
                            item.iconEmoji,
                            style: const TextStyle(fontSize: 22),
                          ),
                        ),
                      ),
                      const SizedBox(width: 13),

                      // Judul & Deskripsi Target
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: item.isCompleted
                                    ? const Color(0xFF1E293B)
                                    : const Color(0xFF334155),
                              ),
                            ),
                            if (item.description.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Text(
                                item.description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w400,
                                  color: Color(0xFF64748B),
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),

                      // Checkbox Modern Butter Yellow
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          gradient: item.isCompleted
                              ? const LinearGradient(
                                  colors: [
                                    Color(0xFFF9CE4D),
                                    Color(0xFFF2B42D),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                )
                              : null,
                          color: item.isCompleted ? null : Colors.white,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: item.isCompleted
                                ? const Color(0xFFF2B42D)
                                : const Color(0xFFCBD5E1),
                            width: 1.5,
                          ),
                          boxShadow: item.isCompleted
                              ? [
                                  BoxShadow(
                                    color: const Color(0xFFF4B400)
                                        .withValues(alpha: 0.28),
                                    blurRadius: 6,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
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

          // Tombol Simpan (Full-width Butter Yellow Gradient + Shadow Lembut)
          if (!isReadOnly && hasAnyChecked) ...[
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 54),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(27),
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFFCE068),
                    Color(0xFFF7C948),
                    Color(0xFFF2B42D),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFF4B400).withValues(alpha: 0.34),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(27),
                  onTap: onFinishPressed,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Center(
                      child: Text(
                        'Simpan',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF1E293B),
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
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
