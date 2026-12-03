import 'package:flutter/material.dart';
import 'package:oste/features/screening/hasil_page.dart';
import 'package:oste/features/history/models/history_model.dart';
import 'package:oste/services/api_service.dart';
import 'package:oste/services/history_service.dart';
import 'package:oste/services/user_service.dart';
/// Palet warna utama halaman Skrining Osteoporosis
class _ScreeningColors {
  static const Color background = Color(0xFFFAF9F5);
  static const Color cardBg = Colors.white;
  static const Color textDark = Color(0xFF1E293B);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textPlaceholder = Color(0xFF94A3B8);
  static const Color primaryYellow = Color(0xFFFBBF24);
  static const Color selectedBlue = Color(0xFF2563EB);
  static const Color borderLight = Color(0xFFF1F5F9);
  static const Color inputBorder = Color(0xFFE2E8F0);
  static const Color inputBg = Color(0xFFF8FAFC);
  static const Color bannerBg = Color(0xFFFFF7D6);
  static const Color bannerBorder = Color(0xFFFDE68A);
  static const Color bmiCardBg = Color(0xFFFFF8E7);
  static const Color bmiCardBorder = Color(0xFFFDE68A);
}

/// Halaman Skrining Osteoporosis
class ScreeningPage extends StatefulWidget {
  const ScreeningPage({super.key});

  @override
  State<ScreeningPage> createState() => _ScreeningPageState();
}

class _ScreeningPageState extends State<ScreeningPage> {
  // Controller untuk input teks (Umur, Tinggi, Berat)
  final TextEditingController _ageController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();

  // State pilihan jawaban (tanpa Hormonal_Changes)
  String? _selectedGender;
  String? _selectedRace;
  String? _selectedAlcohol;
  String? _selectedSmoking;
  String? _selectedCalcium;
  String? _selectedVitaminD;
  String? _selectedPhysicalActivity;
  String? _selectedMedicalCondition;
  String? _selectedMedication;
  String? _selectedFractureHistory;
  String? _selectedFamilyHistory;

  // State loading untuk HTTP request
  bool _isLoading = false;

  // State perhitungan BMI
  double? _calculatedBmi;
  String? _calculatedBmiCategory;

  @override
  void initState() {
    super.initState();
    _heightController.addListener(_calculateBmi);
    _weightController.addListener(_calculateBmi);
  }

