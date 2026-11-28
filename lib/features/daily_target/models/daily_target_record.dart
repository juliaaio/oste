import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:oste/features/daily_target/models/daily_target_item.dart';

/// Model Rekam Data Target Harian per Tanggal
class DailyTargetRecord {
  final String dateStr; // Format: 'yyyy-MM-dd' (contoh: '2026-11-28')
  final DateTime date;
  final List<DailyTargetItem> items;
  final bool isCompleted; // true jika user telah menekan tombol "Selesai"
  final DateTime? completedAt;
  final DateTime? createdAt;
  final int streakOnDate;

  DailyTargetRecord({
    required this.dateStr,
    required this.date,
    required this.items,
    this.isCompleted = false,
    this.completedAt,
    this.createdAt,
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
    DateTime? createdAt,
    int? streakOnDate,
  }) {
    return DailyTargetRecord(
      dateStr: dateStr ?? this.dateStr,
      date: date ?? this.date,
      items: items ?? this.items.map((i) => i.copyWith()).toList(),
      isCompleted: isCompleted ?? this.isCompleted,
      completedAt: completedAt ?? this.completedAt,
      createdAt: createdAt ?? this.createdAt,
      streakOnDate: streakOnDate ?? this.streakOnDate,
    );
  }

  /// Konversi ke Map terstruktur sesuai skema `users/{uid}/daily_target_history/{yyyy-MM-dd}`.
  Map<String, dynamic> toHistoryFirestoreMap({bool includeCreatedAt = false}) {
    final targetsMap = <String, bool>{
      'berjemur': false,
      'minumSusu': false,
      'jalanKaki': false,
      'stretching': false,
      'vitaminD': false,
    };
    for (final item in items) {
      targetsMap[item.firestoreKey] = item.isCompleted;
    }

    final map = <String, dynamic>{
      'date': dateStr,
      'targets': targetsMap,
      'completedTarget': completedCount,
      'totalTarget': totalCount,
      'percentage': progressPercentage,
      'completed': isCompleted,
      'streakOnDate': streakOnDate,
      if (completedAt != null) 'completedAt': Timestamp.fromDate(completedAt!),
      'updatedAt': FieldValue.serverTimestamp(),
    };

    if (includeCreatedAt) {
      map['createdAt'] = createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp();
    }

    return map;
  }

  Map<String, dynamic> toMap() =>
      toHistoryFirestoreMap(includeCreatedAt: createdAt == null);

  static DateTime? _parseOptionalDateTime(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
    return null;
  }

  factory DailyTargetRecord.fromMap(
    Map<String, dynamic> map, {
    String? defaultDateStr,
  }) {
    final rawDate = map['date'];
    String dStr = '';
    if (defaultDateStr != null &&
        RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(defaultDateStr)) {
      dStr = defaultDateStr;
    } else if (rawDate is String &&
        RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(rawDate)) {
      dStr = rawDate;
    } else if (map['dateStr'] != null &&
        map['dateStr'].toString().isNotEmpty) {
      dStr = map['dateStr'].toString();
    } else if (defaultDateStr != null && defaultDateStr.isNotEmpty) {
      dStr = defaultDateStr;
    }

    DateTime parsedDate;
    if (dStr.isNotEmpty && DateTime.tryParse(dStr) != null) {
      parsedDate = DateTime.tryParse(dStr)!;
    } else if (rawDate is Timestamp) {
      parsedDate = rawDate.toDate();
    } else if (rawDate is String) {
      parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    } else {
      parsedDate = DateTime.now();
    }

    // Selalu gunakan 5 target standar agar urutan, label, emoji, dan warna UI tetap konsisten
    final List<DailyTargetItem> parsedItems = DailyTargetItem.defaultTargets();
    final rawTargets = map['targets'];
    final rawItems = map['items'];

    if (rawTargets is Map) {
      final targetsMap = Map<String, dynamic>.from(rawTargets);
      for (final item in parsedItems) {
        final bool? byFirestoreKey = targetsMap[item.firestoreKey] as bool?;
        final bool? byId = targetsMap[item.id] as bool?;
        item.isCompleted = (byFirestoreKey ?? byId) == true;
      }
    } else if (map.containsKey('berjemur') ||
        map.containsKey('minumSusu') ||
        map.containsKey('jalanKaki') ||
        map.containsKey('stretching') ||
        map.containsKey('vitaminD')) {
      for (final item in parsedItems) {
        item.isCompleted = map[item.firestoreKey] == true;
      }
    } else if (rawItems is List) {
      for (final it in rawItems) {
        if (it is Map) {
          final itemMap = Map<String, dynamic>.from(it);
          final id = itemMap['id']?.toString() ?? '';
          final title = itemMap['title']?.toString() ?? '';
          final idx = parsedItems.indexWhere(
            (d) => d.id == id || (title.isNotEmpty && d.title == title),
          );
          if (idx >= 0) {
            parsedItems[idx].isCompleted = itemMap['isCompleted'] == true;
          }
        }
      }
    }

    final compAt = _parseOptionalDateTime(map['completedAt']);
    final createdAt = _parseOptionalDateTime(map['createdAt']);
    final bool isDone =
        (map['completed'] == true) || (map['isCompleted'] == true);

    return DailyTargetRecord(
      dateStr: dStr.isNotEmpty
          ? dStr
          : '${parsedDate.year}-${parsedDate.month.toString().padLeft(2, '0')}-${parsedDate.day.toString().padLeft(2, '0')}',
      date: DateTime(parsedDate.year, parsedDate.month, parsedDate.day),
      items: parsedItems,
      isCompleted: isDone,
      completedAt: compAt,
      createdAt: createdAt,
      streakOnDate: (map['streakOnDate'] as num?)?.toInt() ?? 0,
    );
  }

  factory DailyTargetRecord.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    return DailyTargetRecord.fromMap(doc.data() ?? {}, defaultDateStr: doc.id);
  }
}
