import 'package:flutter/material.dart';
import 'package:oste/features/screening/hasil_page.dart';
import 'package:oste/models/recommendation_model.dart';

/// Service untuk membangkitkan rekomendasi kesehatan tulang berbasis bukti (evidence-based)
/// dan dipersonalisasi berdasarkan faktor risiko pengguna
class RecommendationService {
  static final RecommendationService _instance =
      RecommendationService._internal();

  factory RecommendationService() => _instance;

  RecommendationService._internal();

  // ---------------------------------------------------------------------------
  // Definisi Katalog Rekomendasi Resmi (Evidence-Based Catalog)
  // ---------------------------------------------------------------------------

  static const Recommendation calciumRec = Recommendation(
    title: 'Tingkatkan Asupan Kalsium',
    description:
        'Memenuhi kebutuhan kalsium harian (1.000–1.200 mg) melalui makanan kaya kalsium atau suplemen membantu menjaga kepadatan mineral tulang.',
    icon: Icons.science_outlined,
    emoji: '🦴',
    sourceName: 'International Osteoporosis Foundation',
    sourceUrl: 'https://www.osteoporosis.foundation/educational-hub/topic/calcium',
  );

  static const Recommendation vitaminDRec = Recommendation(
    title: 'Tingkatkan Asupan Vitamin D',
    description:
        'Vitamin D esensial untuk penyerapan kalsium di saluran cerna dan menjaga kekuatan otot agar tidak mudah jatuh.',
    icon: Icons.wb_sunny_outlined,
    emoji: '☀️',
    sourceName: 'National Institutes of Health (NIH)',
    sourceUrl: 'https://ods.od.nih.gov/factsheets/VitaminD-Consumer/',
  );

  static const Recommendation physicalActivityRec = Recommendation(
    title: 'Tingkatkan Aktivitas Fisik & Latihan Beban',
    description:
        'Latihan beban tubuh (weight-bearing) dan latihan penguatan otot secara teratur merangsang pembentukan sel tulang baru.',
    icon: Icons.directions_run_rounded,
    emoji: '🏃',
    sourceName: 'Bone Health & Osteoporosis Foundation',
    sourceUrl:
        'https://www.bonehealthandosteoporosis.org/preventing-fractures/exercise-to-stay-healthy/',
  );

  static const Recommendation smokingRec = Recommendation(
    title: 'Hentikan Kebiasaan Merokok',
    description:
        'Zat racun rokok menghambat sel pembentuk tulang (osteoblas) dan menurunkan efisiensi penyerapan kalsium.',
    icon: Icons.smoke_free_rounded,
    emoji: '🚭',
    sourceName: 'Centers for Disease Control and Prevention (CDC)',
    sourceUrl:
        'https://www.cdc.gov/tobacco/campaign/tips/diseases/osteoporosis.html',
  );

  static const Recommendation alcoholRec = Recommendation(
    title: 'Batasi Konsumsi Alkohol',
    description:
        'Konsumsi alkohol berlebih mengganggu keseimbangan kalsium, metabolisme hormon tulang, dan meningkatkan risiko terjatuh.',
    icon: Icons.local_bar_outlined,
    emoji: '🍷',
    sourceName: 'National Institutes of Health (NIH)',
    sourceUrl:
        'https://www.bones.nih.gov/health-info/bone/osteoporosis/conditions-behaviors/alcohol',
  );

  static const Recommendation fractureRec = Recommendation(
    title: 'Konsultasikan dengan dokter spesialis tulang.',
    description:
        'Lakukan pemeriksaan lebih lanjut (misalnya DEXA Scan). Riwayat patah tulang merupakan indikator penting perlunya evaluasi medis lanjutan.',
    icon: Icons.healing_rounded,
    emoji: '🩺',
    sourceName: 'International Osteoporosis Foundation',
    sourceUrl: 'https://www.osteoporosis.foundation/patients/diagnosis',
  );