  @override
  void dispose() {
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  void _calculateBmi() {
    final heightText = _heightController.text.trim().replaceAll(',', '.');
    final weightText = _weightController.text.trim().replaceAll(',', '.');

    final height = double.tryParse(heightText);
    final weight = double.tryParse(weightText);

    if (height != null && weight != null && height > 0 && weight > 0) {
      final heightInM = height / 100.0;
      final bmi = weight / (heightInM * heightInM);
      String category;
      if (bmi < 18.5) {
        category = 'Kurus';
      } else if (bmi < 25.0) {
        category = 'Normal';
      } else if (bmi < 30.0) {
        category = 'Berlebih';
      } else {
        category = 'Obesitas';
      }

      setState(() {
        _calculatedBmi = bmi;
        _calculatedBmiCategory = category;
      });
    } else {
      if (_calculatedBmi != null || _calculatedBmiCategory != null) {
        setState(() {
          _calculatedBmi = null;
          _calculatedBmiCategory = null;
        });
      }
    }
  }

  /// Validasi form dan kirim ke FastAPI secara async
  Future<void> _onSubmit() async {
    final isAgeFilled     = _ageController.text.trim().isNotEmpty;
    final isHeightFilled  = _heightController.text.trim().isNotEmpty;
    final isWeightFilled  = _weightController.text.trim().isNotEmpty;

    if (!isAgeFilled ||
        _selectedGender == null ||
        !isHeightFilled ||
        !isWeightFilled ||
        _selectedRace == null ||
        _selectedAlcohol == null ||
        _selectedSmoking == null ||
        _selectedCalcium == null ||
        _selectedVitaminD == null ||
        _selectedPhysicalActivity == null ||
        _selectedMedicalCondition == null ||
        _selectedMedication == null ||
        _selectedFractureHistory == null ||
        _selectedFamilyHistory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Mohon lengkapi semua pertanyaan sebelum melanjutkan.',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    final age         = int.tryParse(_ageController.text.trim()) ?? 0;
    final height      = double.tryParse(_heightController.text.trim().replaceAll(',', '.')) ?? 0;
    final weight      = double.tryParse(_weightController.text.trim().replaceAll(',', '.')) ?? 0;
    final bmiCategory = _calculatedBmiCategory ?? 'Normal';

    final payload = buildScreeningPayload(
      age:              age,
      gender:           _selectedGender!,
      familyHistory:    _selectedFamilyHistory!,
      race:             _selectedRace!,
      bmiCategory:      bmiCategory,
      alcohol:          _selectedAlcohol!,
      smoking:          _selectedSmoking!,
      calcium:          _selectedCalcium!,
      vitaminD:         _selectedVitaminD!,
      physicalActivity: _selectedPhysicalActivity!,
      medicalCondition: _selectedMedicalCondition!,
      medication:       _selectedMedication!,
      fractureHistory:  _selectedFractureHistory!,
    );

    try {
      // 1. Kirim ke FastAPI
      final apiResponse = await ApiService().predict(payload);

      // 2. Interpretasi hasil
      final interp = interpretApiResponse(apiResponse);

      // 3. Bangun predictionItems untuk ditampilkan
      final predictionItems = buildPredictionItems(
        age:              age,
        gender:           _selectedGender!,
        familyHistory:    _selectedFamilyHistory!,
        race:             _selectedRace!,
        height:           height,
        weight:           weight,
        bmiCategory:      bmiCategory,
        alcohol:          _selectedAlcohol!,
        smoking:          _selectedSmoking!,
        calcium:          _selectedCalcium!,
        vitaminD:         _selectedVitaminD!,
        physicalActivity: _selectedPhysicalActivity!,
        medicalCondition: _selectedMedicalCondition!,
        medication:       _selectedMedication!,
        fractureHistory:  _selectedFractureHistory!,
      );

      // 4. Simpan ke Firestore (non-blocking)
      final docId = await ApiService().saveToFirestore(
        payload:         payload,
        apiResponse:     apiResponse,
        recommendations: interp.recommendations,
        riskTitle:       interp.riskTitle,
        riskDescription: interp.riskDescription,
        statusHasil:     interp.statusHasil,
      );

      // 5. Simpan ke HistoryService in-memory
      final now = DateTime.now();
      final timeStr =
          'Pukul ${now.hour.toString().padLeft(2, '0')}.${now.minute.toString().padLeft(2, '0')} WIB';
      final currentUser = UserService().currentUser;
      final patientName = (currentUser != null && currentUser.name.isNotEmpty)
          ? currentUser.name
          : 'Pasien';

      HistoryService().addScreening(
        HistoryModel.fromScreening(
          id:              docId,
          tanggal:         now,
          waktu:           timeStr,
          probabilitas:    apiResponse.probability.toInt(),
          status:          interp.statusHasil,
          isPositive:      interp.isPositive,
          riskCategory:    interp.riskCategory,
          summary:         interp.riskDescription,
          modelConfidence: apiResponse.confidence,
          predictionData:  predictionItems,
          recommendations: interp.recommendations,
          patientName:     patientName,
          patientId:       currentUser?.uid,
          patientNorm:     currentUser?.norm,
        ),
      );

      if (!mounted) return;
      setState(() => _isLoading = false);

      // 6. Navigasi ke halaman hasil
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => HasilScreeningPage(
            scorePercentage: apiResponse.probability,
            modelConfidence: apiResponse.confidence,
            prediction:      apiResponse.prediction,
            riskTitle:       interp.riskTitle,
            riskDescription: interp.riskDescription,
            predictionData:  predictionItems,
            recommendations: interp.recommendations,
            screeningId:     docId,
            autoSave:        false, // sudah disimpan di sini
            source:          'screening',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst('Exception: ', ''),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          backgroundColor: const Color(0xFFEF4444),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _ScreeningColors.background,
      appBar: AppBar(
        backgroundColor: _ScreeningColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.chevron_left_rounded,
            size: 30,
            color: _ScreeningColors.textDark,
          ),
          onPressed: () => Navigator.maybePop(context),
        ),
        title: const Text(
          'Skrining Osteoporosis',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: _ScreeningColors.textDark,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // -------------------------------------------------------------
              // Banner Card Atas
              // -------------------------------------------------------------
              Container(
                decoration: BoxDecoration(
                  color: _ScreeningColors.bannerBg,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _ScreeningColors.bannerBorder,
                    width: 1.2,
                  ),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Karakter maskot tulang
                    SizedBox(
                      width: 90,
                      height: 90,
                      child: Image.asset(
                        'assets/images/bone_character.png',
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Kenali Risikomu,\nJaga Tulangmu',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: _ScreeningColors.textDark,
                              height: 1.25,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Isi pertanyaan berikut dengan benar\nuntuk mengetahui risiko\nosteoporosis\nAnda.',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w400,
                              color: _ScreeningColors.textMuted,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // -------------------------------------------------------------
              // 1. Umur
              // -------------------------------------------------------------
              QuestionCard(
                title: '1.  Umur',
                subtitle: 'Berapa usia Anda saat ini?',
                child: CustomTextField(
                  controller: _ageController,
                  hintText: 'Masukkan umur Anda',
                  unitText: 'tahun',
                ),
              ),
              const SizedBox(height: 14),

              // -------------------------------------------------------------
              // 2. Jenis kelamin (Horizontal)
              // -------------------------------------------------------------
              QuestionCard(
                title: '2.  Jenis kelamin',
                subtitle: 'Apa jenis kelamin Anda?',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomRadioButton<String>(
                      value: 'Perempuan',
                      groupValue: _selectedGender,
                      label: 'Perempuan',
                      onChanged: (val) => setState(() => _selectedGender = val),
                    ),

                    const SizedBox(height: 12),

                    CustomRadioButton<String>(
                      value: 'Laki-laki',
                      groupValue: _selectedGender,
                      label: 'Laki-laki',
                      onChanged: (val) => setState(() => _selectedGender = val),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              

              // -------------------------------------------------------------
              // 3. Tinggi badan
              // -------------------------------------------------------------
              QuestionCard(
                title: '3.  Tinggi badan',
                subtitle: 'Berapa tinggi badan Anda?',
                child: CustomTextField(
                  controller: _heightController,
                  hintText: 'Masukkan tinggi badan',
                  unitText: 'cm',
                ),
              ),
              const SizedBox(height: 14),

              // -------------------------------------------------------------
              // 4. Berat badan & Indeks Massa Tubuh (BMI)
              // -------------------------------------------------------------
              QuestionCard(
                title: '4.  Berat badan',
                subtitle: 'Berapa berat badan Anda?',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    CustomTextField(
                      controller: _weightController,
                      hintText: 'Masukkan berat badan',
                      unitText: 'kg',
                    ),
                    const SizedBox(height: 14),
                    BMICard(
                      bmi: _calculatedBmi,
                      category: _calculatedBmiCategory,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // -------------------------------------------------------------
              // 5. Ras
              // -------------------------------------------------------------
              QuestionCard(
                title: '5.  Ras',
                subtitle: 'Apa ras atau etnis Anda?',
                child: _buildVerticalOptions<String>(
                  options: const ['Afrika-Amerika', 'Asia', 'Kaukasia'],
                  groupValue: _selectedRace,
                  onChanged: (val) => setState(() => _selectedRace = val),
                ),
              ),
              const SizedBox(height: 14),

              // -------------------------------------------------------------
              // 6. Konsumsi alkohol
              // -------------------------------------------------------------
              QuestionCard(
                title: '6.  Konsumsi alkohol',
                subtitle: 'Apakah Anda mengonsumsi minuman beralkohol?',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomRadioButton<String>(
                      value: 'Ya',
                      groupValue: _selectedAlcohol,
                      label: 'Ya',
                      onChanged: (val) => setState(() => _selectedAlcohol = val),
                    ),
                    const SizedBox(height: 12),
                    CustomRadioButton<String>(
                      value: 'Tidak',
                      groupValue: _selectedAlcohol,
                      label: 'Tidak',
                      onChanged: (val) => setState(() => _selectedAlcohol = val),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // -------------------------------------------------------------
              // 7. Status merokok
              // -------------------------------------------------------------
              QuestionCard(
                title: '7.  Status merokok',
                subtitle: 'Apakah Anda perokok?',
                child: _buildVerticalOptions<String>(
                  options: const ['Ya', 'Tidak'],
                  groupValue: _selectedSmoking,
                  onChanged: (val) => setState(() => _selectedSmoking = val),
                ),
              ),
              const SizedBox(height: 14),

              // -------------------------------------------------------------
              // 8. Asupan kalsium
              // -------------------------------------------------------------
              QuestionCard(
                title: '8.  Asupan kalsium',
                subtitle: 'Bagaimana asupan kalsium Anda?',
                child: _buildVerticalOptions<String>(
                  options: const ['Cukup', 'Rendah'],
                  groupValue: _selectedCalcium,
                  onChanged: (val) => setState(() => _selectedCalcium = val),
                ),
              ),
              const SizedBox(height: 14),

              // -------------------------------------------------------------
              // 9. Asupan vitamin D
              // -------------------------------------------------------------
              QuestionCard(
                title: '9.  Asupan vitamin D',
                subtitle: 'Bagaimana asupan vitamin D Anda?',
                child: _buildVerticalOptions<String>(
                  options: const ['Cukup', 'Rendah'],
                  groupValue: _selectedVitaminD,
                  onChanged: (val) => setState(() => _selectedVitaminD = val),
                ),
              ),
              const SizedBox(height: 14),

              // -------------------------------------------------------------
              // 10. Aktivitas fisik
              // -------------------------------------------------------------
              QuestionCard(
                title: '10.  Aktivitas fisik',
                subtitle: 'Bagaimana aktivitas Anda?',
                child: _buildVerticalOptions<String>(
                  options: const ['Aktif', 'Kurang bergerak'],
                  groupValue: _selectedPhysicalActivity,
                  onChanged: (val) => setState(() => _selectedPhysicalActivity = val),
                ),
              ),
              const SizedBox(height: 14),

              // -------------------------------------------------------------
              // 11. Kondisi medis
              // -------------------------------------------------------------
              QuestionCard(
                title: '11.  Kondisi medis',
                subtitle: 'Penyakit apa yang sedang Anda derita?',
                child: _buildVerticalOptions<String>(
                  options: const [
                    'Hipertiroidisme (gangguan kelenjar tiroid terlalu aktif)',
                    'Artritis reumatoid (peradangan sendi)',
                    'Tidak ada',
                  ],
                  groupValue: _selectedMedicalCondition,
                  onChanged: (val) => setState(() => _selectedMedicalCondition = val),
                ),
              ),
              const SizedBox(height: 14),

              // -------------------------------------------------------------
              // 12. Konsumsi obat
              // -------------------------------------------------------------
              QuestionCard(
                title: '12.  Konsumsi obat',
                subtitle: 'Obat apa yang sedang Anda konsumsi?',
                child: _buildVerticalOptions<String>(
                  options: const [
                    'Kortikosteroid (obat anti-radang, mis:prednison, dexamethasone)',
                    'Tidak ada',
                  ],
                  groupValue: _selectedMedication,
                  onChanged: (val) => setState(() => _selectedMedication = val),
                ),
              ),
              const SizedBox(height: 14),

              // -------------------------------------------------------------
              // 13. Riwayat patah tulang
              // -------------------------------------------------------------
              QuestionCard(
                title: '13.  Riwayat patah tulang',
                subtitle: 'Apakah Anda memiliki riwayat patah tulang?',
                child: _buildVerticalOptions<String>(
                  options: const ['Ya', 'Tidak'],
                  groupValue: _selectedFractureHistory,
                  onChanged: (val) => setState(() => _selectedFractureHistory = val),
                ),
              ),
              const SizedBox(height: 14),

              // -------------------------------------------------------------
              // 14. Riwayat keluarga
              // -------------------------------------------------------------
              QuestionCard(
                title: '14.  Riwayat keluarga',
                subtitle: 'Apakah ada anggota keluarga Anda yang memiliki riwayat osteoporosis?',
                child: _buildVerticalOptions<String>(
                  options: const ['Iya', 'Tidak'],
                  groupValue: _selectedFamilyHistory,
                  onChanged: (val) => setState(() => _selectedFamilyHistory = val),
                ),
              ),
              const SizedBox(height: 24),

              // -------------------------------------------------------------
              // Tombol Mulai Skrining
              // -------------------------------------------------------------
              PrimaryButton(
                text: _isLoading ? 'Menganalisis...' : 'Mulai Skrining',
                onPressed: _isLoading ? null : _onSubmit,
                isLoading: _isLoading,
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildVerticalOptions<T>({
    required List<T> options,
    required T? groupValue,
    required ValueChanged<T> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (int i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(height: 4),
          CustomRadioButton<T>(
            value: options[i],
            groupValue: groupValue,
            label: options[i].toString(),
            onChanged: onChanged,
          ),
        ],
      ],
    );
  }
}

// =============================================================================
// REUSABLE COMPONENT: QuestionCard
// =============================================================================
class QuestionCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const QuestionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _ScreeningColors.cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _ScreeningColors.borderLight,
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _ScreeningColors.textDark,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: _ScreeningColors.textMuted,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

// =============================================================================
// REUSABLE COMPONENT: CustomRadioButton
// =============================================================================
class CustomRadioButton<T> extends StatelessWidget {
  final T value;
  final T? groupValue;
  final String label;
  final ValueChanged<T> onChanged;

  const CustomRadioButton({
    super.key,
    required this.value,
    required this.groupValue,
    required this.label,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = value == groupValue;

    return InkWell(
      onTap: () => onChanged(value),
      borderRadius: BorderRadius.circular(8),
      splashColor: _ScreeningColors.primaryYellow.withValues(alpha: 0.15),
      highlightColor: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(minHeight: 38),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Lingkaran radio dengan ukuran tetap 22x22
            SizedBox(
              width: 22,
              height: 22,
              child: CustomPaint(
                painter: _RadioCirclePainter(isSelected: isSelected),
              ),
            ),
            const SizedBox(width: 12),
            // Teks opsi dengan baseline seragam & tepat dimulai pada koordinat x yang sama
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: _ScreeningColors.textDark,
                  height: 1.3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// CUSTOM PAINTER: _RadioCirclePainter
// =============================================================================
class _RadioCirclePainter extends CustomPainter {
  final bool isSelected;

  const _RadioCirclePainter({required this.isSelected});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    const radius = 9.5;

    if (isSelected) {
      // Lingkaran luar berwarna biru solid
      final fillPaint = Paint()
        ..color = _ScreeningColors.selectedBlue
        ..style = PaintingStyle.fill;
      canvas.drawCircle(center, radius, fillPaint);

      // Titik tengah putih solid
      final dotPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      canvas.drawCircle(center, 3.8, dotPaint);
    } else {
      // Lingkaran outline kuning keemasan yang bersih
      final strokePaint = Paint()
        ..color = _ScreeningColors.primaryYellow
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;
      canvas.drawCircle(center, radius, strokePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RadioCirclePainter oldDelegate) {
    return oldDelegate.isSelected != isSelected;
  }
}

// =============================================================================
// REUSABLE COMPONENT: CustomTextField
// =============================================================================
class CustomTextField extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final String unitText;
  final TextInputType keyboardType;

  const CustomTextField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.unitText,
    this.keyboardType = TextInputType.number,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            decoration: BoxDecoration(
              color: _ScreeningColors.inputBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _ScreeningColors.inputBorder,
                width: 1.2,
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            alignment: Alignment.centerLeft,
            child: TextField(
              controller: controller,
              keyboardType: keyboardType,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: _ScreeningColors.textDark,
              ),
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                  color: _ScreeningColors.textPlaceholder,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44),
          child: Text(
            unitText,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: _ScreeningColors.textDark,
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// REUSABLE COMPONENT: BMICard
// =============================================================================
class BMICard extends StatelessWidget {
  final double? bmi;
  final String? category;

  const BMICard({
    super.key,
    this.bmi,
    this.category,
  });

  @override
  Widget build(BuildContext context) {
    final hasCalculated = bmi != null && category != null;

    return Container(
      decoration: BoxDecoration(
        color: _ScreeningColors.bmiCardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: _ScreeningColors.bmiCardBorder.withValues(alpha: 0.6),
          width: 1,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Ikon timbangan badan
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: _ScreeningColors.primaryYellow.withValues(alpha: 0.7),
                width: 1.2,
              ),
            ),
            child: const Center(
              child: CustomPaint(
                size: Size(22, 22),
                painter: _BmiScaleIconPainter(),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Indeks Massa Tubuh (BMI)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _ScreeningColors.textDark,
                  ),
                ),
                const SizedBox(height: 3),
                if (hasCalculated)
                  Text(
                    'BMI: ${bmi!.toStringAsFixed(1)} ($category)',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFD97706),
                    ),
                  )
                else
                  const Text(
                    'Akan dihitung otomatis setelah Anda mengisi tinggi dan berat badan.',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w400,
                      color: _ScreeningColors.textMuted,
                      height: 1.35,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// REUSABLE COMPONENT: PrimaryButton
// =============================================================================
class PrimaryButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;

  const PrimaryButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: double.infinity,
        minHeight: 54,
      ),
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: _ScreeningColors.primaryYellow,
          foregroundColor: _ScreeningColors.textDark,
          elevation: 0,
          shadowColor: Colors.transparent,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          disabledBackgroundColor: _ScreeningColors.primaryYellow.withValues(alpha: 0.6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(27),
          ),
        ),
        child: isLoading
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(_ScreeningColors.textDark),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: _ScreeningColors.textDark,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 20,
                    color: _ScreeningColors.textDark,
                  ),
                ],
              ),
      ),
    );
  }
}

// =============================================================================
// CUSTOM PAINTER: Ikon Timbangan BMI
// =============================================================================
class _BmiScaleIconPainter extends CustomPainter {
  const _BmiScaleIconPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = const Color(0xFFD97706)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = const Color(0xFFD97706)
      ..style = PaintingStyle.fill;

    // Body kotak timbangan dengan rounded corners
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(2, 2, size.width - 4, size.height - 4),
      const Radius.circular(5),
    );
    canvas.drawRRect(rrect, strokePaint);

    // Kaca pembacaan dial atas
    final dialRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.38),
      width: 7,
      height: 4,
    );
    canvas.drawOval(dialRect, fillPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// =============================================================================
// CUSTOM PAINTER: Karakter Maskot Tulang Banner & Bintang Kilau
// =============================================================================
