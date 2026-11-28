import 'package:flutter/material.dart';

/// Model item target harian OsteoCare
class DailyTargetItem {
  /// Pemetaan ID item internal ke field key di Cloud Firestore (`targets`)
  static const Map<String, String> idToFirestoreKey = {
    'sun': 'berjemur',
    'milk': 'minumSusu',
    'walk': 'jalanKaki',
    'stretch': 'stretching',
    'vitamin_d': 'vitaminD',
  };

  /// Pemetaan field key Firestore ke ID item internal
  static const Map<String, String> firestoreKeyToId = {
    'berjemur': 'sun',
    'minumSusu': 'milk',
    'jalanKaki': 'walk',
    'stretching': 'stretch',
    'vitaminD': 'vitamin_d',
  };

  final String id;
  final String title;
  final String iconEmoji;
  final Color bgColor;
  final Color iconColor;
  bool isCompleted;

  DailyTargetItem({
    required this.id,
    required this.title,
    required this.iconEmoji,
    required this.bgColor,
    required this.iconColor,
    this.isCompleted = false,
  });

  /// Key field pada dokumen Firestore `targets` (misal: `berjemur`, `minumSusu`, dst.)
  String get firestoreKey => idToFirestoreKey[id] ?? id;

  /// 5 Target harian standar kesehatan tulang OsteoCare sesuai desain
  static List<DailyTargetItem> defaultTargets() {
    return [
      DailyTargetItem(
        id: 'sun',
        title: 'Berjemur 15 menit',
        iconEmoji: '☀️',
        bgColor: const Color(0xFFFEF3C7), // Pastel kuning cerah
        iconColor: const Color(0xFFD97706),
        isCompleted: false,
      ),
      DailyTargetItem(
        id: 'milk',
        title: 'Minum susu tinggi kalsium',
        iconEmoji: '🥛',
        bgColor: const Color(0xFFE0F2FE), // Pastel biru lembut
        iconColor: const Color(0xFF0284C7),
        isCompleted: false,
      ),
      DailyTargetItem(
        id: 'walk',
        title: 'Jalan kaki 30 menit',
        iconEmoji: '🚶',
        bgColor: const Color(0xFFF3E8FF), // Pastel ungu lembut
        iconColor: const Color(0xFF9333EA),
        isCompleted: false,
      ),
      DailyTargetItem(
        id: 'stretch',
        title: 'Stretching 10 menit',
        iconEmoji: '🧘',
        bgColor: const Color(0xFFFFEDD5), // Pastel oranye lembut
        iconColor: const Color(0xFFEA580C),
        isCompleted: false,
      ),
      DailyTargetItem(
        id: 'vitamin_d',
        title: 'Minum vitamin D',
        iconEmoji: '💊',
        bgColor: const Color(0xFFFEE2E2), // Pastel merah/pink lembut
        iconColor: const Color(0xFFE11D48),
        isCompleted: false,
      ),
    ];
  }

  DailyTargetItem copyWith({
    String? id,
    String? title,
    String? iconEmoji,
    Color? bgColor,
    Color? iconColor,
    bool? isCompleted,
  }) {
    return DailyTargetItem(
      id: id ?? this.id,
      title: title ?? this.title,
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
        iconEmoji: map['iconEmoji']?.toString() ?? '🎯',
        bgColor: const Color(0xFFFEF3C7),
        iconColor: const Color(0xFFD97706),
        isCompleted: map['isCompleted'] == true,
      ),
    );

    return DailyTargetItem(
      id: id,
      title: map['title']?.toString() ?? match.title,
      iconEmoji: map['iconEmoji']?.toString() ?? match.iconEmoji,
      bgColor: match.bgColor,
      iconColor: match.iconColor,
      isCompleted: map['isCompleted'] == true,
    );
  }
}
