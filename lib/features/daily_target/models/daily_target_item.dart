import 'package:flutter/material.dart';

/// Model item target harian OsteoCare
class DailyTargetItem {
  /// Pemetaan ID item internal ke field key di Cloud Firestore (`targets`)
  static const Map<String, String> idToFirestoreKey = {
    'sun': 'berjemur',
    'milk': 'minumSusu',
    'walk': 'jalanKaki',
    'stretch': 'stretching',
    'water': 'minumAir',
    'veggies': 'sayurHijau',
    'fruit': 'buahSegar',
    'sleep': 'tidurCukup',
  };

  /// Pemetaan field key Firestore ke ID item internal
  static const Map<String, String> firestoreKeyToId = {
    'berjemur': 'sun',
    'minumSusu': 'milk',
    'jalanKaki': 'walk',
    'stretching': 'stretch',
    'minumAir': 'water',
    'sayurHijau': 'veggies',
    'buahSegar': 'fruit',
    'tidurCukup': 'sleep',
  };

  final String id;
  final String title;
  final String description;
  final String iconEmoji;
  final Color bgColor;
  final Color iconColor;
  bool isCompleted;

  DailyTargetItem({
    required this.id,
    required this.title,
    this.description = '',
    required this.iconEmoji,
    required this.bgColor,
    required this.iconColor,
    this.isCompleted = false,
  });

  /// Key field pada dokumen Firestore `targets` (misal: `berjemur`, `minumSusu`, dst.)
  String get firestoreKey => idToFirestoreKey[id] ?? id;

  /// 8 Target harian standar kesehatan tulang OsteoCare sesuai desain
  static List<DailyTargetItem> defaultTargets() {
    return [
      DailyTargetItem(
        id: 'sun',
        title: 'Berjemur pagi 10–15 menit',
        description: 'Membantu tubuh memproduksi vitamin D',
        iconEmoji: '☀️',
        bgColor: const Color(0xFFFEF3C7), // Pastel kuning cerah
        iconColor: const Color(0xFFD97706),
        isCompleted: false,
      ),
      DailyTargetItem(
        id: 'milk',
        title: 'Minum susu tinggi kalsium',
        description: 'Membantu memenuhi kebutuhan kalsium harian',
        iconEmoji: '🥛',
        bgColor: const Color(0xFFE0F2FE), // Pastel biru lembut
        iconColor: const Color(0xFF0284C7),
        isCompleted: false,
      ),
      DailyTargetItem(
        id: 'walk',
        title: 'Jalan kaki minimal 30 menit',
        description: 'Latihan weight-bearing yang baik untuk tulang',
        iconEmoji: '🚶',
        bgColor: const Color(0xFFF3E8FF), // Pastel ungu lembut
        iconColor: const Color(0xFF9333EA),
        isCompleted: false,
      ),
      DailyTargetItem(
        id: 'stretch',
        title: 'Stretching minimal 10 menit',
        description: 'Menjaga fleksibilitas otot dan sendi',
        iconEmoji: '🤸',
        bgColor: const Color(0xFFFFEDD5), // Pastel oranye lembut
        iconColor: const Color(0xFFEA580C),
        isCompleted: false,
      ),
      DailyTargetItem(
        id: 'water',
        title: 'Minum air putih minimal 8 gelas',
        description:'Menjaga hidrasi untuk kesehatan sendi',
        iconEmoji: '💧',
        bgColor: const Color(0xFFE0F7FA), // Pastel cyan lembut
        iconColor: const Color(0xFF0891B2),
        isCompleted: false,
      ),
      DailyTargetItem(
        id: 'veggies',
        title: 'Makan sayur hijau',
        description:
            'Membantu memenuhi kalsium dan dan vitamin k',
        iconEmoji: '🥦',
        bgColor: const Color(0xFFDCFCE7), // Pastel hijau lembut
        iconColor: const Color(0xFF16A34A),
        isCompleted: false,
      ),
      DailyTargetItem(
        id: 'fruit',
        title: 'Makan buah segar',
        description:
            'Mendukung pembentukan kolagen tulang',
        iconEmoji: '🍊',
        bgColor: const Color(0xFFFFE4E6), // Pastel coral/pink lembut
        iconColor: const Color(0xFFE11D48),
        isCompleted: false,
      ),
      DailyTargetItem(
        id: 'sleep',
        title: 'Tidur cukup (7–9 jam)',
        description:
            'Membantu proses regenerasi tubuh.',
        iconEmoji: '😴',
        bgColor: const Color(0xFFE0E7FF), // Pastel indigo lembut
        iconColor: const Color(0xFF4F46E5),
        isCompleted: false,
      ),
    ];
  }

  DailyTargetItem copyWith({
    String? id,
    String? title,
    String? description,
    String? iconEmoji,
    Color? bgColor,
    Color? iconColor,
    bool? isCompleted,
  }) {
    return DailyTargetItem(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      iconEmoji: iconEmoji ?? this.iconEmoji,
      bgColor: bgColor ?? this.bgColor,
      iconColor: iconColor ?? this.iconColor,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'iconEmoji': iconEmoji,
      'isCompleted': isCompleted,
    };
  }

  factory DailyTargetItem.fromMap(Map<String, dynamic> map) {
    // Cocokkan id dengan konfigurasi warna & emoji default
    final id = map['id']?.toString() ?? '';
    final defaults = defaultTargets();
    final match = defaults.firstWhere(
      (d) => d.id == id,
      orElse: () => DailyTargetItem(
        id: id,
        title: map['title']?.toString() ?? '',
        description: map['description']?.toString() ?? '',
        iconEmoji: map['iconEmoji']?.toString() ?? '🎯',
        bgColor: const Color(0xFFFEF3C7),
        iconColor: const Color(0xFFD97706),
        isCompleted: map['isCompleted'] == true,
      ),
    );

    return DailyTargetItem(
      id: id,
      title: map['title']?.toString() ?? match.title,
      description: map['description']?.toString() ?? match.description,
      iconEmoji: map['iconEmoji']?.toString() ?? match.iconEmoji,
      bgColor: match.bgColor,
      iconColor: match.iconColor,
      isCompleted: map['isCompleted'] == true,
    );
  }
}
