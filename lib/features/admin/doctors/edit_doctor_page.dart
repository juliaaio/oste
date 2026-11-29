import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../models/doctor_model.dart';
import '../../../models/doctor_schedule_model.dart';
import '../../../services/doctor_repository.dart';
import '../../../services/doctor_schedule_service.dart';
import '../../../services/storage_service.dart';
import '../widgets/admin_bottom_navigation_bar.dart';

/// Palet warna tema Edit Dokter Admin: Sesuai Identitas Visual Osteo
class _EditDoctorColors {
  static const Color primaryYellow = Color(0xFFF7C948);
  static const Color softButterYellow = Color(0xFFFFF9E5);
  static const Color yellowCardBg = Color(0xFFFFF7D6);
  static const Color yellowBorder = Color(0xFFFDE68A);
  static const Color amberDark = Color(0xFFD97706);

  static const Color background = Colors.white;
  static const Color cardSurface = Colors.white;
  static const Color inputBorder = Color(0xFFE2E8F0);
  static const Color focusedBorder = Color(0xFFF7C948);

  static const Color textMain = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMuted = Color(0xFF94A3B8);

  static const Color requiredRed = Color(0xFFEF4444);
}

/// Halaman Edit Dokter untuk POV Admin dengan UX Modern:
/// - Pilihan Foto Profil Bawaan (Predefined Assets)
/// - Dropdown Spesialisasi strictly 3 opsi
/// - Hari Praktik berupa Dropdown field dengan Dialog Multi-Select Checkbox
/// - Jam Praktik dengan 2 Time Picker (Mulai & Selesai)
class EditDoctorPage extends StatefulWidget {
  final DoctorModel doctor;

  const EditDoctorPage({
    super.key,
    required this.doctor,
  });

  @override
  State<EditDoctorPage> createState() => _EditDoctorPageState();
}

