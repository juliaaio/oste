import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../services/article_repository.dart';
import '../../../services/storage_service.dart';
import '../../education/articles/article_model.dart';
import '../widgets/admin_bottom_navigation_bar.dart';

/// Palet warna tema Tambah Artikel Admin sesuai identitas visual Osteo
class _AddArticleColors {
  static const Color background = Color(0xFFFFF9E8);
  static const Color waveDecor = Color(0xFFFEED9F);

  static const Color inputBorder = Color(0xFFF1F5F9);

  // Aksen Kuning Butter & Tombol
  static const Color primaryYellow = Color(0xFFF7C948);
  static const Color pastelYellowBorder = Color(0xFFFDE68A);
  static const Color softButterYellow = Color(0xFFFFF9E5);

  // Aksen Hijau & Merah
  static const Color requiredRed = Color(0xFFEF4444);
  static const Color badgeGreenBg = Color(0xFFE8F8EE);
  static const Color badgeGreenText = Color(0xFF16A34A);
  static const Color badgeDraftBg = Color(0xFFFEF3C7);
  static const Color badgeDraftText = Color(0xFFD97706);
  static const Color amberDark = Color(0xFFD97706);

  // Tipografi
  static const Color textDark = Color(0xFF1E293B);
  static const Color textHeading = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textLight = Color(0xFF94A3B8);
}

/// Painter dekorasi background lengkungan lembut butter yellow di sudut kanan atas
class _AddArticleBackgroundPainter extends CustomPainter {
  const _AddArticleBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final basePaint = Paint()..color = _AddArticleColors.background;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), basePaint);

    final wavePaintTop = Paint()
      ..color = _AddArticleColors.waveDecor.withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;

    final pathTop = Path();
    pathTop.moveTo(size.width * 0.55, 0);
    pathTop.lineTo(size.width, 0);
    pathTop.lineTo(size.width, size.height * 0.12);
    pathTop.quadraticBezierTo(
      size.width * 0.75,
      size.height * 0.09,
      size.width * 0.55,
      0,
    );
    pathTop.close();
    canvas.drawPath(pathTop, wavePaintTop);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Halaman Tambah Artikel Admin Osteo
/// - Upload Thumbnail via image_picker dari Galeri
/// - Thumbnail disimpan ke Firebase Storage lalu downloadURL disimpan ke Firestore
/// - Input Isi Artikel lengkap (TextFormField maxLines: 15-20)
/// - Deskripsi singkat sebagai ringkasan card
class AddArticlePage extends StatefulWidget {
  const AddArticlePage({super.key});

  @override
  State<AddArticlePage> createState() => _AddArticlePageState();
}

class _AddArticlePageState extends State<AddArticlePage> {
  final _formKey = GlobalKey<FormState>();

  // Controller Form Input
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  final TextEditingController _sourceController =
      TextEditingController(text: 'Alodokter');

  String _publicationStatus = 'Dipublikasikan'; // 'Dipublikasikan' atau 'Draft'

  // Image Picking State
  Uint8List? _selectedImageBytes;
  String? _selectedImagePath;

  bool _isLoading = false;
  String _loadingStatusText = 'Menyimpan artikel...';

  @override
  void dispose() {
    _titleController.dispose();
    _urlController.dispose();
    _descriptionController.dispose();
    _contentController.dispose();
    _sourceController.dispose();
    super.dispose();
  }

  // ===========================================================================
  // 1. IMAGE PICKER UNTUK THUMBNAIL DARI GALERI (KOMPRESI & RESIZE OTOMATIS)
  // ===========================================================================
  Future<void> _pickThumbnail() async {
    try {
      final image = await StorageService().pickFromGallery(
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _selectedImageBytes = bytes;
          _selectedImagePath = image.path;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Gambar thumbnail berhasil dipilih dari Galeri.'),
              backgroundColor: Color(0xFF16A34A),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membuka galeri: $e'),
            backgroundColor: _AddArticleColors.requiredRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ===========================================================================
  // 2. UPLOAD KE FIREBASE STORAGE & SIMPAN URL KE FIRESTORE
  // ===========================================================================
  Future<void> _handleSaveArticle() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mohon lengkapi semua kolom bertanda bintang (*)'),
          backgroundColor: _AddArticleColors.requiredRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_selectedImageBytes == null) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mohon pilih gambar thumbnail artikel dari Galeri.'),
          backgroundColor: _AddArticleColors.requiredRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingStatusText = 'Mengunggah thumbnail...';
    });