  static const Recommendation medicalConditionRec = Recommendation(
    title: 'Edukasi Kondisi Medis & Kesehatan Tulang',
    description:
        'Beberapa kondisi medis kronis (seperti diabetes atau gangguan tiroid) dapat memicu osteoporosis sekunder dan memerlukan perhatian khusus.',
    icon: Icons.medical_services_outlined,
    emoji: '🏥',
    sourceName: 'Bone Health & Osteoporosis Foundation',
    sourceUrl:
        'https://www.bonehealthandosteoporosis.org/patients/what-is-osteoporosis/secondary-osteoporosis/',
  );

  static const Recommendation medicationRec = Recommendation(
    title: 'Edukasi Penggunaan Obat Jangka Panjang',
    description:
        'Penggunaan obat-obatan tertentu (seperti kortikosteroid) dapat memengaruhi metabolisme tulang. Diskusikan dengan dokter mengenai perlindungan tulang.',
    icon: Icons.medication_outlined,
    emoji: '💊',
    sourceName: 'National Institutes of Health (NIH)',
    sourceUrl:
        'https://www.bones.nih.gov/health-info/bone/osteoporosis/conditions-behaviors/medication-associated',
  );

  static const Recommendation doctorConsultationRec = Recommendation(
    title: 'Konsultasikan dengan dokter spesialis tulang.',
    description:
        'Lakukan pemeriksaan lebih lanjut (misalnya DEXA Scan) untuk evaluasi kepadatan mineral tulang secara menyeluruh.',
    icon: Icons.person_rounded,
    emoji: '👨‍⚕️',
    sourceName: 'International Osteoporosis Foundation',
    sourceUrl: 'https://www.osteoporosis.foundation/patients/diagnosis',
  );

  static const Recommendation dexaScanRec = Recommendation(
    title: 'Lakukan pemeriksaan lebih lanjut (misalnya DEXA Scan).',
    description:
        'Pemeriksaan Dual-Energy X-ray Absorptiometry (DEXA) adalah standar baku emas (gold standard) untuk mengukur kepadatan mineral tulang secara akurat.',
    icon: Icons.biotech_rounded,
    emoji: '🔬',
    sourceName: 'International Osteoporosis Foundation',
    sourceUrl: 'https://www.osteoporosis.foundation/patients/diagnosis',
  );

  static const Recommendation healthyLifestyleRec = Recommendation(
    title: 'Tetap pertahankan pola hidup sehat.',
    description:
        'Pola makan bergizi seimbang, aktif bergerak, dan asupan nutrisi yang cukup membantu mempertahankan kekuatan tulang sepanjang usia.',
    icon: Icons.health_and_safety_rounded,
    emoji: '🥗',
    sourceName: 'Bone Health & Osteoporosis Foundation',
    sourceUrl:
        'https://www.bonehealthandosteoporosis.org/patients/treatment/nutrition/',
  );

  static const Recommendation routineScreeningRec = Recommendation(
    title: 'Lakukan skrining secara berkala.',
    description:
        'Osteoporosis kerap tidak bergejala pada fase awal. Skrining dan pemantauan berkala penting untuk pencegahan dini.',
    icon: Icons.calendar_today_rounded,
    emoji: '📋',
    sourceName: 'World Health Organization (WHO)',
    sourceUrl:
        'https://www.who.int/news-room/fact-sheets/detail/musculoskeletal-conditions',
  );

  // ---------------------------------------------------------------------------
  // Metode Utama Pembangkitan Rekomendasi
  // ---------------------------------------------------------------------------