class _EditDoctorPageState extends State<EditDoctorPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _hospitalController;
  late final TextEditingController _experienceController;
  late final TextEditingController _nomorStrController;
  late final TextEditingController _nomorSipController;
  late final TextEditingController _descriptionController;

  // Foto Dokter yang dipilih (path asset atau URL yang tersimpan)
  late String _selectedPhoto;

  // Daftar Foto Dokter Bawaan (Predefined Assets)
  static const List<String> _predefinedDoctorPhotos = [
    'assets/images/doctors/dr1.jpg',
    'assets/images/doctors/dr2.jpg',
    'assets/images/doctors/dr3.jpg',
    'assets/images/doctors/dr4.jpg',
    'assets/images/doctors/dr5.jpg',
    'assets/images/doctors/dr6.jpg',
    'assets/images/doctors/dr7.jpg',
    'assets/images/doctors/dr8.jpg',
    'assets/images/doctors/dr9.jpg',
    'assets/images/doctors/dr10.jpg',
  ];

  // Dropdown Spesialisasi (Hanya 3 pilihan sesuai instruksi)
  final List<String> _specialistOptions = [
    'Sp.OT (Subspesialis Orthopaedi Anak)',
    'Sp. Orthopaedi & Traumatologi',
    'Sp. Bedah Panggul & Lutut',
  ];
  String? _selectedSpecialist;

  // Hari Praktik (Multi-select)
  final List<String> _allDays = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];
  final Set<String> _selectedDays = {};

  // Jam Praktik: Jam Mulai & Jam Selesai
  late TimeOfDay _jamMulai;
  late TimeOfDay _jamSelesai;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final d = widget.doctor;

    _nameController = TextEditingController(text: d.name);
    _hospitalController = TextEditingController(text: d.hospital);
    _experienceController =
        TextEditingController(text: d.experienceYears.toString());
    _nomorStrController = TextEditingController(text: d.nomorStr);
    _nomorSipController = TextEditingController(text: d.nomorSip);
    _descriptionController = TextEditingController(text: d.biography);
    final initialPhoto = d.imageUrl.trim();
    if (initialPhoto.isNotEmpty && initialPhoto.startsWith('assets/')) {
      _selectedPhoto = initialPhoto;
    } else {
      _selectedPhoto = 'assets/images/doctors/dr1.jpg';
    }

    // Inisialisasi Spesialisasi
    if (_specialistOptions.contains(d.specialist)) {
      _selectedSpecialist = d.specialist;
    } else {
      _selectedSpecialist = _specialistOptions[1];
    }

    DoctorScheduleService().startListening();
    final hasSyncedSchedule = DoctorScheduleService().hasSchedule(d.uid);
    final syncedSchedule = hasSyncedSchedule
        ? DoctorScheduleService().getSchedule(d.uid, fallbackDoctorName: d.name)
        : null;

    // Inisialisasi Hari Praktik
    if (syncedSchedule != null && syncedSchedule.repeatDays.isNotEmpty) {
      _selectedDays.addAll(
        DoctorScheduleService.dayNamesFromRepeatDays(syncedSchedule.repeatDays),
      );
    } else if (d.availableDays.isNotEmpty) {
      _selectedDays.addAll(d.availableDays);
    } else {
      _selectedDays.addAll(['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat']);
    }

    // Inisialisasi Jam Praktik
    _jamMulai = _parseTimeOfDay(
      syncedSchedule?.startTime ?? d.jamMulai,
      const TimeOfDay(hour: 8, minute: 0),
    );
    _jamSelesai = _parseTimeOfDay(
      syncedSchedule?.endTime ?? d.jamSelesai,
      const TimeOfDay(hour: 16, minute: 0),
    );
  }

  TimeOfDay _parseTimeOfDay(String timeStr, TimeOfDay fallback) {
    try {
      final parts = timeStr.replaceAll(':', '.').split('.');
      if (parts.length >= 2) {
        final h = int.parse(parts[0]);
        final m = int.parse(parts[1]);
        return TimeOfDay(hour: h, minute: m);
      }
    } catch (_) {}
    return fallback;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _hospitalController.dispose();
    _experienceController.dispose();
    _nomorStrController.dispose();
    _nomorSipController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String _formatTimeOfDay(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour.$minute';
  }

  // ===========================================================================
  // 1. BOTTOM SHEET PILIHAN FOTO DOKTER BAWAAN (PREDEFINED ASSETS)
  // ===========================================================================
  void _openPhotoSelector() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Ubah Foto Dokter',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: _EditDoctorColors.textMain,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pilih salah satu foto profil dokter bawaan di bawah ini:',
                style: TextStyle(
                  fontSize: 12.5,
                  color: _EditDoctorColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),

              // Koleksi Foto Dokter Bawaan (Predefined Assets)
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.85,
                ),
                itemCount: _predefinedDoctorPhotos.length,
                itemBuilder: (context, index) {
                  final photo = _predefinedDoctorPhotos[index];
                  final isSelected = _selectedPhoto == photo;

                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedPhoto = photo;
                      });
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Foto dokter berhasil dipilih.'),
                          backgroundColor: Color(0xFF16A34A),
                          behavior: SnackBarBehavior.floating,
                          duration: Duration(seconds: 2),
                        ),
                      );
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? _EditDoctorColors.primaryYellow
                              : const Color(0xFFE2E8F0),
                          width: isSelected ? 2.5 : 1.2,
                        ),
                      ),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.asset(
                              photo,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Center(
                                child: Icon(Icons.person, color: Colors.grey),
                              ),
                            ),
                          ),
                          if (isSelected)
                            Positioned(
                              top: 6,
                              right: 6,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: _EditDoctorColors.primaryYellow,
                                ),
                                child: const Icon(
                                  Icons.check,
                                  size: 14,
                                  color: _EditDoctorColors.textMain,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  // ===========================================================================
  // 2. TIME PICKER (JAM MULAI & JAM SELESAI)
  // ===========================================================================
  Future<void> _pickJamMulai() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _jamMulai,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _EditDoctorColors.primaryYellow,
              onPrimary: _EditDoctorColors.textMain,
              onSurface: _EditDoctorColors.textMain,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _jamMulai = picked);
    }
  }

  Future<void> _pickJamSelesai() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _jamSelesai,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _EditDoctorColors.primaryYellow,
              onPrimary: _EditDoctorColors.textMain,
              onSurface: _EditDoctorColors.textMain,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _jamSelesai = picked);
    }
  }

  // ===========================================================================
  // 3. DIALOG / BOTTOM SHEET MULTI-SELECT HARI PRAKTIK
  // ===========================================================================
  String _getHariPraktikDisplay() {
    if (_selectedDays.isEmpty) {
      return 'Pilih Hari Praktik';
    }
    final sorted = _allDays.where((d) => _selectedDays.contains(d)).toList();
    if (sorted.length == 7) {
      return 'Setiap Hari (Senin - Minggu)';
    }
    if (sorted.length == 5 &&
        sorted.contains('Senin') &&
        sorted.contains('Selasa') &&
        sorted.contains('Rabu') &&
        sorted.contains('Kamis') &&
        sorted.contains('Jumat')) {
      return 'Senin - Jumat';
    }
    if (sorted.length <= 3) {
      return sorted.join(', ');
    }
    return '${sorted.length} Hari Dipilih';
  }

  void _showHariPraktikDialog() {
    final tempSelected = Set<String>.from(_selectedDays);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (modalCtx, setModalState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBD5E1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Pilih Hari Praktik',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: _EditDoctorColors.textMain,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Pilih satu atau lebih hari praktik kerja dokter.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: _EditDoctorColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Daftar Hari Praktik (Checkbox)
                  ..._allDays.map((day) {
                    final isChecked = tempSelected.contains(day);
                    return InkWell(
                      onTap: () {
                        setModalState(() {
                          if (isChecked) {
                            tempSelected.remove(day);
                          } else {
                            tempSelected.add(day);
                          }
                        });
                      },
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 6,
                          horizontal: 4,
                        ),
                        child: Row(
                          children: [
                            Checkbox(
                              value: isChecked,
                              activeColor: _EditDoctorColors.primaryYellow,
                              checkColor: _EditDoctorColors.textMain,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                              ),
                              onChanged: (val) {
                                setModalState(() {
                                  if (val == true) {
                                    tempSelected.add(day);
                                  } else {
                                    tempSelected.remove(day);
                                  }
                                });
                              },
                            ),
                            const SizedBox(width: 8),
                            Text(
                              day,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: isChecked
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isChecked
                                    ? _EditDoctorColors.textMain
                                    : _EditDoctorColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                  const SizedBox(height: 20),

                  // Tombol Aksi: Batal & Simpan
                  Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(ctx),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(
                                color: _EditDoctorColors.inputBorder,
                                width: 1.2,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text(
                              'Batal',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: _EditDoctorColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            onPressed: () {
                              if (tempSelected.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Pilih minimal 1 hari praktik.'),
                                    backgroundColor: _EditDoctorColors.requiredRed,
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                                return;
                              }
                              setState(() {
                                _selectedDays.clear();
                                _selectedDays.addAll(tempSelected);
                              });
                              Navigator.pop(ctx);
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _EditDoctorColors.primaryYellow,
                              foregroundColor: _EditDoctorColors.textMain,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            child: const Text(
                              'Simpan',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // ===========================================================================
  // 4. PREVIEW FOTO AVATAR
  // ===========================================================================
  Widget _buildAvatarImage() {
    String photoPath = _selectedPhoto.trim();
    if (photoPath.isEmpty || !photoPath.startsWith('assets/')) {
      photoPath = 'assets/images/doctors/dr1.jpg';
    }
    return Image.asset(
      photoPath,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => Image.asset(
        'assets/images/doctors/dr1.jpg',
        fit: BoxFit.cover,
      ),
    );
  }

  // ===========================================================================
  // 5. PENYIMPANAN DATA PERUBAHAN KE FIRESTORE
  // ===========================================================================
  Future<void> _saveDoctor() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mohon lengkapi semua kolom bertanda bintang (*)'),
          backgroundColor: _EditDoctorColors.requiredRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_selectedDays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih minimal satu hari praktik dokter.'),
          backgroundColor: _EditDoctorColors.requiredRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final startMinutes = _jamMulai.hour * 60 + _jamMulai.minute;
    final endMinutes = _jamSelesai.hour * 60 + _jamSelesai.minute;
    if (endMinutes <= startMinutes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Jam selesai praktik harus setelah jam mulai.'),
          backgroundColor: _EditDoctorColors.requiredRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final expYears = int.tryParse(_experienceController.text.trim()) ??
          widget.doctor.experienceYears;
      final jamMulaiStr = _formatTimeOfDay(_jamMulai);
      final jamSelesaiStr = _formatTimeOfDay(_jamSelesai);
      final daysList = _allDays.where((d) => _selectedDays.contains(d)).toList();

      debugPrint(
          '[EditDoctorPage] Memulai simpan perubahan dokter: ${widget.doctor.name} (${widget.doctor.id})');

      final updatedDoctor = widget.doctor.copyWith(
        name: _nameController.text.trim(),
        specialist: _selectedSpecialist ?? widget.doctor.specialist,
        imageUrl: _selectedPhoto,
        hospital: _hospitalController.text.trim().isNotEmpty
            ? _hospitalController.text.trim()
            : widget.doctor.hospital,
        experienceYears: expYears,
        nomorStr: _nomorStrController.text.trim(),
        nomorSip: _nomorSipController.text.trim(),
        availableDays: daysList,
        jamMulai: jamMulaiStr,
        jamSelesai: jamSelesaiStr,
        biography: _descriptionController.text.trim(),
        schedules: '${daysList.join(', ')}, $jamMulaiStr - $jamSelesaiStr',
        todaySchedule: [jamMulaiStr, jamSelesaiStr],
      );

<<<<<<< HEAD
      await DoctorRepository().updateDoctor(updatedDoctor);
=======
      debugPrint(
          '[EditDoctorPage] Memperbarui profil dokter di Firestore: ${updatedDoctor.id}');
      await DoctorRepository().updateDoctorProfile(updatedDoctor);
      debugPrint('[EditDoctorPage] Firestore update berhasil.');
>>>>>>> 25891092749e8bcf0ee68112c0dfd9ddffa3dc96

      debugPrint(
          '[EditDoctorPage] Perubahan dokter berhasil disimpan sepenuhnya.');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Data dokter berhasil disimpan.'),
          backgroundColor: Color(0xFF16A34A),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context, true);
    } catch (e, stack) {
      debugPrint('[EditDoctorPage] ERROR simpan dokter: $e\n$stack');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui data dokter: $e'),
          backgroundColor: _EditDoctorColors.requiredRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _EditDoctorColors.background,
      appBar: AppBar(
        backgroundColor: _EditDoctorColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: _EditDoctorColors.textMain,
            size: 22,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Edit Dokter',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: _EditDoctorColors.textMain,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Area Foto Dokter (Tap Langsung Buka Pilihan Foto Bawaan)
                Center(
                  child: GestureDetector(
                    onTap: _openPhotoSelector,
                    child: Stack(
                      children: [
                        Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _EditDoctorColors.softButterYellow,
                            border: Border.all(
                              color: _EditDoctorColors.yellowBorder,
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _EditDoctorColors.primaryYellow
                                    .withValues(alpha: 0.2),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ClipOval(
                            child: _buildAvatarImage(),
                          ),
                        ),
                        // Badge Ikon Ubah di Sudut
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _EditDoctorColors.primaryYellow,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.12),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.edit_rounded,
                              size: 16,
                              color: _EditDoctorColors.textMain,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: GestureDetector(
                    onTap: _openPhotoSelector,
                    child: const Text(
                      'Ubah Foto Profil Dokter',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _EditDoctorColors.amberDark,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // 2. Nama Dokter *
                _buildFieldLabel('Nama Dokter', isRequired: true),
                TextFormField(
                  controller: _nameController,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _EditDoctorColors.textMain,
                  ),
                  decoration: _inputDecoration(
                    hintText: 'Masukkan nama dokter',
                    prefixIcon: Icons.person_outline_rounded,
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Nama dokter wajib diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 3. Spesialisasi * (DROPDOWN HANYA 3 PILIHAN)
                _buildFieldLabel('Spesialisasi', isRequired: true),
                DropdownButtonFormField<String>(
                  value: _selectedSpecialist,
                  isExpanded: true,
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: _EditDoctorColors.textSecondary,
                  ),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _EditDoctorColors.textMain,
                  ),
                  decoration: _inputDecoration(
                    hintText: 'Pilih spesialisasi',
                    prefixIcon: Icons.medical_services_outlined,
                  ),
                  items: _specialistOptions.map((opt) {
                    return DropdownMenuItem<String>(
                      value: opt,
                      child: Text(
                        opt,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    setState(() => _selectedSpecialist = val);
                  },
                  validator: (val) {
                    if (val == null || val.isEmpty) {
                      return 'Pilih spesialisasi dokter';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 4. Rumah Sakit *
                _buildFieldLabel('Rumah Sakit', isRequired: true),
                TextFormField(
                  controller: _hospitalController,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _EditDoctorColors.textMain,
                  ),
                  decoration: _inputDecoration(
                    hintText: 'Masukkan nama rumah sakit',
                    prefixIcon: Icons.local_hospital_outlined,
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Nama rumah sakit wajib diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 5. Pengalaman (Tahun) *
                _buildFieldLabel('Pengalaman (Tahun)', isRequired: true),
                TextFormField(
                  controller: _experienceController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _EditDoctorColors.textMain,
                  ),
                  decoration: _inputDecoration(
                    hintText: 'Contoh: 10',
                    prefixIcon: Icons.badge_outlined,
                  ),
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Pengalaman kerja wajib diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 6. Hari Praktik * (DROPDOWN FIELD DENGAN MODAL CHECKBOX)
                _buildFieldLabel('Hari Praktik', isRequired: true),
                InkWell(
                  onTap: _showHariPraktikDialog,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 52,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _EditDoctorColors.inputBorder,
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 19,
                          color: _EditDoctorColors.textSecondary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _getHariPraktikDisplay(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: _selectedDays.isNotEmpty
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                              color: _selectedDays.isNotEmpty
                                  ? _EditDoctorColors.textMain
                                  : _EditDoctorColors.textMuted,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 22,
                          color: _EditDoctorColors.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 7. Jam Praktik * (DUA TIME PICKER: MULAI & SELESAI)
                _buildFieldLabel('Jam Praktik', isRequired: true),
                Row(
                  children: [
                    // Jam Mulai
                    Expanded(
                      child: InkWell(
                        onTap: _pickJamMulai,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _EditDoctorColors.inputBorder,
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.access_time_rounded,
                                size: 18,
                                color: _EditDoctorColors.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Jam Mulai',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: _EditDoctorColors.textMuted,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      _formatTimeOfDay(_jamMulai),
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: _EditDoctorColors.textMain,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 16,
                        color: _EditDoctorColors.textSecondary,
                      ),
                    ),
                    // Jam Selesai
                    Expanded(
                      child: InkWell(
                        onTap: _pickJamSelesai,
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _EditDoctorColors.inputBorder,
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.access_time_rounded,
                                size: 18,
                                color: _EditDoctorColors.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Jam Selesai',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: _EditDoctorColors.textMuted,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      _formatTimeOfDay(_jamSelesai),
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: _EditDoctorColors.textMain,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 8. Nomor STR
                _buildFieldLabel('Nomor STR'),
                TextFormField(
                  controller: _nomorStrController,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: _EditDoctorColors.textMain,
                  ),
                  decoration: _inputDecoration(
                    hintText: 'Masukkan nomor STR',
                    prefixIcon: Icons.description_outlined,
                  ),
                ),
                const SizedBox(height: 16),

                // 9. Nomor SIP
                _buildFieldLabel('Nomor SIP'),
                TextFormField(
                  controller: _nomorSipController,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: _EditDoctorColors.textMain,
                  ),
                  decoration: _inputDecoration(
                    hintText: 'Masukkan nomor SIP',
                    prefixIcon: Icons.description_outlined,
                  ),
                ),
                const SizedBox(height: 16),

                // 10. Deskripsi Dokter
                _buildFieldLabel('Deskripsi Dokter'),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 3,
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: _EditDoctorColors.textMain,
                  ),
                  decoration: _inputDecoration(
                    hintText: 'Masukkan deskripsi dokter...',
                    prefixIcon: Icons.notes_rounded,
                  ),
                ),
                const SizedBox(height: 28),

                // 11. Tombol Simpan Full Width Sesuai Screenshot
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _saveDoctor,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _EditDoctorColors.primaryYellow,
                      foregroundColor: _EditDoctorColors.textMain,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: _EditDoctorColors.textMain,
                            ),
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.check_circle_outline_rounded, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Simpan Perubahan',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: const AdminBottomNavigationBar(currentIndex: 1),
    );
  }

  Widget _buildAvatarPlaceholder() {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.person_rounded,
          size: 28,
          color: _EditDoctorColors.amberDark,
        ),
        SizedBox(height: 4),
        Text(
          'Pilih Foto',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: _EditDoctorColors.amberDark,
          ),
        ),
      ],
    );
  }

  Widget _buildFieldLabel(String text, {bool isRequired = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: _EditDoctorColors.textMain,
            ),
          ),
          if (isRequired) ...[
            const SizedBox(width: 4),
            const Text(
              '*',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: _EditDoctorColors.requiredRed,
              ),
            ),
          ],
        ],
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hintText,
    required IconData prefixIcon,
  }) {
    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(
        color: _EditDoctorColors.textMuted,
        fontSize: 13,
        fontWeight: FontWeight.w400,
      ),
      prefixIcon: Icon(
        prefixIcon,
        color: _EditDoctorColors.textSecondary,
        size: 20,
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: _EditDoctorColors.inputBorder,
          width: 1.2,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: _EditDoctorColors.inputBorder,
          width: 1.2,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: _EditDoctorColors.focusedBorder,
          width: 1.8,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: _EditDoctorColors.requiredRed,
          width: 1.2,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: _EditDoctorColors.requiredRed,
          width: 1.6,
        ),
      ),
    );
  }
}