    final now = DateTime.now();
    final months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des'
    ];
    final dateFormatted = '${now.day} ${months[now.month]} ${now.year}';

    final title = _titleController.text.trim();
    final url = _urlController.text.trim();
    final description = _descriptionController.text.trim();
    final content = _contentController.text.trim();
    final source = _sourceController.text.trim().isNotEmpty
        ? _sourceController.text.trim()
        : 'Osteo';

    try {
      // 1. Upload Gambar ke Firebase Storage menggunakan StorageService terpadu
      final finalDownloadUrl = await StorageService().uploadImage(
        destinationFolder: 'articles',
        bytes: _selectedImageBytes!,
        filePath: _selectedImagePath,
      );

      if (!mounted) return;
      setState(() {
        _loadingStatusText = 'Menyimpan artikel...';
      });

      // 2. Simpan Dokumen ke Firestore (Hanya URL gambar, bukan data file)
      final newArticle = ArticleModel(
        id: 'art_${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        url: url,
        thumbnailUrl: finalDownloadUrl,
        imageAsset: finalDownloadUrl,
        description: description,
        content: content,
        source: source,
        status: _publicationStatus,
        date: dateFormatted,
        category: 'Edukasi Tulang',
      );

      await ArticleRepository().addArticle(newArticle);

      if (!mounted) return;
      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Artikel berhasil ditambahkan.'),
          backgroundColor: Color(0xFF16A34A),
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal menyimpan artikel: $e'),
          backgroundColor: _AddArticleColors.requiredRed,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isLoading,
      child: Scaffold(
      backgroundColor: _AddArticleColors.background,
      body: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(
              painter: _AddArticleBackgroundPainter(),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 12),

                    // Header: Tombol Kembali & Judul "Tambah Artikel"
                    _buildHeader(context),
                    const SizedBox(height: 20),

                    // 1. Thumbnail Artikel (Upload dari Galeri dengan Preview)
                    _buildFieldLabel('Thumbnail Artikel', isRequired: true),
                    const Text(
                      'Pilih foto sampul artikel dari Galeri (akan disimpan ke Firebase Storage)',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: _AddArticleColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildThumbnailUploader(),
                    const SizedBox(height: 18),

                    // 2. Judul Artikel *
                    _buildFieldLabel('Judul Artikel', isRequired: true),
                    _buildTextInput(
                      controller: _titleController,
                      hintText:
                          'Contoh: Mengenal Osteoporosis: Penyebab dan Pencegahan',
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Judul artikel wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // 3. Deskripsi Singkat * (Ringkasan di Card)
                    _buildFieldLabel('Deskripsi Singkat', isRequired: true),
                    const Text(
                      'Ringkasan singkat yang akan tampil pada card daftar artikel',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: _AddArticleColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildTextInput(
                      controller: _descriptionController,
                      hintText:
                          'Tulis ringkasan singkat artikel seputar kesehatan tulang...',
                      maxLines: 3,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Deskripsi singkat wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // 4. Isi Artikel Lengkap * (maxLines: 16)
                    _buildFieldLabel('Isi Artikel', isRequired: true),
                    const Text(
                      'Tulis isi materi artikel lengkap yang akan dibaca pengguna',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: _AddArticleColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildTextInput(
                      controller: _contentController,
                      hintText:
                          'Pencegahan osteoporosis dapat dilakukan sejak usia muda dengan menjaga aktivitas fisik, mencukupi kalsium, vitamin D, dan menghindari kebiasaan merokok...\n\nTulis isi materi lengkap di sini...',
                      maxLines: 16,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Isi artikel wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // 5. Link Artikel (URL Opsional)
                    _buildFieldLabel('Link Artikel (URL)', isRequired: false),
                    _buildTextInput(
                      controller: _urlController,
                      hintText: 'https://www.alodokter.com/osteoporosis... (opsional)',
                      prefixIcon: Icons.link_rounded,
                    ),
                    const SizedBox(height: 16),

                    // 6. Sumber Artikel *
                    _buildFieldLabel('Sumber Artikel', isRequired: true),
                    _buildTextInput(
                      controller: _sourceController,
                      hintText: 'Contoh: Alodokter, Kemenkes RI, Osteo Admin',
                      prefixIcon: Icons.verified_user_outlined,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Sumber artikel wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // 7. Status Publikasi
                    _buildFieldLabel('Status Publikasi', isRequired: true),
                    _buildPublicationStatusSelector(),
                    const SizedBox(height: 28),

                    // Tombol Aksi: Batal & Simpan
                    _buildActionButtons(context),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const AdminBottomNavigationBar(currentIndex: 3),
    ),
  );
}

  // ===========================================================================
  // WIDGET THUMBNAIL UPLOADER DENGAN PREVIEW
  // ===========================================================================
  Widget _buildThumbnailUploader() {
    if (_selectedImageBytes != null) {
      return Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _AddArticleColors.primaryYellow,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.memory(
                  _selectedImageBytes!,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: Color(0xFF16A34A),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Thumbnail dipilih dari Galeri',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _AddArticleColors.textDark,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _pickThumbnail,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Ganti Gambar'),
                    style: TextButton.styleFrom(
                      foregroundColor: _AddArticleColors.amberDark,
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // Belum ada gambar dipilih: Card pemilih
    return InkWell(
      onTap: _pickThumbnail,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: _AddArticleColors.pastelYellowBorder,
            width: 1.5,
          ),
        ),
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: _AddArticleColors.softButterYellow,
                shape: BoxShape.circle,
                border: Border.all(
                  color: _AddArticleColors.primaryYellow,
                  width: 1.5,
                ),
              ),
              child: const Icon(
                Icons.add_photo_alternate_rounded,
                size: 28,
                color: _AddArticleColors.amberDark,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Upload Thumbnail Artikel',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: _AddArticleColors.textHeading,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Ketuk di sini untuk memilih gambar dari Galeri HP',
              style: TextStyle(
                fontSize: 12,
                color: _AddArticleColors.textMuted,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: _AddArticleColors.primaryYellow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.photo_library_rounded, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'Pilih Gambar',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: _AddArticleColors.textDark,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () => Navigator.pop(context),
              child: const Icon(
                Icons.arrow_back_rounded,
                size: 22,
                color: _AddArticleColors.textDark,
              ),
            ),
          ),
        ),
<<<<<<< HEAD
        const Text(
          'Tambah Artikel',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: _AddArticleColors.textHeading,
            letterSpacing: -0.3,
=======

        // Judul Halaman
        Expanded(
          child: Text(
            'Tambah Artikel',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: _AddArticleColors.textDark,
              letterSpacing: -0.2,
            ),
          ),
        ),

        // Tombol Lonceng Notifikasi melingkar warna putih
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: () {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Belum ada notifikasi baru untuk Admin.'),
                    duration: Duration(seconds: 2),
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              },
              child: const Icon(
                Icons.notifications_none_rounded,
                color: _AddArticleColors.textDark,
                size: 22,
              ),
            ),
>>>>>>> f7480b6 (julia)
          ),
        ),
        const SizedBox(width: 44),
      ],
    );
  }

  Widget _buildFieldLabel(String label, {required bool isRequired}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: _AddArticleColors.textHeading,
              letterSpacing: -0.2,
            ),
          ),
          if (isRequired) ...[
            const SizedBox(width: 4),
            const Text(
              '*',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: _AddArticleColors.requiredRed,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTextInput({
    required TextEditingController controller,
    required String hintText,
    IconData? prefixIcon,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        validator: validator,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: _AddArticleColors.textDark,
          height: 1.45,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintStyle: const TextStyle(
            fontSize: 13,
            color: _AddArticleColors.textLight,
            fontWeight: FontWeight.w400,
          ),
          prefixIcon: prefixIcon != null
              ? Icon(prefixIcon, color: _AddArticleColors.textMuted, size: 20)
              : null,
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(
              color: _AddArticleColors.inputBorder,
              width: 1.2,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(
              color: _AddArticleColors.primaryYellow,
              width: 1.6,
            ),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(
              color: _AddArticleColors.requiredRed,
              width: 1.2,
            ),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(
              color: _AddArticleColors.requiredRed,
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPublicationStatusSelector() {
    return Row(
      children: [
        Expanded(
          child: _buildStatusRadioOption(
            title: 'Dipublikasikan',
            subtitle: 'Tampil untuk pasien',
            isSelected: _publicationStatus == 'Dipublikasikan',
            activeColor: _AddArticleColors.badgeGreenText,
            activeBg: _AddArticleColors.badgeGreenBg,
            icon: Icons.check_circle_rounded,
            onTap: () => setState(() => _publicationStatus = 'Dipublikasikan'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatusRadioOption(
            title: 'Draft',
            subtitle: 'Hanya admin',
            isSelected: _publicationStatus == 'Draft',
            activeColor: _AddArticleColors.badgeDraftText,
            activeBg: _AddArticleColors.badgeDraftBg,
            icon: Icons.edit_note_rounded,
            onTap: () => setState(() => _publicationStatus = 'Draft'),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusRadioOption({
    required String title,
    required String subtitle,
    required bool isSelected,
    required Color activeColor,
    required Color activeBg,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? activeBg : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? activeColor : _AddArticleColors.inputBorder,
              width: isSelected ? 1.5 : 1.2,
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 20, color: isSelected ? activeColor : _AddArticleColors.textLight),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: isSelected ? activeColor : _AddArticleColors.textDark,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: _AddArticleColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    if (_isLoading) {
      return Container(
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          color: _AddArticleColors.softButterYellow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _AddArticleColors.pastelYellowBorder,
            width: 1.4,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: _AddArticleColors.amberDark,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              _loadingStatusText,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _AddArticleColors.amberDark,
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 50,
            child: OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                side: const BorderSide(
                  color: _AddArticleColors.inputBorder,
                  width: 1.2,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                'Batal',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _AddArticleColors.textMuted,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 3,
          child: SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _handleSaveArticle,
              style: ElevatedButton.styleFrom(
                backgroundColor: _AddArticleColors.primaryYellow,
                foregroundColor: _AddArticleColors.textDark,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline_rounded, size: 18),
                  SizedBox(width: 6),
                  Text(
                    'Simpan Artikel',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
