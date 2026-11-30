import 'package:cloud_firestore/cloud_firestore.dart';

/// Hasil format status Last Seen beserta penanda apakah perlu animasi marquee.
class LastSeenDisplay {
  final String text;
  final bool shouldMarquee;

  const LastSeenDisplay({
    required this.text,
    required this.shouldMarquee,
  });
}

/// Helper terpusat untuk memformat waktu Terakhir Dilihat (Last Seen)
/// bergaya WhatsApp tanpa pernah menampilkan teks "Offline".
class PresenceFormatter {
  PresenceFormatter._();

  static const String unavailableText = 'Terakhir dilihat belum tersedia';

  /// Mem-parsing nilai timestamp Firestore/memori ke [DateTime] secara aman.
  static DateTime? parseTimestamp(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw);
    if (raw is int && raw > 0) return DateTime.fromMillisecondsSinceEpoch(raw);
    return null;
  }

  /// Memformat [lastSeen] sesuai aturan tampilan WhatsApp Indonesia:
  /// - Hari ini: `Terakhir dilihat hari ini pukul HH.mm` (marquee: true)
  /// - Kemarin: `Terakhir dilihat kemarin pukul HH.mm` (marquee: true)
  /// - >= 2 hari yang lalu: `Terakhir dilihat dd/MM/yyyy` (marquee: false / statis)
  /// - Null: `Terakhir dilihat belum tersedia` (marquee: false / statis)
  static LastSeenDisplay formatLastSeen(
    DateTime? lastSeen, {
    DateTime? now,
  }) {
    if (lastSeen == null) {
      return const LastSeenDisplay(
        text: unavailableText,
        shouldMarquee: false,
      );
    }

    final localLastSeen = lastSeen.toLocal();
    final localNow = (now ?? DateTime.now()).toLocal();

    final today = DateTime(localNow.year, localNow.month, localNow.day);
    final lastSeenDay = DateTime(
      localLastSeen.year,
      localLastSeen.month,
      localLastSeen.day,
    );
    final dayDiff = today.difference(lastSeenDay).inDays;

    if (dayDiff <= 0) {
      final hh = localLastSeen.hour.toString().padLeft(2, '0');
      final mm = localLastSeen.minute.toString().padLeft(2, '0');
      return LastSeenDisplay(
        text: 'Terakhir dilihat hari ini pukul $hh.$mm',
        shouldMarquee: true,
      );
    }

    if (dayDiff == 1) {
      final hh = localLastSeen.hour.toString().padLeft(2, '0');
      final mm = localLastSeen.minute.toString().padLeft(2, '0');
      return LastSeenDisplay(
        text: 'Terakhir dilihat kemarin pukul $hh.$mm',
        shouldMarquee: true,
      );
    }

    final dd = localLastSeen.day.toString().padLeft(2, '0');
    final mm = localLastSeen.month.toString().padLeft(2, '0');
    final yyyy = localLastSeen.year.toString().padLeft(4, '0');
    return LastSeenDisplay(
      text: 'Terakhir dilihat $dd/$mm/$yyyy',
      shouldMarquee: false,
    );
  }
}
