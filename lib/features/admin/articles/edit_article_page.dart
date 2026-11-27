import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../services/article_repository.dart';
import '../../../services/storage_service.dart';
import '../widgets/admin_bottom_navigation_bar.dart';
import 'admin_article_model.dart';

/// Palet warna tema Edit Artikel Admin sesuai identitas visual Osteo
class _EditArticleColors {
  static const Color background = Color(0xFFFFF9E8);
  static const Color waveDecor = Color(0xFFFEED9F);

  // Aksen Kuning Butter & Tombol
  static const Color primaryYellow = Color(0xFFF7C948);
  static const Color pastelYellowBorder = Color(0xFFFDE68A);
  static const Color softButterYellow = Color(0xFFFFF9E5);
  static const Color amberDark = Color(0xFFD97706);

  // Aksen Hijau & Merah
  static const Color requiredRed = Color(0xFFEF4444);
  static const Color badgeGreenBg = Color(0xFFE8F8EE);
  static const Color badgeGreenText = Color(0xFF16A34A);
  static const Color badgeDraftBg = Color(0xFFFEF3C7);
  static const Color badgeDraftText = Color(0xFFD97706);

  // Tipografi
  static const Color textDark = Color(0xFF1E293B);
  static const Color textHeading = Color(0xFF0F172A);
  static const Color textMuted = Color(0xFF64748B);
  static const Color textLight = Color(0xFF94A3B8);
}

/// Painter dekorasi background lengkungan lembut butter yellow di sudut kanan atas
class _EditArticleBackgroundPainter extends CustomPainter {
  const _EditArticleBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final basePaint = Paint()..color = _EditArticleColors.background;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), basePaint);

    final wavePaintTop = Paint()
      ..color = _EditArticleColors.waveDecor.withValues(alpha: 0.45)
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

/// Halaman Edit Artikel Admin Osteo
/// - Mengganti Thumbnail via image_picker dari Galeri
/// - Preview thumbnail lama atau gambar baru dari galeri (16:9)
/// - Thumbnail baru disimpan ke Firebase Storage lalu downloadURL disimpan ke Firestore
/// - Input Isi Artikel lengkap (TextFormField maxLines: 15-20)
/// - Deskripsi singkat sebagai ringkasan card
class EditArticlePage extends StatefulWidget {
  final AdminArticleItem article;

  const EditArticlePage({
    super.key,
    required this.article,
  });

  @override
  State<EditArticlePage> createState() => _EditArticlePageState();
}

class _EditArticlePageState extends State<EditArticlePage> {
  final _formKey = GlobalKey<FormState>();

  // Controller Form Input
  late final TextEditingController _titleController;
  late final TextEditingController _urlController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _contentController;
  late final TextEditingController _sourceController;

  late String _publicationStatus; // 'Dipublikasikan' atau 'Draft'

  // Image State
  late String _existingThumbnailUrl;
  Uint8List? _selectedImageBytes;
  String? _selectedImagePath;

  bool _isLoading = false;
  String _loadingStatusText = 'Menyimpan artikel...';