  /// Menghasilkan daftar rekomendasi personal berbasis data jawaban skrining pengguna
  List<Recommendation> generateRecommendations({
    List<PredictionItem>? predictionData,
    Map<String, dynamic>? inputMap,
    List<String>? stringRecommendations,
    bool isPositive = false,
  }) {
    final results = <Recommendation>[];

    // Jika ada data input mentah (Map), ekstrak faktor risiko
    if (inputMap != null && inputMap.isNotEmpty) {
      _extractFromInputMap(inputMap, results, isPositive);
    }
    // Jika ada predictionData (List<PredictionItem>), ekstrak faktor risiko
    else if (predictionData != null && predictionData.isNotEmpty) {
      _extractFromPredictionItems(predictionData, results, isPositive);
    }
    // Jika hanya ada list string rekomendasi dari riwayat/API
    else if (stringRecommendations != null && stringRecommendations.isNotEmpty) {
      _extractFromStringList(stringRecommendations, results, isPositive);
    }

    // Jika pengguna terindikasi risiko tinggi namun belum ada rekomendasi dokter/DEXA
    if (isPositive) {
      if (!results.any((r) => r.title.contains('dokter'))) {
        results.insert(0, doctorConsultationRec);
      }
      if (!results.any((r) => r.title.contains('DEXA') || r.description.contains('DEXA'))) {
        results.insert(1, dexaScanRec);
      }
    }

    // Jika rekomendasi masih sedikit (kurang dari 2), lengkapi dengan rekomendasi preventif
    if (results.length < 2) {
      if (!isPositive) {
        if (!results.contains(healthyLifestyleRec)) {
          results.add(healthyLifestyleRec);
        }
        if (!results.contains(routineScreeningRec)) {
          results.add(routineScreeningRec);
        }
      } else {
        if (!results.contains(calciumRec)) {
          results.add(calciumRec);
        }
        if (!results.contains(physicalActivityRec)) {
          results.add(physicalActivityRec);
        }
      }
    }

    return results;
  }

  void _extractFromPredictionItems(
    List<PredictionItem> items,
    List<Recommendation> results,
    bool isPositive,
  ) {
    if (isPositive) {
      results.add(doctorConsultationRec);
      results.add(dexaScanRec);
    }

    for (final item in items) {
      final label = item.label.toLowerCase();
      final val = item.value.toLowerCase().trim();

      // Kalsium: Low / Rendah / Kurang
      if (label.contains('kalsium')) {
        if (val.contains('rendah') || val.contains('low') || val.contains('kurang')) {
          _addUnique(results, calciumRec);
        }
      }

      // Vitamin D: Insufficient / Tidak Cukup / Kurang / Rendah
      if (label.contains('vitamin d') || label.contains('vitamin')) {
        if (val.contains('tidak cukup') ||
            val.contains('insufficient') ||
            val.contains('kurang') ||
            val.contains('rendah')) {
          _addUnique(results, vitaminDRec);
        }
      }

      // Aktivitas Fisik: Sedentary / Kurang Aktif / Tidak Aktif / Rendah
      if (label.contains('aktivitas') || label.contains('fisik')) {
        if (val.contains('sedentary') ||
            val.contains('kurang aktif') ||
            val.contains('tidak aktif') ||
            val.contains('rendah')) {
          _addUnique(results, physicalActivityRec);
        }
      }

      // Merokok: Ya / Yes / Aktif
      if (label.contains('merokok') || label.contains('smoking')) {
        if (val == 'ya' || val == 'yes' || val == 'aktif') {
          _addUnique(results, smokingRec);
        }
      }

      // Alkohol: Ya / Yes / Sedang / Moderate / Berlebihan
      if (label.contains('alkohol') || label.contains('alcohol')) {
        if (val == 'ya' ||
            val == 'yes' ||
            val.contains('sedang') ||
            val.contains('moderate') ||
            val.contains('berlebih')) {
          _addUnique(results, alcoholRec);
        }
      }

      // Riwayat Patah Tulang: Ya / Yes
      if (label.contains('patah tulang') || label.contains('fracture')) {
        if (val == 'ya' || val == 'yes') {
          _addUnique(results, fractureRec);
        }
      }

      // Kondisi Medis: Bukan 'tidak ada' / 'none' / '-'
      if (label.contains('kondisi medis') || label.contains('medical')) {
        if (val != 'tidak ada' &&
            val != 'none' &&
            val != 'tidak' &&
            val != '-' &&
            val.isNotEmpty) {
          _addUnique(results, medicalConditionRec);
        }
      }

      // Penggunaan Obat: Bukan 'tidak ada' / 'none' / '-'
      if (label.contains('obat') || label.contains('medication')) {
        if (val != 'tidak ada' &&
            val != 'none' &&
            val != 'tidak' &&
            val != '-' &&
            val.isNotEmpty) {
          _addUnique(results, medicationRec);
        }
      }
    }

    if (!isPositive) {
      _addUnique(results, healthyLifestyleRec);
      _addUnique(results, routineScreeningRec);
    }
  }

