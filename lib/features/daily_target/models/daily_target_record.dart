import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:oste/features/daily_target/models/daily_target_item.dart';

/// Model Rekam Data Target Harian per Tanggal
class DailyTargetRecord {
  final String dateStr; // Format: 'yyyy-MM-dd' (contoh: '2026-11-24')
  final DateTime date;
  final List<DailyTargetItem> items;
  final bool isCompleted; // true jika user telah menekan tombol "Selesai"
  final DateTime? completedAt;
  final int streakOnDate;

  DailyTargetRecord({
    required this.dateStr,
    required this.date,
    required this.items,
    this.isCompleted = false,
    this.completedAt,
    this.streakOnDate = 0,
  });

  /// Jumlah target yang berhasil diselesaikan
  int get completedCount => items.where((i) => i.isCompleted).length;

  /// Total target yang tersedia (default 5)
  int get totalCount => items.length;

  /// Rasio progres (0.0 sampai 1.0)
  double get progressRatio => totalCount > 0 ? completedCount / totalCount : 0.0;

  /// Persentase progres integer (0% sampai 100%)
  int get progressPercentage => (progressRatio * 100).round();

  /// Daftar nama bulan dalam Bahasa Indonesia
  static const List<String> monthNames = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  /// Format tanggal lengkap: Contoh "24 November 2026"
  String get formattedDate {
    final mName = (date.month >= 1 && date.month <= 12)
        ? monthNames[date.month - 1]
        : '';
    return '${date.day} $mName ${date.year}';
  }

  /// Format tanggal dengan nama hari: Contoh "Selasa, 24 November 2026"
  static const List<String> dayNames = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  String get formattedDayAndDate {
    final dName = (date.weekday >= 1 && date.weekday <= 7)
        ? dayNames[date.weekday - 1]
        : '';
    return '$dName, $formattedDate';
  }

  /// Factory untuk membuat rekor baru untuk hari tertentu
  factory DailyTargetRecord.newForDate(DateTime date, {int currentStreak = 0}) {
    final dateStr =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    return DailyTargetRecord(
      dateStr: dateStr,
      date: DateTime(date.year, date.month, date.day),
      items: DailyTargetItem.defaultTargets(),
      isCompleted: false,
      streakOnDate: currentStreak,
    );
  }

  DailyTargetRecord copyWith({
    String? dateStr,
    DateTime? date,
    List<DailyTargetItem>? items,
    bool? isCompleted,
    DateTime? completedAt,
    int? streakOnDate,
  }) {
    return DailyTargetRecord(
      dateStr: dateStr ?? this.dateStr,
      date: date ?? this.date,
      items: items ?? this.items.map((i) => i.copyWith()).toList(),
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: completedAt ?? this.completedAt,
      streakOnDate: streakOnDate ?? this.streakOnDate,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'dateStr': dateStr,
      'date': Timestamp.fromDate(date),
      'items': items.map((i) => i.toMap()).toList(),
      'isCompleted': isCompleted,
      'completedAt': completedAt != null ? Timestamp.fromDate(completedAt!) : null,
      'streakOnDate': streakOnDate,
      'completedCount': completedCount,
      'totalCount': totalCount,
      'progressPercentage': progressPercentage,
    };
  }

  factory DailyTargetRecord.fromMap(Map<String, dynamic> map, {String? defaultDateStr}) {
    final dStr = map['dateStr']?.toString() ?? defaultDateStr ?? '';
    DateTime parsedDate;
    final rawDate = map['date'];
    if (rawDate is Timestamp) {
      parsedDate = rawDate.toDate();
    } else if (rawDate is String) {
      parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    } else if (dStr.isNotEmpty) {
      parsedDate = DateTime.tryParse(dStr) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    final rawItems = map['items'];
    List<DailyTargetItem> parsedItems = [];
    if (rawItems is List) {
      for (final it in rawItems) {
        if (it is Map) {
          parsedItems.add(DailyTargetItem.fromMap(Map<String, dynamic>.from(it)));
        }
      }
    }
    if (parsedItems.isEmpty) {
      parsedItems = DailyTargetItem.defaultTargets();
    }

    DateTime? compAt;
    final rawComp = map['completedAt'];
    if (rawComp is Timestamp) {
      compAt = rawComp.toDate();
    } else if (rawComp is String) {
      compAt = DateTime.tryParse(rawComp);
    }

    return DailyTargetRecord(
      dateStr: dStr.isNotEmpty
          ? dStr
          : '${parsedDate.year}-${parsedDate.month.toString().padLeft(2, '0')}-${parsedDate.day.toString().padLeft(2, '0')}',
      date: DateTime(parsedDate.year, parsedDate.month, parsedDate.day),
      items: parsedItems,
      isCompleted: map['isCompleted'] == true,
      completedAt: compAt,
      streakOnDate: (map['streakOnDate'] as num?)?.toInt() ?? 0,
    );
  }

  factory DailyTargetRecord.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return DailyTargetRecord.fromMap(doc.data() ?? {}, defaultDateStr: doc.id);
  }
}