  @override
  void initState() {
    super.initState();
    final a = widget.article;

    _titleController = TextEditingController(text: a.title);
    _urlController = TextEditingController(text: a.url);
    _descriptionController = TextEditingController(text: a.description);
    _contentController = TextEditingController(text: a.content);
    _sourceController = TextEditingController(
      text: a.source.isNotEmpty ? a.source : 'Alodokter',
    );
    _publicationStatus = a.isPublished ? 'Dipublikasikan' : 'Draft';
    _existingThumbnailUrl = a.thumbnailUrl;
  }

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
  // 1. IMAGE PICKER UNTUK GANTI THUMBNAIL DARI GALERI (KOMPRESI & RESIZE)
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
              content: Text('Gambar thumbnail baru berhasil dipilih dari Galeri.'),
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
            backgroundColor: _EditArticleColors.requiredRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // ===========================================================================
  // 2. SIMPAN PERUBAHAN: UPLOAD STORAGE (JIKA ADA GAMBAR BARU) & UPDATE FIRESTORE
  // ===========================================================================
  Future<void> _handleSaveArticle() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Mohon lengkapi semua kolom bertanda bintang (*)'),
          backgroundColor: _EditArticleColors.requiredRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _loadingStatusText = _selectedImageBytes != null
          ? 'Mengunggah thumbnail...'
          : 'Menyimpan artikel...';
    });

    final title = _titleController.text.trim();
    final url = _urlController.text.trim();
    final description = _descriptionController.text.trim();
    final content = _contentController.text.trim();
    final source = _sourceController.text.trim().isNotEmpty
        ? _sourceController.text.trim()
        : 'Osteo';

    try {
      String finalDownloadUrl = _existingThumbnailUrl;

      // Jika admin memilih gambar baru dari galeri, unggah ke Firebase Storage menggunakan StorageService
      if (_selectedImageBytes != null) {
        finalDownloadUrl = await StorageService().uploadImage(
          destinationFolder: 'articles',
          bytes: _selectedImageBytes!,
          filePath: _selectedImagePath,
        );

        if (!mounted) return;
        setState(() {
          _loadingStatusText = 'Menyimpan artikel...';
        });
      }

      // Perbarui Dokumen di Firestore (Hanya URL gambar, bukan data file)
      final updatedArticle = widget.article.copyWith(
        title: title,
        url: url,
        thumbnailUrl: finalDownloadUrl,
        imageAsset: finalDownloadUrl,
        description: description,
        content: content,
        source: source,
        status: _publicationStatus,
      );

      await ArticleRepository().updateArticle(updatedArticle);

      if (!mounted) return;
      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Perubahan artikel berhasil disimpan.'),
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
          content: Text('Gagal memperbarui artikel: $e'),
          backgroundColor: _EditArticleColors.requiredRed,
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
      backgroundColor: _EditArticleColors.background,
      body: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(
              painter: _EditArticleBackgroundPainter(),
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

                    // Header: Tombol Kembali & Judul "Edit Artikel"
                    _buildHeader(context),
                    const SizedBox(height: 20),

                    // 1. Thumbnail Artikel dari Galeri (Preview 16:9 + Tombol Ganti)
                    _buildFieldLabel('Thumbnail Artikel', isRequired: true),
                    _buildThumbnailPickerCard(),
                    const SizedBox(height: 18),

                    // 2. Judul Artikel *
                    _buildFieldLabel('Judul Artikel', isRequired: true),
                    _buildTextInput(
                      controller: _titleController,
                      hintText: 'Contoh: Mengenal Osteoporosis: Penyebab dan Gejala',
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Judul artikel wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // 3. Link Artikel (URL)
                    _buildFieldLabel('Link Artikel (URL)', isRequired: false),
                    _buildTextInput(
                      controller: _urlController,
                      hintText: 'https://www.alodokter.com/osteoporosis...',
                      prefixIcon: Icons.link_rounded,
                    ),
                    const SizedBox(height: 16),

                    // 4. Deskripsi Singkat * (Untuk ringkasan card)
                    _buildFieldLabel('Deskripsi Singkat', isRequired: true),
                    const Text(
                      'Ringkasan singkat yang akan tampil pada Card Artikel di beranda edukasi',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: _EditArticleColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildTextInput(
                      controller: _descriptionController,
                      hintText: 'Tulis ringkasan singkat artikel seputar kesehatan tulang...',
                      maxLines: 3,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Deskripsi singkat wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // 5. Isi Artikel Lengkap * (maxLines: 16)
                    _buildFieldLabel('Isi Artikel Lengkap', isRequired: true),
                    const Text(
                      'Tulis isi materi edukasi lengkap artikel (Gejala, Penyebab, Pencegahan, Rekomendasi, dll.)',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: _EditArticleColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildTextInput(
                      controller: _contentController,
                      hintText: 'Tulis isi artikel secara detail dan mendalam di sini...\n\nContoh:\n1. Gejala Osteoporosis\nOsteoporosis sering disebut penyakit hening karena...',
                      maxLines: 16,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Isi artikel lengkap wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),

                    // 6. Sumber Artikel *
                    _buildFieldLabel('Sumber Artikel', isRequired: true),
                    _buildTextInput(
                      controller: _sourceController,
                      hintText: 'Contoh: Alodokter, Kemenkes RI, Halodoc',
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

                    // Tombol Aksi: Simpan Perubahan Artikel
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
                color: _EditArticleColors.textDark,
              ),
            ),
          ),
        ),
<<<<<<< HEAD
        const Text(
          'Edit Artikel',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: _EditArticleColors.textHeading,
            letterSpacing: -0.3,
=======

        // Judul Halaman
        Expanded(
          child: Text(
            'Edit Artikel',
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: _EditArticleColors.textDark,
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
                color: _EditArticleColors.textDark,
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

  // ===========================================================================
  // WIDGET CARD PICKER & PREVIEW THUMBNAIL (16:9)
  // ===========================================================================
  Widget _buildThumbnailPickerCard() {
    final bool hasNewImage = _selectedImageBytes != null;
    final bool hasExistingImage = _existingThumbnailUrl.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: hasNewImage || hasExistingImage
              ? _EditArticleColors.pastelYellowBorder
              : const Color(0xFFE2E8F0),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Pratinjau Gambar 16:9
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(19)),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: _buildPreviewImage(hasNewImage, hasExistingImage),
            ),
          ),

          // Tombol Pilih / Ganti Gambar dari Galeri
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading ? null : _pickThumbnail,
                    icon: const Icon(
                      Icons.photo_library_rounded,
                      size: 19,
                      color: _EditArticleColors.amberDark,
                    ),
                    label: Text(
                      hasNewImage || hasExistingImage
                          ? 'Ganti Gambar dari Galeri'
                          : 'Pilih Gambar dari Galeri',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _EditArticleColors.textHeading,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: _EditArticleColors.softButterYellow,
                      side: const BorderSide(
                        color: _EditArticleColors.pastelYellowBorder,
                        width: 1.2,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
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

  Widget _buildPreviewImage(bool hasNewImage, bool hasExistingImage) {
    if (hasNewImage) {
      return Stack(
        fit: StackFit.expand,
        children: [
          Image.memory(
            _selectedImageBytes!,
            fit: BoxFit.cover,
          ),
          Positioned(
            top: 10,
            right: 10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle_rounded,
                      color: Color(0xFF22C55E), size: 14),
                  SizedBox(width: 4),
                  Text(
                    'Gambar Baru',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    if (hasExistingImage) {
      final thumb = _existingThumbnailUrl.trim();
      if (thumb.startsWith('data:image')) {
        try {
          final commaIndex = thumb.indexOf(',');
          final base64Data = commaIndex != -1 ? thumb.substring(commaIndex + 1) : thumb;
          final bytes = base64Decode(base64Data);
          return Image.memory(bytes, fit: BoxFit.cover);
        } catch (_) {}
      }

      if (thumb.startsWith('http://') || thumb.startsWith('https://')) {
        return Image.network(
          thumb,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Container(
              color: const Color(0xFFFFFBEB),
              child: const Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Color(0xFFD97706),
                  ),
                ),
              ),
            );
          },
          errorBuilder: (_, _, _) => _buildPlaceholder(),
        );
      }

      if (!thumb.startsWith('http')) {
        return Image.asset(
          thumb,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildPlaceholder(),
        );
      }
    }

    return _buildPlaceholder();
  }

  Widget _buildPlaceholder() {
    return Container(
      color: const Color(0xFFFFFBEB),
      child: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.add_photo_alternate_outlined,
              size: 40,
              color: Color(0xFFD97706),
            ),
            SizedBox(height: 8),
            Text(
              'Belum ada thumbnail artikel',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFFB45309),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label, {required bool isRequired}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: _EditArticleColors.textHeading,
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
                color: _EditArticleColors.requiredRed,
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
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      style: const TextStyle(
        fontSize: 13.5,
        color: _EditArticleColors.textDark,
        fontWeight: FontWeight.w500,
        height: 1.45,
      ),
      validator: validator,
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(
          fontSize: 13,
          color: _EditArticleColors.textLight,
          fontWeight: FontWeight.w400,
        ),
        prefixIcon: prefixIcon != null
            ? Icon(
                prefixIcon,
                size: 20,
                color: _EditArticleColors.textMuted,
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: Color(0xFFE2E8F0),
            width: 1.2,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: _EditArticleColors.primaryYellow,
            width: 1.8,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: _EditArticleColors.requiredRed,
            width: 1.2,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: _EditArticleColors.requiredRed,
            width: 1.6,
          ),
        ),
      ),
    );
  }

  Widget _buildPublicationStatusSelector() {
    final isPublished = _publicationStatus == 'Dipublikasikan';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1.2,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isPublished
                      ? _EditArticleColors.badgeGreenText
                      : _EditArticleColors.badgeDraftText,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                isPublished ? 'Dipublikasikan (Publik)' : 'Draft (Disimpan Saja)',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _EditArticleColors.textDark,
                ),
              ),
            ],
          ),
          Switch(
            value: isPublished,
            activeThumbColor: _EditArticleColors.badgeGreenText,
            activeTrackColor: _EditArticleColors.badgeGreenBg,
            inactiveThumbColor: _EditArticleColors.badgeDraftText,
            inactiveTrackColor: _EditArticleColors.badgeDraftBg,
            onChanged: (val) {
              setState(() {
                _publicationStatus = val ? 'Dipublikasikan' : 'Draft';
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    if (_isLoading) {
      return Container(
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          color: _EditArticleColors.softButterYellow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _EditArticleColors.pastelYellowBorder,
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
                color: _EditArticleColors.amberDark,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              _loadingStatusText,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _EditArticleColors.amberDark,
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        onPressed: _handleSaveArticle,
        style: ElevatedButton.styleFrom(
          backgroundColor: _EditArticleColors.primaryYellow,
          foregroundColor: _EditArticleColors.textHeading,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: const Text(
          'Simpan Perubahan Artikel',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
