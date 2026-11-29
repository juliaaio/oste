import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/utils/password_validator.dart';
import '../../../core/widgets/password_requirements_card.dart';
import '../../../models/doctor_model.dart';
import '../../../services/doctor_repository.dart';
import '../../../services/storage_service.dart';
import '../widgets/admin_bottom_navigation_bar.dart';

/// Palet warna tema Tambah Dokter Admin: Sesuai Identitas Visual Osteo
class _AddDoctorColors {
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

/// Halaman Tambah Dokter untuk POV Admin dengan UX Modern:
/// - Image Picker asli untuk membuka Galeri Perangkat dan Kamera
/// - Dropdown Spesialisasi strictly 3 opsi
/// - Hari Praktik berupa Dropdown field dengan Dialog Multi-Select Checkbox
/// - Jam Praktik dengan 2 Time Picker (Mulai & Selesai)
class AddDoctorPage extends StatefulWidget {
  const AddDoctorPage({super.key});

  @override
  State<AddDoctorPage> createState() => _AddDoctorPageState();
}

class _AddDoctorPageState extends State<AddDoctorPage> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _hospitalController =
      TextEditingController(text: 'RS. Hayati II');
  final TextEditingController _experienceController =
      TextEditingController(text: '10');
  final TextEditingController _nomorStrController =
      TextEditingController(text: 'STR/001234/2020');
  final TextEditingController _nomorSipController =
      TextEditingController(text: 'SIP/445/2020');
  final TextEditingController _descriptionController = TextEditingController(
    text:
        'Dokter spesialis orthopedi yang berfokus pada pencegahan, diagnosis, dan penanganan gangguan tulang, termasuk osteoporosis.',
  );

  // Foto Dokter yang dipilih (URL atau Data URI base64)
  String _selectedPhoto =
      'https://images.unsplash.com/photo-1594824813620-6d43ecbb6251?auto=format&fit=crop&w=500&q=80';

  // Bytes foto yang baru diambil dari Galeri / Kamera untuk preview instan
  Uint8List? _imageBytes;
  String? _selectedImagePath;

  // Koleksi Foto Galeri Dokter Berkualitas Tinggi untuk Pemilihan Langsung
  static const List<String> _doctorGalleryPhotos = [
    'https://images.unsplash.com/photo-1594824813620-6d43ecbb6251?auto=format&fit=crop&w=500&q=80',
    'https://images.unsplash.com/photo-1622253692010-333f2da6031d?auto=format&fit=crop&w=500&q=80',
    'https://images.unsplash.com/photo-1559839734-2b71ea197ec2?auto=format&fit=crop&w=500&q=80',
    'https://images.unsplash.com/photo-1612349317150-e413f6a5b16d?auto=format&fit=crop&w=500&q=80',
    'https://images.unsplash.com/photo-1537368910025-700350fe46c7?auto=format&fit=crop&w=500&q=80',
    'https://images.unsplash.com/photo-1573496359142-b8d87734a5a2?auto=format&fit=crop&w=500&q=80',
    'https://images.unsplash.com/photo-1582750433449-648ed127bb54?auto=format&fit=crop&w=500&q=80',
    'https://images.unsplash.com/photo-1622902046580-2b47f47f5471?auto=format&fit=crop&w=500&q=80',
    'https://images.unsplash.com/photo-1551601651-2a8555f1a136?auto=format&fit=crop&w=500&q=80',
  ];

  // Dropdown Spesialisasi (Hanya 3 pilihan sesuai instruksi)
  final List<String> _specialistOptions = [
    'Sp.OT (Subspesialis Orthopaedi Anak)',
    'Sp. Orthopaedi & Traumatologi',
    'Sp. Bedah Panggul & Lutut',
  ];
  String? _selectedSpecialist = 'Sp. Orthopaedi & Traumatologi';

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
  final Set<String> _selectedDays = {'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'};

