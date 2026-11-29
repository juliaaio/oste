import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../services/article_repository.dart';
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
/// - Pilihan Gambar Artikel dari Asset Bawaan (Predefined Assets) via BottomSheet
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
  final TextEditingController _sourceUrlController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();

  // FocusNodes
  final FocusNode _contentFocusNode = FocusNode();

  String _publicationStatus = 'Dipublikasikan'; // 'Dipublikasikan' atau 'Draft'

  // Gambar Artikel yang dipilih (path asset bawaan)
  String _selectedArticleImage = 'assets/images/articles/ac1.jpeg';

  // Daftar Gambar Artikel Bawaan (Predefined Assets)
  static const List<String> _predefinedArticleImages = [
    'assets/images/articles/ac1.jpeg',
    'assets/images/articles/ac2.jpeg',
    'assets/images/articles/ac3.jpeg',
    'assets/images/articles/ac4.jpeg',
    'assets/images/articles/ac5.jpeg',
    'assets/images/articles/ac6.jpeg',
    'assets/images/articles/ac7.jpeg',
    'assets/images/articles/ac8.jpeg',
    'assets/images/articles/ac9.jpeg',
    'assets/images/articles/ac10.png',
    'assets/images/articles/ac11.jpg',
    'assets/images/articles/ac12.png',
    'assets/images/articles/ac13.jpg',
    'assets/images/articles/ac14.jpeg',
    'assets/images/articles/ac15.png',
    'assets/images/articles/ac16.jpeg',
  ];

  bool _isLoading = false;
  String _loadingStatusText = 'Menyimpan artikel...';

  @override
  void dispose() {
    _contentFocusNode.dispose();
    _titleController.dispose();
    _sourceUrlController.dispose();
    _descriptionController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  // ===========================================================================
  // 1. BOTTOM SHEET PILIHAN GAMBAR ARTIKEL BAWAAN (PREDEFINED ASSETS)
  // ===========================================================================
  void _openImageSelector() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.75,
          ),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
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
                  'Pilih Gambar Artikel',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _AddArticleColors.textHeading,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pilih salah satu gambar artikel bawaan di bawah ini:',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: _AddArticleColors.textMuted,
                  ),
                ),
                const SizedBox(height: 18),

                // Koleksi Gambar Artikel Bawaan (Predefined Assets)
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.1,
                  ),
                  itemCount: _predefinedArticleImages.length,
                  itemBuilder: (context, index) {
                    final imgPath = _predefinedArticleImages[index];
                    final isSelected = _selectedArticleImage == imgPath;

                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedArticleImage = imgPath;
                        });
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Gambar artikel berhasil dipilih.'),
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
                                ? _AddArticleColors.primaryYellow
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
                                imgPath,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Center(
                                  child: Icon(Icons.image, color: Colors.grey),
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
                                    color: _AddArticleColors.primaryYellow,
                                  ),
                                  child: const Icon(
                                    Icons.check,
                                    size: 14,
                                    color: _AddArticleColors.textHeading,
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
          ),
        );
      },
    );
  }

  // ===========================================================================
  // SIMPAN DATA ARTIKEL KE FIRESTORE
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

    setState(() {
      _isLoading = true;
      _loadingStatusText = 'Menyimpan artikel...';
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
    final description = _descriptionController.text.trim();
    final content = _contentController.text.trim();
    final sourceUrl = _sourceUrlController.text.trim();

    // Tentukan sumber referensi artikel (derive site name atau default Osteo)
    String sourceName = 'Osteo';
    if (sourceUrl.isNotEmpty) {
      try {
        final uri = Uri.tryParse(
          sourceUrl.startsWith('http') ? sourceUrl : 'https://$sourceUrl',
        );
        if (uri != null && uri.host.isNotEmpty) {
          final host = uri.host.toLowerCase();
          final parts = host.replaceFirst('www.', '').split('.');
          if (parts.isNotEmpty && parts.first.isNotEmpty) {
            sourceName =
                parts.first[0].toUpperCase() + parts.first.substring(1);
          }
        }
      } catch (_) {}
    }

    try {
      final String finalArticleImageUrl =
          ArticleModel.sanitizeAssetPath(_selectedArticleImage);

      // Simpan Dokumen ke Firestore: gunakan gambar yang dipilih untuk seluruh field
      final newArticle = ArticleModel(
        id: 'art_${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        url: sourceUrl,
        articleImage: finalArticleImageUrl,
        imageAsset: finalArticleImageUrl,
        thumbnailUrl: finalArticleImageUrl,
        description: description,
        content: content,
        source: sourceName,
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

                      // Header: Tombol Kembali & Judul "Tambah Artikel" (tanpa lonceng)
                      _buildHeader(context),
                      const SizedBox(height: 20),

                      // 1. Judul Artikel *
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

                      // 2. Gambar Artikel (Preview 16:9 + Tombol Ubah Gambar)
                      _buildFieldLabel('Gambar Artikel', isRequired: false),
                      const Text(
                        'Pilih gambar artikel dari koleksi gambar bawaan Osteo',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _AddArticleColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildThumbnailPickerCard(),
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

                      // 4. Isi Artikel Lengkap * (Teks Biasa)
                      _buildFieldLabel('Isi Artikel', isRequired: true),
                      const Text(
                        'Tulis isi artikel dalam teks biasa. Gunakan # untuk judul utama, ## untuk subjudul, - untuk poin, dan 1. untuk nomor.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _AddArticleColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildTextInput(
                        controller: _contentController,
                        focusNode: _contentFocusNode,
                        hintText:
                            '# Pencegahan Osteoporosis\nMenjaga kesehatan tulang sangat penting sejak usia muda...\n\n## Langkah-Langkah Pencegahan\n- Konsumsi makanan kaya kalsium dan vitamin D\n- Rutin berolahraga dan latihan beban\n- Hindari kebiasaan merokok\n\n1. Periksakan kepadatan tulang secara berkala\n2. Konsultasikan dengan dokter spesialis ortopedi',
                        maxLines: 16,
                        validator: (v) {
                          if (v == null || v.trim().isEmpty) {
                            return 'Isi artikel wajib diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // 5. Sumber Artikel (Opsional)
                      _buildFieldLabel('Sumber Artikel (Opsional)', isRequired: false),
                      const Text(
                        'Tautan referensi artikel asli (misal: Alodokter, Halodoc, dll)',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _AddArticleColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _buildTextInput(
                        controller: _sourceUrlController,
                        hintText: 'https://www.alodokter.com/osteoporosis',
                        prefixIcon: Icons.link_rounded,
                      ),
                      const SizedBox(height: 16),

                      // 6. Status Publikasi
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
  // WIDGET CARD GAMBAR ARTIKEL (PREVIEW 16:9 + TOMBOL PILIH/UBAH GAMBAR)
  // ===========================================================================
  Widget _buildThumbnailPickerCard() {
    final bool hasImage = _selectedArticleImage.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: hasImage
              ? _AddArticleColors.pastelYellowBorder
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
              child: _buildPreviewImage(),
            ),
          ),

          // Tombol Ubah Gambar (Buka BottomSheet)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _isLoading ? null : _openImageSelector,
                    icon: const Icon(
                      Icons.photo_library_rounded,
                      size: 19,
                      color: _AddArticleColors.amberDark,
                    ),
                    label: const Text(
                      'Ubah Gambar',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: _AddArticleColors.textHeading,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: _AddArticleColors.softButterYellow,
                      side: const BorderSide(
                        color: _AddArticleColors.pastelYellowBorder,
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

  Widget _buildPreviewImage() {
    final path = ArticleModel.sanitizeAssetPath(_selectedArticleImage);
    if (path.isNotEmpty) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildPlaceholder(),
      );
    }
    return _buildPlaceholder();
  }

  Widget _buildPlaceholder() {
    return Container(
      color: const Color(0xFFFFFBEB),
      child: const Center(
        child: Icon(
          Icons.image_outlined,
          size: 48,
          color: Color(0xFFF7C948),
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
        // Judul Halaman
        const Expanded(
          child: Text(
            'Tambah Artikel',
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: _AddArticleColors.textHeading,
              letterSpacing: -0.3,
            ),
          ),
        ),

        // Pengimbang lebar tombol kembali agar judul tetap presisi di tengah
        const SizedBox(width: 44, height: 44),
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
    FocusNode? focusNode,
    IconData? prefixIcon,
    Widget? suffixIcon,
    void Function(String)? onChanged,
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
        focusNode: focusNode,
        maxLines: maxLines,
        onChanged: onChanged,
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
          suffixIcon: suffixIcon,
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