  void _extractFromInputMap(
    Map<String, dynamic> input,
    List<Recommendation> results,
    bool isPositive,
  ) {
    if (isPositive) {
      results.add(doctorConsultationRec);
      results.add(dexaScanRec);
    }

    final calcium = input['Calcium Intake']?.toString().toLowerCase() ?? '';
    if (calcium.contains('low') || calcium.contains('rendah') || calcium.contains('kurang')) {
      _addUnique(results, calciumRec);
    }

    final vitD = input['Vitamin D Intake']?.toString().toLowerCase() ?? '';
    if (vitD.contains('insufficient') || vitD.contains('tidak') || vitD.contains('kurang')) {
      _addUnique(results, vitaminDRec);
    }

    final act = input['Physical Activity']?.toString().toLowerCase() ?? '';
    if (act.contains('sedentary') || act.contains('kurang') || act.contains('rendah')) {
      _addUnique(results, physicalActivityRec);
    }

    final smoking = input['Smoking']?.toString().toLowerCase() ?? '';
    if (smoking == 'yes' || smoking == 'ya' || smoking == '1') {
      _addUnique(results, smokingRec);
    }

    final alcohol = input['Alcohol Consumption']?.toString().toLowerCase() ?? '';
    if (alcohol == 'yes' || alcohol == 'ya' || alcohol == '1' || alcohol.contains('moderate')) {
      _addUnique(results, alcoholRec);
    }

    final fracture = input['Prior Fractures']?.toString().toLowerCase() ?? '';
    if (fracture == 'yes' || fracture == 'ya' || fracture == '1') {
      _addUnique(results, fractureRec);
    }

    final medCond = input['Medical Conditions']?.toString().toLowerCase() ?? '';
    if (medCond.isNotEmpty && medCond != 'none' && medCond != 'tidak ada' && medCond != '-') {
      _addUnique(results, medicalConditionRec);
    }

    final med = input['Medications']?.toString().toLowerCase() ?? '';
    if (med.isNotEmpty && med != 'none' && med != 'tidak ada' && med != '-') {
      _addUnique(results, medicationRec);
    }

    if (!isPositive) {
      _addUnique(results, healthyLifestyleRec);
      _addUnique(results, routineScreeningRec);
    }
  }

  void _extractFromStringList(
    List<String> list,
    List<Recommendation> results,
    bool isPositive,
  ) {
    for (final text in list) {
      final t = text.toLowerCase();
      if (t.contains('dokter') || t.contains('spesialis')) {
        _addUnique(results, doctorConsultationRec);
      } else if (t.contains('dexa') || t.contains('pemeriksaan lebih lanjut')) {
        _addUnique(results, dexaScanRec);
      } else if (t.contains('kalsium') && t.contains('vitamin')) {
        _addUnique(results, calciumRec);
        _addUnique(results, vitaminDRec);
      } else if (t.contains('kalsium')) {
        _addUnique(results, calciumRec);
      } else if (t.contains('vitamin')) {
        _addUnique(results, vitaminDRec);
      } else if (t.contains('olahraga') || t.contains('beban') || t.contains('aktivitas')) {
        _addUnique(results, physicalActivityRec);
      } else if (t.contains('merokok') || t.contains('rokok')) {
        _addUnique(results, smokingRec);
      } else if (t.contains('alkohol')) {
        _addUnique(results, alcoholRec);
      } else if (t.contains('pola hidup')) {
        _addUnique(results, healthyLifestyleRec);
      } else if (t.contains('skrining')) {
        _addUnique(results, routineScreeningRec);
      } else {
        // Fallback rekomendasi generik berbasis bukti
        results.add(Recommendation(
          title: text,
          description:
              'Edukasi dan anjuran pencegahan osteoporosis berdasarkan panduan kesehatan klinis.',
          icon: Icons.check_circle_outline_rounded,
          emoji: '💡',
          sourceName: 'International Osteoporosis Foundation',
          sourceUrl: 'https://www.osteoporosis.foundation/',
        ));
      }
    }
  }

  void _addUnique(List<Recommendation> list, Recommendation item) {
    if (!list.any((r) => r.title == item.title || r.sourceUrl == item.sourceUrl)) {
      list.add(item);
    }
  }
}