  // Jam Praktik: Jam Mulai & Jam Selesai
  TimeOfDay _jamMulai = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _jamSelesai = const TimeOfDay(hour: 16, minute: 0);

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // Rebuild ketika password berubah agar PasswordRequirementsCard ikut terupdate.
    _passwordController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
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
  // 1. IMAGE PICKER NATIVE: MEMBUKA GALERI PERANGKAT & KAMERA ASLI
  // ===========================================================================
  Future<void> _pickImage(ImageSource source) async {
    try {
      final pickedFile = await StorageService().pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
      );

      if (pickedFile != null) {
        final bytes = await pickedFile.readAsBytes();

        setState(() {
          _imageBytes = bytes;
          _selectedImagePath = pickedFile.path;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                source == ImageSource.camera
                    ? 'Foto berhasil diambil dari Kamera.'
                    : 'Foto berhasil dipilih dari Galeri HP.',
              ),
              backgroundColor: const Color(0xFF16A34A),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Tidak dapat membuka galeri/kamera: $e'),
            backgroundColor: _AddDoctorColors.requiredRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  void _openImagePicker() {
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
                'Pilih Foto Dokter',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: _AddDoctorColors.textMain,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Pilih foto profil dokter dari Galeri atau Kamera perangkat.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: _AddDoctorColors.textSecondary,
                ),
              ),
              const SizedBox(height: 18),

              // Dua Tombol Utama: Galeri Perangkat & Kamera
              Row(
                children: [
                  // Opsi 1: Galeri HP Asli
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(ctx);
                        _pickImage(ImageSource.gallery);
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: _AddDoctorColors.softButterYellow,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _AddDoctorColors.primaryYellow,
                            width: 1.5,
                          ),
                        ),
                        child: const Column(
                          children: [
                            Icon(
                              Icons.photo_library_rounded,
                              color: _AddDoctorColors.amberDark,
                              size: 28,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Galeri HP',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: _AddDoctorColors.textMain,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Pilih dari Galeri',
                              style: TextStyle(
                                fontSize: 11,
                                color: _AddDoctorColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Opsi 2: Kamera
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        Navigator.pop(ctx);
                        _pickImage(ImageSource.camera);
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: _AddDoctorColors.inputBorder,
                            width: 1.2,
                          ),
                        ),
                        child: const Column(
                          children: [
                            Icon(
                              Icons.camera_alt_rounded,
                              color: _AddDoctorColors.amberDark,
                              size: 28,
                            ),
                            SizedBox(height: 8),
                            Text(
                              'Ambil Kamera',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: _AddDoctorColors.textMain,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Foto Langsung',
                              style: TextStyle(
                                fontSize: 11,
                                color: _AddDoctorColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Opsi Alternatif: Koleksi Foto Dokter Cepat
              const Text(
                'Atau Pilih dari Foto Dokter Tersedia:',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _AddDoctorColors.textMain,
                ),
              ),
              const SizedBox(height: 12),

              SizedBox(
                height: 120,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: _doctorGalleryPhotos.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (context, index) {
                    final photo = _doctorGalleryPhotos[index];
                    final isSelected =
                        _imageBytes == null && _selectedPhoto == photo;

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedPhoto = photo;
                          _imageBytes = null;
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
                        width: 95,
                        height: 120,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? _AddDoctorColors.primaryYellow
                                : const Color(0xFFE2E8F0),
                            width: isSelected ? 2.5 : 1.2,
                          ),
                        ),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image.network(
                                photo,
                                width: 95,
                                height: 120,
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
                                    color: _AddDoctorColors.primaryYellow,
                                  ),
                                  child: const Icon(
                                    Icons.check,
                                    size: 14,
                                    color: _AddDoctorColors.textMain,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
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
              primary: _AddDoctorColors.primaryYellow,
              onPrimary: _AddDoctorColors.textMain,
              onSurface: _AddDoctorColors.textMain,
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
              primary: _AddDoctorColors.primaryYellow,
              onPrimary: _AddDoctorColors.textMain,
              onSurface: _AddDoctorColors.textMain,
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
                      color: _AddDoctorColors.textMain,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Pilih satu atau lebih hari praktik kerja dokter.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: _AddDoctorColors.textSecondary,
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
                              activeColor: _AddDoctorColors.primaryYellow,
                              checkColor: _AddDoctorColors.textMain,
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
                                    ? _AddDoctorColors.textMain
                                    : _AddDoctorColors.textSecondary,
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
                                color: _AddDoctorColors.inputBorder,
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
                                color: _AddDoctorColors.textSecondary,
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
                                    backgroundColor: _AddDoctorColors.requiredRed,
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
                              backgroundColor: _AddDoctorColors.primaryYellow,
                              foregroundColor: _AddDoctorColors.textMain,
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
    if (_imageBytes != null) {
      return Image.memory(
        _imageBytes!,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildCameraPlaceholder(),
      );
    }
    if (_selectedPhoto.startsWith('data:image')) {
      try {
        final base64Data = _selectedPhoto.split(',').last;
        return Image.memory(
          base64Decode(base64Data),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildCameraPlaceholder(),
        );
      } catch (_) {}
    }
    if (_selectedPhoto.startsWith('http')) {
      return Image.network(
        _selectedPhoto,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildCameraPlaceholder(),
      );
    }
    return _buildCameraPlaceholder();
  }

  // ===========================================================================
  // 5. PENYIMPANAN DATA KE FIRESTORE
  // ===========================================================================
  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mohon lengkapi semua kolom bertanda bintang (*)'),
          backgroundColor: _AddDoctorColors.requiredRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_selectedDays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pilih minimal satu hari praktik dokter.'),
          backgroundColor: _AddDoctorColors.requiredRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final expYears = int.tryParse(_experienceController.text.trim()) ?? 10;
      final jamMulaiStr = _formatTimeOfDay(_jamMulai);
      final jamSelesaiStr = _formatTimeOfDay(_jamSelesai);
      final daysList = _allDays.where((d) => _selectedDays.contains(d)).toList();

      String finalPhotoUrl = _selectedPhoto;
      if (_imageBytes != null) {
        finalPhotoUrl = await StorageService().uploadImage(
          destinationFolder: 'doctors',
          bytes: _imageBytes!,
          filePath: _selectedImagePath,
        );
      }

      final newDoctor = DoctorModel(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        role: 'doctor',
        specialist: _selectedSpecialist ?? 'Sp. Orthopaedi & Traumatologi',
        imageUrl: finalPhotoUrl,
        hospital: _hospitalController.text.trim().isNotEmpty
            ? _hospitalController.text.trim()
            : 'RS. Hayati II',
        experienceYears: expYears,
        nomorStr: _nomorStrController.text.trim(),
        nomorSip: _nomorSipController.text.trim(),
        availableDays: daysList,
        jamMulai: jamMulaiStr,
        jamSelesai: jamSelesaiStr,
        biography: _descriptionController.text.trim(),
        schedules: '${daysList.join(', ')}, $jamMulaiStr - $jamSelesaiStr',
        todaySchedule: [jamMulaiStr, jamSelesaiStr],
        consultationFee: 50000,
        consultationFeeFormatted: 'Rp 50.000',
        rating: 4.9,
        isActive: true,
        isOnline: false,
      );

      await DoctorRepository().createDoctorWithAuth(
        doctor: newDoctor,
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Dokter "${newDoctor.name}" berhasil ditambahkan.'),
          backgroundColor: const Color(0xFF16A34A),
          behavior: SnackBarBehavior.floating,
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menambahkan dokter: $e'),
          backgroundColor: _AddDoctorColors.requiredRed,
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
      backgroundColor: _AddDoctorColors.background,
      appBar: AppBar(
        backgroundColor: _AddDoctorColors.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: _AddDoctorColors.textMain,
            size: 22,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Tambah Dokter',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: _AddDoctorColors.textMain,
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
                // 1. Area Foto Dokter (Tap Langsung Buka Image Picker Galeri/Kamera)
                Center(
                  child: GestureDetector(
                    onTap: _openImagePicker,
                    child: Stack(
                      children: [
                        Container(
                          width: 100,
                          height: 100,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _AddDoctorColors.softButterYellow,
                            border: Border.all(
                              color: _AddDoctorColors.yellowBorder,
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: _AddDoctorColors.primaryYellow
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
                        // Badge Ikon Kamera di Sudut
                        Positioned(
                          bottom: 0,
                          right: 0,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _AddDoctorColors.primaryYellow,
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
                              Icons.camera_alt_rounded,
                              size: 16,
                              color: _AddDoctorColors.textMain,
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
                    onTap: _openImagePicker,
                    child: const Text(
                      'Pilih Foto dari Galeri / Kamera',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: _AddDoctorColors.amberDark,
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
                    color: _AddDoctorColors.textMain,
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

                // 2a. Email Dokter *
                _buildFieldLabel('Email Dokter', isRequired: true),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _AddDoctorColors.textMain,
                  ),
                  decoration: _inputDecoration(
                    hintText: 'Contoh: dokter@osteo.id',
                    prefixIcon: Icons.email_outlined,
                  ),
                  validator: (val) {
                    final v = val?.trim() ?? '';
                    if (v.isEmpty) {
                      return 'Email dokter wajib diisi';
                    }
                    if (!v.contains('@') || !v.contains('.')) {
                      return 'Format email tidak valid';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // 2b. Password Awal *
                _buildFieldLabel('Password Awal', isRequired: true),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: _AddDoctorColors.textMain,
                  ),
                  decoration: _inputDecoration(
                    hintText: 'Min. 8 karakter, huruf besar/kecil, angka, karakter khusus',
                    prefixIcon: Icons.lock_outline_rounded,
                  ).copyWith(
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: _AddDoctorColors.textSecondary,
                        size: 20,
                      ),
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                    ),
                  ),
                  validator: (val) {
                    if (val == null || val.isEmpty) {
                      return 'Password awal wajib diisi';
                    }
                    if (!PasswordValidator.isValid(val)) {
                      return 'Password belum memenuhi semua syarat di bawah';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 10),

                // Indikator validasi password — identik dengan halaman Registrasi Pasien
                PasswordRequirementsCard(
                  hasMinLength: PasswordValidator.hasMinLength(
                      _passwordController.text),
                  hasUppercase: PasswordValidator.hasUppercase(
                      _passwordController.text),
                  hasLowercase: PasswordValidator.hasLowercase(
                      _passwordController.text),
                  hasDigit: PasswordValidator.hasDigit(
                      _passwordController.text),
                  hasSpecialChar: PasswordValidator.hasSpecialChar(
                      _passwordController.text),
                ),
                const SizedBox(height: 16),

                // 3. Spesialisasi * (DROPDOWN HANYA 3 PILIHAN)
                _buildFieldLabel('Spesialisasi', isRequired: true),
                DropdownButtonFormField<String>(
                  value: _selectedSpecialist,
                  isExpanded: true,
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: _AddDoctorColors.textSecondary,
                  ),
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: _AddDoctorColors.textMain,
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
                    color: _AddDoctorColors.textMain,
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
                    color: _AddDoctorColors.textMain,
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
                        color: _AddDoctorColors.inputBorder,
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 19,
                          color: _AddDoctorColors.textSecondary,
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
                                  ? _AddDoctorColors.textMain
                                  : _AddDoctorColors.textMuted,
                            ),
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 22,
                          color: _AddDoctorColors.textSecondary,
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
                              color: _AddDoctorColors.inputBorder,
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.access_time_rounded,
                                size: 18,
                                color: _AddDoctorColors.textSecondary,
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
                                        color: _AddDoctorColors.textMuted,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      _formatTimeOfDay(_jamMulai),
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: _AddDoctorColors.textMain,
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
                        color: _AddDoctorColors.textSecondary,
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
                              color: _AddDoctorColors.inputBorder,
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.access_time_rounded,
                                size: 18,
                                color: _AddDoctorColors.textSecondary,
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
                                        color: _AddDoctorColors.textMuted,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    Text(
                                      _formatTimeOfDay(_jamSelesai),
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: _AddDoctorColors.textMain,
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
                    color: _AddDoctorColors.textMain,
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
                    color: _AddDoctorColors.textMain,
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
                    color: _AddDoctorColors.textMain,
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
                    onPressed: _isLoading ? null : _handleSave,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _AddDoctorColors.primaryYellow,
                      foregroundColor: _AddDoctorColors.textMain,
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
                              color: _AddDoctorColors.textMain,
                            ),
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.check_circle_outline_rounded, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Simpan',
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

  Widget _buildCameraPlaceholder() {
    return const Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.camera_alt_outlined,
          size: 26,
          color: _AddDoctorColors.amberDark,
        ),
        SizedBox(height: 4),
        Text(
          'Tambah Foto',
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: _AddDoctorColors.amberDark,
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
              color: _AddDoctorColors.textMain,
            ),
          ),
          if (isRequired) ...[
            const SizedBox(width: 4),
            const Text(
              '*',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: _AddDoctorColors.requiredRed,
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
        color: _AddDoctorColors.textMuted,
        fontSize: 13,
        fontWeight: FontWeight.w400,
      ),
      prefixIcon: Icon(
        prefixIcon,
        color: _AddDoctorColors.textSecondary,
        size: 20,
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: _AddDoctorColors.inputBorder,
          width: 1.2,
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: _AddDoctorColors.inputBorder,
          width: 1.2,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: _AddDoctorColors.focusedBorder,
          width: 1.8,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: _AddDoctorColors.requiredRed,
          width: 1.2,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: _AddDoctorColors.requiredRed,
          width: 1.6,
        ),
      ),
    );
  }
}
