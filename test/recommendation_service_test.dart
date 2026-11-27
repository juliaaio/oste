import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oste/features/screening/hasil_page.dart';
import 'package:oste/models/recommendation_model.dart';
import 'package:oste/services/recommendation_service.dart';

void main() {
  group('1. Recommendation Model Tests', () {
    test('Recommendation model holds all required fields and converts to/from Map', () {
      const rec = Recommendation(
        title: 'Tingkatkan Asupan Kalsium',
        description: 'Kalsium membantu menjaga kepadatan tulang.',
        icon: Icons.science_outlined,
        sourceName: 'International Osteoporosis Foundation',
        sourceUrl: 'https://www.osteoporosis.foundation/educational-hub/topic/calcium',
        emoji: '🦴',
      );

      expect(rec.title, equals('Tingkatkan Asupan Kalsium'));
      expect(rec.description, equals('Kalsium membantu menjaga kepadatan tulang.'));
      expect(rec.icon, equals(Icons.science_outlined));
      expect(rec.sourceName, equals('International Osteoporosis Foundation'));
      expect(rec.sourceUrl, equals('https://www.osteoporosis.foundation/educational-hub/topic/calcium'));
      expect(rec.emoji, equals('🦴'));

      final map = rec.toMap();
      expect(map['title'], equals('Tingkatkan Asupan Kalsium'));
      expect(map['sourceName'], equals('International Osteoporosis Foundation'));
      expect(map['sourceUrl'], equals('https://www.osteoporosis.foundation/educational-hub/topic/calcium'));
      expect(map['emoji'], equals('🦴'));

      final fromMapRec = Recommendation.fromMap(map);
      expect(fromMapRec.title, equals(rec.title));
      expect(fromMapRec.sourceName, equals(rec.sourceName));
      expect(fromMapRec.sourceUrl, equals(rec.sourceUrl));
    });
  });

  group('2. Personalized & Evidence-Based Recommendation Generation Tests', () {
    final service = RecommendationService();

    test('Generates Calcium recommendation when Calcium Intake = Low / Rendah', () {
      final items = [
        const PredictionItem(
          icon: Icons.science_outlined,
          label: 'Asupan kalsium',
          value: 'Rendah (<600 mg/hari)',
        ),
      ];

      final recs = service.generateRecommendations(predictionData: items);
      expect(recs.any((r) => r.title.contains('Kalsium')), isTrue);
      final calcium = recs.firstWhere((r) => r.title.contains('Kalsium'));
      expect(calcium.sourceName, equals('International Osteoporosis Foundation'));
      expect(calcium.sourceUrl, contains('osteoporosis.foundation'));
      expect(calcium.emoji, equals('🦴'));
    });

    test('Generates Vitamin D recommendation when Vitamin D = Insufficient / Tidak Cukup', () {
      final items = [
        const PredictionItem(
          icon: Icons.wb_sunny_outlined,
          label: 'Asupan vitamin D',
          value: 'Tidak cukup (<600 IU/hari)',
        ),
      ];

      final recs = service.generateRecommendations(predictionData: items);
      expect(recs.any((r) => r.title.contains('Vitamin D')), isTrue);
      final vitD = recs.firstWhere((r) => r.title.contains('Vitamin D'));
      expect(vitD.sourceName, contains('NIH'));
      expect(vitD.sourceUrl, contains('nih.gov'));
      expect(vitD.emoji, equals('☀️'));
    });

    test('Generates Physical Activity recommendation when Activity = Sedentary / Kurang Aktif', () {
      final items = [
        const PredictionItem(
          icon: Icons.directions_run_rounded,
          label: 'Aktivitas fisik',
          value: 'Kurang aktif (Sedentary)',
        ),
      ];

      final recs = service.generateRecommendations(predictionData: items);
      expect(recs.any((r) => r.title.contains('Aktivitas Fisik')), isTrue);
      final act = recs.firstWhere((r) => r.title.contains('Aktivitas Fisik'));
      expect(act.sourceName, equals('Bone Health & Osteoporosis Foundation'));
      expect(act.sourceUrl, contains('bonehealthandosteoporosis.org'));
      expect(act.emoji, equals('🏃'));
    });

    test('Generates Smoking cessation recommendation when Smoking = Ya / Yes', () {
      final items = [
        const PredictionItem(
          icon: Icons.smoke_free_rounded,
          label: 'Merokok',
          value: 'Ya',
        ),
      ];

      final recs = service.generateRecommendations(predictionData: items);
      expect(recs.any((r) => r.title.contains('Merokok')), isTrue);
      final smoke = recs.firstWhere((r) => r.title.contains('Merokok'));
      expect(smoke.sourceName, contains('CDC'));
      expect(smoke.sourceUrl, contains('cdc.gov'));
      expect(smoke.emoji, equals('🚭'));
    });

    test('Generates Alcohol limitation recommendation when Alcohol = Ya / Sedang', () {
      final items = [
        const PredictionItem(
          icon: Icons.local_bar_outlined,
          label: 'Konsumsi alkohol',
          value: 'Ya (Sedang)',
        ),
      ];

      final recs = service.generateRecommendations(predictionData: items);
      expect(recs.any((r) => r.title.contains('Alkohol')), isTrue);
      final alc = recs.firstWhere((r) => r.title.contains('Alkohol'));
      expect(alc.sourceName, contains('NIH'));
      expect(alc.sourceUrl, contains('nih.gov'));
      expect(alc.emoji, equals('🍷'));
    });

    test('Generates Fracture recommendation when Prior Fractures = Ya', () {
      final items = [
        const PredictionItem(
          icon: Icons.healing_rounded,
          label: 'Riwayat patah tulang',
          value: 'Ya',
        ),
      ];

      final recs = service.generateRecommendations(predictionData: items);
      expect(
        recs.any((r) => r.title.contains('spesialis') || r.description.contains('patah tulang')),
        isTrue,
      );
      final frac = recs.firstWhere((r) => r.title.contains('spesialis') || r.description.contains('patah tulang'));
      expect(frac.sourceName, equals('International Osteoporosis Foundation'));
      expect(frac.sourceUrl, contains('osteoporosis.foundation'));
    });

    test('Generates Medical Condition & Medication recommendations when present', () {
      final items = [
        const PredictionItem(
          icon: Icons.medical_services_outlined,
          label: 'Kondisi medis',
          value: 'Hipertiroidisme',
        ),
        const PredictionItem(
          icon: Icons.medication_outlined,
          label: 'Penggunaan obat',
          value: 'Kortikosteroid',
        ),
      ];

      final recs = service.generateRecommendations(predictionData: items);
      expect(recs.any((r) => r.title.contains('Kondisi Medis')), isTrue);
      expect(recs.any((r) => r.title.contains('Obat')), isTrue);
    });

    test('Generates recommendations from raw input Map', () {
      final inputMap = {
        'Calcium Intake': 'Low',
        'Vitamin D Intake': 'Insufficient',
        'Physical Activity': 'Sedentary',
        'Smoking': 'Yes',
        'Alcohol Consumption': 'Moderate',
        'Prior Fractures': 'Yes',
        'Medical Conditions': 'Rheumatoid Arthritis',
        'Medications': 'Corticosteroids',
      };

      final recs = service.generateRecommendations(inputMap: inputMap);
      expect(recs.any((r) => r.title.contains('Kalsium')), isTrue);
      expect(recs.any((r) => r.title.contains('Vitamin D')), isTrue);
      expect(recs.any((r) => r.title.contains('Aktivitas Fisik')), isTrue);
      expect(recs.any((r) => r.title.contains('Merokok')), isTrue);
      expect(recs.any((r) => r.title.contains('Alkohol')), isTrue);
      expect(recs.any((r) => r.title.contains('Kondisi Medis')), isTrue);
      expect(recs.any((r) => r.title.contains('Obat')), isTrue);
    });

    test('Sources only belong to accredited medical organizations', () {
      const allowedDomains = [
        'osteoporosis.foundation',
        'nih.gov',
        'bonehealthandosteoporosis.org',
        'cdc.gov',
        'who.int',
        'kemkes.go.id',
      ];

      final inputMap = {
        'Calcium Intake': 'Low',
        'Vitamin D Intake': 'Insufficient',
        'Physical Activity': 'Sedentary',
        'Smoking': 'Yes',
        'Alcohol Consumption': 'Moderate',
        'Prior Fractures': 'Yes',
      };

      final recs = service.generateRecommendations(inputMap: inputMap, isPositive: true);
      for (final rec in recs) {
        final uri = Uri.parse(rec.sourceUrl);
        final matches = allowedDomains.any((d) => uri.host.contains(d));
        expect(matches, isTrue, reason: 'URL ${rec.sourceUrl} must be from credible medical domain');
      }
    });
  });

  group('3. UI Recommendation Card & External Link Tests', () {
    testWidgets('HasilScreeningPage renders evidence-based recommendation cards with source and link button', (WidgetTester tester) async {
      final customPredictionData = [
        const PredictionItem(
          icon: Icons.science_outlined,
          label: 'Asupan kalsium',
          value: 'Rendah',
        ),
        const PredictionItem(
          icon: Icons.wb_sunny_outlined,
          label: 'Asupan vitamin D',
          value: 'Tidak cukup',
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: HasilScreeningPage(
            scorePercentage: 35,
            modelConfidence: 85.0,
            prediction: 0,
            predictionData: customPredictionData,
            autoSave: false,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Memeriksa header Rekomendasi
      expect(find.text('Rekomendasi'), findsOneWidget);

      // Memeriksa kartu kalsium
      expect(find.text('Tingkatkan Asupan Kalsium'), findsOneWidget);
      expect(find.text('International Osteoporosis Foundation'), findsOneWidget);

      // Memeriksa kartu vitamin D
      expect(find.text('Tingkatkan Asupan Vitamin D'), findsOneWidget);
      expect(find.text('National Institutes of Health (NIH)'), findsOneWidget);

      // Memeriksa label sumber
      expect(find.text('📖 Sumber:'), findsWidgets);

      // Memeriksa tombol aksi Pelajari Selengkapnya beserta ikon link eksternal
      expect(find.text('Pelajari Selengkapnya'), findsWidgets);
      expect(find.byIcon(Icons.open_in_new_rounded), findsWidgets);
    });
  });
}
