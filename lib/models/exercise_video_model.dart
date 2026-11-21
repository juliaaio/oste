import 'package:cloud_firestore/cloud_firestore.dart';

/// Data model video olahraga / latihan Osteo.
/// Disimpan di Firestore koleksi: `exercise_videos`.
class ExerciseVideoModel {
  final String id;
  final String title;
  final String thumbnailUrl;
  final String youtubeUrl;
  final String duration;
  final String channel;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ExerciseVideoModel({
    required this.id,
    required this.title,
    required this.thumbnailUrl,
    required this.youtubeUrl,
    required this.duration,
    required this.channel,
    this.createdAt,
    this.updatedAt,
  });

  /// Ekstraksi otomatis thumbnail YouTube resolusi tinggi jika URL valid
  static String extractYoutubeThumbnail(String url) {
    if (url.trim().isEmpty) return '';
    final regExp = RegExp(
      r'(?:https?:\/\/)?(?:www\.)?(?:youtube\.com\/(?:[^\/\n\s]+\/\S+\/|(?:v|e(?:mbed)?)\/|\S*?[?&]v=)|youtu\.be\/)([a-zA-Z0-9_-]{11})',
      caseSensitive: false,
    );
    final match = regExp.firstMatch(url.trim());
    if (match != null && match.groupCount >= 1) {
      final videoId = match.group(1);
      return 'https://img.youtube.com/vi/$videoId/hqdefault.jpg';
    }
    return '';
  }

  /// Factory dari Firestore DocumentSnapshot
  factory ExerciseVideoModel.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return ExerciseVideoModel.fromMap(doc.id, data);
  }

  /// Factory dari Map generik
  factory ExerciseVideoModel.fromMap(String id, Map<String, dynamic> data) {
    DateTime? parseDate(dynamic val) {
      if (val == null) return null;
      if (val is Timestamp) return val.toDate();
      if (val is DateTime) return val;
      if (val is String) return DateTime.tryParse(val);
      return null;
    }

    final rawYoutube = data['youtubeUrl']?.toString() ??
        data['videoUrl']?.toString() ??
        data['url']?.toString() ??
        '';

    var rawThumbnail = data['thumbnailUrl']?.toString() ??
        data['thumbnail']?.toString() ??
        data['imageUrl']?.toString() ??
        '';

    // Jika thumbnail kosong, coba ekstrak dari YouTube URL
    if (rawThumbnail.isEmpty && rawYoutube.isNotEmpty) {
      rawThumbnail = extractYoutubeThumbnail(rawYoutube);
    }

    return ExerciseVideoModel(
      id: id,
      title: data['title']?.toString() ?? '',
      thumbnailUrl: rawThumbnail,
      youtubeUrl: rawYoutube,
      duration: data['duration']?.toString() ?? '10:00',
      channel: data['channel']?.toString() ?? 'Osteo Fit',
      createdAt: parseDate(data['createdAt']),
      updatedAt: parseDate(data['updatedAt']),
    );
  }

  /// Konversi ke Map Firestore
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'thumbnailUrl': thumbnailUrl.isNotEmpty
          ? thumbnailUrl
          : extractYoutubeThumbnail(youtubeUrl),
      'youtubeUrl': youtubeUrl,
      'duration': duration,
      'channel': channel,
      if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
      if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
    };
  }

  ExerciseVideoModel copyWith({
    String? id,
    String? title,
    String? thumbnailUrl,
    String? youtubeUrl,
    String? duration,
    String? channel,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ExerciseVideoModel(
      id: id ?? this.id,
      title: title ?? this.title,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      youtubeUrl: youtubeUrl ?? this.youtubeUrl,
      duration: duration ?? this.duration,
      channel: channel ?? this.channel,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

/// Data awal video olahraga (offline fallback & auto-seed Firestore)
const List<ExerciseVideoModel> initialExerciseVideoList = [
  ExerciseVideoModel(
    id: 'vid_1',
    title: 'Latihan Kekuatan Tulang & Pencegahan Osteoporosis',
    thumbnailUrl: 'https://img.youtube.com/vi/YiA_n0q18LA/hqdefault.jpg',
    youtubeUrl: 'https://youtu.be/YiA_n0q18LA?si=pM-L8GgM2hOOL4xw',
    duration: '15:40',
    channel: 'Osteo Fit Official',
  ),
  ExerciseVideoModel(
    id: 'vid_2',
    title: '5 Gerakan Senam Sendi dan Tulang untuk Lansia',
    thumbnailUrl: 'https://img.youtube.com/vi/4SC08njbEhY/hqdefault.jpg',
    youtubeUrl: 'https://youtu.be/4SC08njbEhY?si=BiWHycyUoLqr4BT4',
    duration: '12:25',
    channel: 'Sehat Bersama Dokter',
  ),
  ExerciseVideoModel(
    id: 'vid_3',
    title: 'Panduan Gerakan Peregangan Mandiri di Rumah',
    thumbnailUrl: 'https://img.youtube.com/vi/YT3M7TKziRA/hqdefault.jpg',
    youtubeUrl: 'https://youtu.be/YT3M7TKziRA?si=bURHKJXIwEJGmxNK',
    duration: '10:15',
    channel: 'Fisioterapi Indonesia',
  ),
];
