import 'package:flutter/material.dart';

/// Model representasi rekomendasi kesehatan tulang berbasis bukti klinis (evidence-based)
class Recommendation {
  final String title;
  final String description;
  final IconData icon;
  final String sourceName;
  final String sourceUrl;
  final String? emoji;

  const Recommendation({
    required this.title,
    required this.description,
    required this.icon,
    required this.sourceName,
    required this.sourceUrl,
    this.emoji,
  });

  /// Konversi ke Map untuk keperluan serialisasi atau testing
  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'sourceName': sourceName,
      'sourceUrl': sourceUrl,
      'emoji': emoji,
    };
  }

  /// Factory untuk membuat Recommendation dari Map
  factory Recommendation.fromMap(Map<String, dynamic> map) {
    return Recommendation(
      title: map['title'] as String? ?? '',
      description: map['description'] as String? ?? '',
      icon: Icons.lightbulb_outline_rounded,
      sourceName: map['sourceName'] as String? ?? 'Kemenkes RI',
      sourceUrl: map['sourceUrl'] as String? ?? 'https://kemkes.go.id',
      emoji: map['emoji'] as String?,
    );
  }

  @override
  String toString() =>
      'Recommendation(title: $title, source: $sourceName, url: $sourceUrl)';

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Recommendation &&
        other.title == title &&
        other.description == description &&
        other.sourceName == sourceName &&
        other.sourceUrl == sourceUrl;
  }

  @override
  int get hashCode =>
      title.hashCode ^
      description.hashCode ^
      sourceName.hashCode ^
      sourceUrl.hashCode;
}
