import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:oste/services/user_service.dart';

/// Halaman Edit Profil pengguna aplikasi Oste.
/// Didesain dengan tampilan pixel-perfect sesuai referensi, menggunakan Material 3.
class EditPage extends StatefulWidget {
  /// Parameter opsional untuk memuat data awal dari [UserService.currentUser].
  /// Default adalah `false` agar tampilan awal identik dengan gambar referensi yang kosong.
  final bool prefillFromUser;

  const EditPage({
    super.key,
    this.prefillFromUser = false,
  });

  @override
  State<EditPage> createState() => _EditPageState();
}

class _EditPageState extends State<EditPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _birthDateController;
  late final TextEditingController _weightController;
  late final TextEditingController _heightController;

  // Field tambahan untuk integrasi identitas Patient SATUSEHAT
  late final TextEditingController _nikController;
  late final TextEditingController _birthPlaceController;
  late final TextEditingController _addressController;
  late final TextEditingController _provinceController;
  late final TextEditingController _cityController;
  late final TextEditingController _districtController;
  late final TextEditingController _villageController;
  late final TextEditingController _rtController;
  late final TextEditingController _rwController;
  late final TextEditingController _postalCodeController;
  late final TextEditingController _contactNameController;
  late final TextEditingController _contactPhoneController;

  String? _selectedGender;
  String? _selectedMaritalStatus;
  bool _isSaving = false;

  // Palet warna resmi halaman Edit Profil
  static const Color _butterYellow = Color(0xFFF7C948);
  static const Color _textDark = Color(0xFF1E293B);
  static const Color _textLabel = Color(0xFF334155);
  static const Color _textMuted = Color(0xFF64748B);
  static const Color _iconGrey = Color(0xFF94A3B8);
  static const Color _borderColor = Color(0xFFE2E8F0);

  @override
  void initState() {
    super.initState();
    final user = widget.prefillFromUser ? UserService().currentUser : null;

    _nameController = TextEditingController(text: user?.name ?? '');
    _emailController = TextEditingController(text: user?.email ?? '');
    _phoneController = TextEditingController(text: user?.phone ?? '');
    _birthDateController = TextEditingController(text: user?.birthDate ?? '');
    _weightController = TextEditingController(
      text: user?.weight != null ? user!.weight!.toStringAsFixed(0) : '',
    );
    _heightController = TextEditingController(
      text: user?.height != null ? user!.height!.toStringAsFixed(0) : '',
    );

    _nikController = TextEditingController(text: user?.nik ?? '');
    _birthPlaceController = TextEditingController(text: user?.birthPlace ?? '');
    _addressController = TextEditingController(text: user?.address ?? '');
    _provinceController = TextEditingController(text: user?.province ?? '');
    _cityController = TextEditingController(text: user?.city ?? '');
    _districtController = TextEditingController(text: user?.district ?? '');
    _villageController = TextEditingController(text: user?.village ?? '');
    _rtController = TextEditingController(text: user?.rt ?? '');
    _rwController = TextEditingController(text: user?.rw ?? '');
    _postalCodeController = TextEditingController(text: user?.postalCode ?? '');
    _contactNameController = TextEditingController(text: user?.contactName ?? '');
    _contactPhoneController = TextEditingController(text: user?.contactPhone ?? '');

    if (user != null && user.gender.isNotEmpty) {
      _selectedGender = user.gender;
    }
    if (user != null && user.maritalStatus.isNotEmpty) {
      _selectedMaritalStatus = user.maritalStatus;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _birthDateController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    _nikController.dispose();
    _birthPlaceController.dispose();
    _addressController.dispose();
    _provinceController.dispose();
    _cityController.dispose();
    _districtController.dispose();
    _villageController.dispose();
    _rtController.dispose();
    _rwController.dispose();
    _postalCodeController.dispose();
    _contactNameController.dispose();
    _contactPhoneController.dispose();
    super.dispose();
  }

  Future<void> _pickBirthDate(BuildContext context) async {
    final now = DateTime.now();
    final initialDate = DateTime(1998, 5, 15);
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1920),
      lastDate: now,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: _butterYellow,
              onPrimary: _textDark,
              onSurface: _textDark,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      const monthNames = [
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
      setState(() {
        _birthDateController.text =
            '${picked.day} ${monthNames[picked.month - 1]} ${picked.year}';
      });
    }
  }

  bool get _hasAnyIdentityInput =>
      _nikController.text.trim().isNotEmpty ||
      _birthPlaceController.text.trim().isNotEmpty ||
      _addressController.text.trim().isNotEmpty ||
      _provinceController.text.trim().isNotEmpty ||
      _cityController.text.trim().isNotEmpty ||
      _districtController.text.trim().isNotEmpty ||
      _villageController.text.trim().isNotEmpty ||
      _rtController.text.trim().isNotEmpty ||
      _rwController.text.trim().isNotEmpty ||
      _postalCodeController.text.trim().isNotEmpty ||
      _contactNameController.text.trim().isNotEmpty ||
      _contactPhoneController.text.trim().isNotEmpty;

  Future<void> _saveProfile() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() => _isSaving = true);

    try {
      final weight = double.tryParse(_weightController.text.trim());
      final height = double.tryParse(_heightController.text.trim());

      final bool showIdentitySection =
          !(UserService().currentUser?.isDoctor ?? false) &&
              !(UserService().currentUser?.isAdmin ?? false);
      final prevUser = UserService().currentUser;
      final newNik = _nikController.text.trim();
      final bool shouldIncludeIdentity =
          showIdentitySection && (_hasAnyIdentityInput || (prevUser?.nik.isNotEmpty ?? false));

      await UserService().updateProfile(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        gender: _selectedGender,
        birthDate: _birthDateController.text.trim(),
        weight: weight,
        height: height,
        nik: shouldIncludeIdentity ? newNik : null,
        birthPlace: shouldIncludeIdentity ? _birthPlaceController.text.trim() : null,
        address: shouldIncludeIdentity ? _addressController.text.trim() : null,
        province: shouldIncludeIdentity ? _provinceController.text.trim() : null,
        city: shouldIncludeIdentity ? _cityController.text.trim() : null,
        district: shouldIncludeIdentity ? _districtController.text.trim() : null,
        village: shouldIncludeIdentity ? _villageController.text.trim() : null,
        rt: shouldIncludeIdentity ? _rtController.text.trim() : null,
        rw: shouldIncludeIdentity ? _rwController.text.trim() : null,
        postalCode: shouldIncludeIdentity ? _postalCodeController.text.trim() : null,
        maritalStatus: shouldIncludeIdentity ? (_selectedMaritalStatus ?? '') : null,
        contactName: shouldIncludeIdentity ? _contactNameController.text.trim() : null,
        contactPhone: shouldIncludeIdentity ? _contactPhoneController.text.trim() : null,
      );

      String snackMessage = 'Profil berhasil diperbarui';
      Color snackColor = _textDark;

      final currentUser = UserService().currentUser;
      if (currentUser != null &&
          currentUser.isPatient &&
          currentUser.hasSatuSehatIdentityComplete &&
          !currentUser.isSatuSehatSynced) {
        final syncResult = await UserService().syncSatuSehatPatient();
        if (syncResult.success) {
          snackMessage =
              'Profil & Nomor IHS SATUSEHAT tersinkron (${syncResult.ihsNumber})';
        } else {
          snackMessage =
              'Profil disimpan, integrasi SATUSEHAT tertunda: ${syncResult.message}';
          snackColor = const Color(0xFFB45309);
        }
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(snackMessage),
          backgroundColor: snackColor,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );

      if (Navigator.canPop(context)) {
        Navigator.pop(context, true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }
  InputDecoration _inputDecoration({
    required Widget prefixIcon,
    Widget? suffixIcon,
    String? hintText,
  }) {
    return InputDecoration(
      isDense: true,
      hintText: hintText,
      hintStyle: const TextStyle(color: _iconGrey, fontSize: 13.5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      prefixIcon: prefixIcon,
      prefixIconConstraints: const BoxConstraints(minWidth: 46, minHeight: 46),
      suffixIcon: suffixIcon,
      suffixIconConstraints: const BoxConstraints(minWidth: 46, minHeight: 46),
      filled: true,
      fillColor: Colors.white,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _borderColor, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: _butterYellow, width: 1.6),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.red.shade300, width: 1.2),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: Colors.red.shade400, width: 1.6),
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
          color: _textLabel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0.0, 0.22, 0.55, 1.0],
            colors: [
              Color(0xFFFCE6A3), // Gradasi butter yellow lembut di bagian atas
              Color(0xFFFEF5DF),
              Colors.white,
              Color(0xFFFEF8ED), // Sentuhan warm cream di bagian bawah
            ],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  const SizedBox(height: 24),

                  // ── Custom Header ─────────────────────────────────────────
                  const Text(
                    'Edit Profil',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: _textDark,
                      letterSpacing: -0.3,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // ── Avatar Lingkaran Inisial Nama (Konsisten dengan Profil & Dashboard) ──
                  Center(
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_nameController, UserService()]),
                      builder: (context, _) {
                        final user = UserService().currentUser;
                        final nameInput = _nameController.text.trim();
                        final rawName = nameInput.isNotEmpty
                            ? nameInput
                            : (user?.name.trim() ?? (user?.firstName.trim() ?? ''));

                        final cleanName = rawName.trim();
                        final String avatarLetter =
                            (cleanName.isNotEmpty && cleanName != '-')
                                ? cleanName[0].toUpperCase()
                                : 'A';

                        return Stack(
                          children: [
                            Container(
                              width: 74,
                              height: 74,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: Color(0xFFF59E0B),
                              ),
                              child: Center(
                                child: Text(
                                  avatarLetter,
                                  style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                    letterSpacing: 0,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: 0.1),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.photo_camera_rounded,
                                  size: 15,
                                  color: _textDark,
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 26),

                  // ── Card Data Pribadi ─────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                            spreadRadius: 0,
                          ),
                        ],
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Data Pribadi',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: _textDark,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Lengkapi dan perbarui data diri Anda',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w400,
                              color: _textMuted,
                            ),
                          ),
                          const SizedBox(height: 20),

                          // 1. Nama Lengkap
                          _buildFieldLabel('Nama Lengkap'),
                          TextFormField(
                            controller: _nameController,
                            style: const TextStyle(
                              fontSize: 14,
                              color: _textDark,
                            ),
                            keyboardType: TextInputType.name,
                            textCapitalization: TextCapitalization.words,
                            decoration: _inputDecoration(
                              prefixIcon: const Icon(
                                Icons.person_outline_rounded,
                                color: _iconGrey,
                                size: 21,
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Nama Lengkap wajib diisi';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          // 2. Email
                          _buildFieldLabel('Email'),
                          TextFormField(
                            controller: _emailController,
                            style: const TextStyle(
                              fontSize: 14,
                              color: _textDark,
                            ),
                            keyboardType: TextInputType.emailAddress,
                            decoration: _inputDecoration(
                              prefixIcon: const Icon(
                                Icons.mail_outline_rounded,
                                color: _iconGrey,
                                size: 20,
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Email wajib diisi';
                              }
                              final emailRegex = RegExp(
                                r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$',
                              );
                              if (!emailRegex.hasMatch(value.trim())) {
                                return 'Format email tidak valid';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          // 3. Nomor HP
                          _buildFieldLabel('Nomor HP'),
                          TextFormField(
                            controller: _phoneController,
                            style: const TextStyle(
                              fontSize: 14,
                              color: _textDark,
                            ),
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: _inputDecoration(
                              prefixIcon: const Icon(
                                Icons.phone_outlined,
                                color: _iconGrey,
                                size: 20,
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Nomor HP wajib diisi';
                              }
                              if (value.trim().length < 8) {
                                return 'Nomor HP minimal 8 digit angka';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          // 4. Jenis Kelamin (Dropdown)
                          _buildFieldLabel('Jenis Kelamin'),
                          DropdownButtonFormField<String>(
                            initialValue: _selectedGender,
                            isExpanded: true,
                            style: const TextStyle(
                              fontSize: 14,
                              color: _textDark,
                            ),
                            icon: const Padding(
                              padding: EdgeInsets.only(right: 12),
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                color: _iconGrey,
                                size: 22,
                              ),
                            ),
                            decoration: _inputDecoration(
                              prefixIcon: Icon(
                                _selectedGender == 'Laki-laki'
                                    ? Icons.male_rounded
                                    : Icons.female_rounded,
                                color: _iconGrey,
                                size: 22,
                              ),
                            ),
                            items: const [
                              DropdownMenuItem(
                                value: 'Laki-laki',
                                child: Text('Laki-laki'),
                              ),
                              DropdownMenuItem(
                                value: 'Perempuan',
                                child: Text('Perempuan'),
                              ),
                            ],
                            onChanged: (val) {
                              setState(() {
                                _selectedGender = val;
                              });
                            },
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Jenis Kelamin wajib diisi';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          // 5. Tanggal Lahir (Date Picker)
                          _buildFieldLabel('Tanggal Lahir'),
                          TextFormField(
                            controller: _birthDateController,
                            readOnly: true,
                            style: const TextStyle(
                              fontSize: 14,
                              color: _textDark,
                            ),
                            onTap: () => _pickBirthDate(context),
                            decoration: _inputDecoration(
                              prefixIcon: const Icon(
                                Icons.calendar_today_outlined,
                                color: _iconGrey,
                                size: 20,
                              ),
                              suffixIcon: IconButton(
                                icon: const Icon(
                                  Icons.calendar_today_outlined,
                                  color: _iconGrey,
                                  size: 20,
                                ),
                                onPressed: () => _pickBirthDate(context),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Tanggal Lahir wajib diisi';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          // 6. Berat Badan
                          _buildFieldLabel('Berat Badan'),
                          TextFormField(
                            controller: _weightController,
                            style: const TextStyle(
                              fontSize: 14,
                              color: _textDark,
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d*\.?\d*'),
                              ),
                            ],
                            decoration: _inputDecoration(
                              prefixIcon: const Icon(
                                Icons.scale_outlined,
                                color: _iconGrey,
                                size: 20,
                              ),
                              suffixIcon: const Padding(
                                padding: EdgeInsets.only(right: 16),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  widthFactor: 1,
                                  child: Text(
                                    'kg',
                                    style: TextStyle(
                                      color: _textMuted,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Berat Badan wajib diisi';
                              }
                              final n = double.tryParse(value.trim());
                              if (n == null || n <= 0) {
                                return 'Berat Badan harus angka valid';
                              }
                              return null;
                            },
                          ),

                          const SizedBox(height: 16),

                          // 7. Tinggi Badan
                          _buildFieldLabel('Tinggi Badan'),
                          TextFormField(
                            controller: _heightController,
                            style: const TextStyle(
                              fontSize: 14,
                              color: _textDark,
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'^\d*\.?\d*'),
                              ),
                            ],
                            decoration: _inputDecoration(
                              prefixIcon: const Icon(
                                Icons.accessibility_new_rounded,
                                color: _iconGrey,
                                size: 20,
                              ),
                              suffixIcon: const Padding(
                                padding: EdgeInsets.only(right: 16),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  widthFactor: 1,
                                  child: Text(
                                    'cm',
                                    style: TextStyle(
                                      color: _textMuted,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Tinggi Badan wajib diisi';
                              }
                              final n = double.tryParse(value.trim());
                              if (n == null || n <= 0) {
                                return 'Tinggi Badan harus angka valid';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  if (!(UserService().currentUser?.isDoctor ?? false) &&
                      !(UserService().currentUser?.isAdmin ?? false))
                    _buildSatuSehatIdentityCard(),

                  const SizedBox(height: 24),

                  // ── Tombol Simpan Perubahan ───────────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(minHeight: 54),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: _butterYellow.withValues(alpha: 0.45),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _saveProfile,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _butterYellow,
                          foregroundColor: _textDark,
                          elevation: 0,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(28),
                          ),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: _textDark,
                                ),
                              )
                            : const Text(
                                'Simpan Perubahan',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
                                ),
                              ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 36),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String? _requiredWhenIdentityStarted(String? value, String label) {
    if (!_hasAnyIdentityInput) return null;
    if (value == null || value.trim().isEmpty) {
      return '$label wajib diisi';
    }
    return null;
  }

  Widget _buildIdentityTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hintText,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization textCapitalization = TextCapitalization.words,
    List<TextInputFormatter>? inputFormatters,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFieldLabel(label),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          style: const TextStyle(
            fontSize: 14,
            color: _textDark,
          ),
          keyboardType: keyboardType,
          textCapitalization: textCapitalization,
          inputFormatters: inputFormatters,
          decoration: _inputDecoration(
            hintText: hintText,
            prefixIcon: Icon(
              icon,
              color: _iconGrey,
              size: 20,
            ),
          ),
          validator: validator ?? (val) => _requiredWhenIdentityStarted(val, label),
        ),
      ],
    );
  }

  Widget _buildSatuSehatIdentityCard() {
    final user = UserService().currentUser;
    final bool isSynced = user?.isSatuSehatSynced ?? false;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 18,
              offset: const Offset(0, 6),
              spreadRadius: 0,
            ),
          ],
        ),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Identitas Kependudukan (SATUSEHAT)',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: _textDark,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isSynced
                  ? 'Nomor IHS aktif: ${user!.ihsNumber}'
                  : 'Lengkapi data sesuai KTP untuk sinkronisasi Nomor IHS SATUSEHAT',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isSynced ? FontWeight.w600 : FontWeight.w400,
                color: isSynced ? const Color(0xFF059669) : _textMuted,
              ),
            ),
            const SizedBox(height: 20),

            // NIK (16 digit)
            _buildIdentityTextField(
              controller: _nikController,
              label: 'NIK (16 digit)',
              icon: Icons.credit_card_rounded,
              hintText: 'Contoh: 3171123456780001',
              keyboardType: TextInputType.number,
              textCapitalization: TextCapitalization.none,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(16),
              ],
              validator: (value) {
                if (!_hasAnyIdentityInput) return null;
                final clean = value?.trim() ?? '';
                if (clean.isEmpty) {
                  return 'NIK wajib diisi';
                }
                if (!RegExp(r'^\d{16}$').hasMatch(clean)) {
                  return 'NIK wajib 16 digit angka';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),

            // Tempat lahir
            _buildIdentityTextField(
              controller: _birthPlaceController,
              label: 'Tempat Lahir',
              icon: Icons.location_city_rounded,
              hintText: 'Contoh: Jakarta',
            ),
            const SizedBox(height: 16),

            // Alamat sesuai KTP
            _buildIdentityTextField(
              controller: _addressController,
              label: 'Alamat Sesuai KTP',
              icon: Icons.home_outlined,
              hintText: 'Contoh: Jl. Merdeka No. 10',
              maxLines: 2,
            ),
            const SizedBox(height: 16),

            // Provinsi
            _buildIdentityTextField(
              controller: _provinceController,
              label: 'Provinsi',
              icon: Icons.map_outlined,
              hintText: 'Contoh: DKI Jakarta',
            ),
            const SizedBox(height: 16),

            // Kota/Kabupaten
            _buildIdentityTextField(
              controller: _cityController,
              label: 'Kota/Kabupaten',
              icon: Icons.apartment_rounded,
              hintText: 'Contoh: Jakarta Pusat',
            ),
            const SizedBox(height: 16),

            // Kecamatan
            _buildIdentityTextField(
              controller: _districtController,
              label: 'Kecamatan',
              icon: Icons.location_on_outlined,
              hintText: 'Contoh: Tanah Abang',
            ),
            const SizedBox(height: 16),

            // Desa/Kelurahan
            _buildIdentityTextField(
              controller: _villageController,
              label: 'Desa/Kelurahan',
              icon: Icons.holiday_village_outlined,
              hintText: 'Contoh: Gelora',
            ),
            const SizedBox(height: 16),

            // RT dan RW
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildIdentityTextField(
                    controller: _rtController,
                    label: 'RT',
                    icon: Icons.pin_outlined,
                    hintText: '001',
                    keyboardType: TextInputType.number,
                    textCapitalization: TextCapitalization.none,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildIdentityTextField(
                    controller: _rwController,
                    label: 'RW',
                    icon: Icons.pin_outlined,
                    hintText: '002',
                    keyboardType: TextInputType.number,
                    textCapitalization: TextCapitalization.none,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(3),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Kode Pos (opsional)
            _buildIdentityTextField(
              controller: _postalCodeController,
              label: 'Kode Pos (Opsional)',
              icon: Icons.markunread_mailbox_outlined,
              hintText: 'Contoh: 10270',
              keyboardType: TextInputType.number,
              textCapitalization: TextCapitalization.none,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(5),
              ],
            ),
            const SizedBox(height: 16),

            // Status Pernikahan (opsional)
            _buildFieldLabel('Status Pernikahan (Opsional)'),
            DropdownButtonFormField<String>(
              initialValue: _selectedMaritalStatus,
              isExpanded: true,
              style: const TextStyle(
                fontSize: 14,
                color: _textDark,
              ),
              icon: const Padding(
                padding: EdgeInsets.only(right: 12),
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: _iconGrey,
                  size: 22,
                ),
              ),
              decoration: _inputDecoration(
                hintText: 'Pilih status pernikahan',
                prefixIcon: const Icon(
                  Icons.family_restroom_outlined,
                  color: _iconGrey,
                  size: 21,
                ),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'Belum Menikah',
                  child: Text('Belum Menikah'),
                ),
                DropdownMenuItem(
                  value: 'Menikah',
                  child: Text('Menikah'),
                ),
                DropdownMenuItem(
                  value: 'Cerai Hidup',
                  child: Text('Cerai Hidup'),
                ),
                DropdownMenuItem(
                  value: 'Cerai Mati',
                  child: Text('Cerai Mati'),
                ),
              ],
              onChanged: (val) {
                setState(() {
                  _selectedMaritalStatus = val;
                });
              },
            ),
            const SizedBox(height: 16),

            // Kontak Keluarga / Darurat (opsional)
            _buildIdentityTextField(
              controller: _contactNameController,
              label: 'Nama Kontak Keluarga/Darurat (Opsional)',
              icon: Icons.contact_emergency_outlined,
              hintText: 'Nama kerabat atau penanggung jawab',
            ),
            const SizedBox(height: 16),
            _buildIdentityTextField(
              controller: _contactPhoneController,
              label: 'Nomor HP Kontak Keluarga/Darurat (Opsional)',
              icon: Icons.phone_forwarded_outlined,
              hintText: 'Contoh: 081234567890',
              keyboardType: TextInputType.phone,
              textCapitalization: TextCapitalization.none,
            ),
          ],
        ),
      ),
    );
  }
}
