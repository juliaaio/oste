import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../services/article_repository.dart';
import '../../../services/open_graph_service.dart';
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
  final TextEditingController _sourceUrlController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();

  // FocusNodes
  final FocusNode _sourceUrlFocusNode = FocusNode();
  final FocusNode _contentFocusNode = FocusNode();

  String _publicationStatus = 'Dipublikasikan'; // 'Dipublikasikan' atau 'Draft'

  // Gambar Artikel (khusus Detail Artikel)
  Uint8List? _selectedArticleImageBytes;
  String? _selectedArticleImagePath;

  // Open Graph Metadata State (untuk thumbnail otomatis pada card list)
  String? _ogImageUrl;
  bool _isFetchingMetadata = false;
  String? _lastFetchedUrl;

  bool _isLoading = false;
  String _loadingStatusText = 'Menyimpan artikel...';

  @override
  void initState() {
    super.initState();
    _sourceUrlFocusNode.addListener(_onSourceUrlFocusChanged);
  }

  @override
  void dispose() {
    _sourceUrlFocusNode.removeListener(_onSourceUrlFocusChanged);
    _sourceUrlFocusNode.dispose();
    _contentFocusNode.dispose();
    _titleController.dispose();
    _sourceUrlController.dispose();
    _descriptionController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  // ===========================================================================
  // EKSTRAKSI METADATA OPEN GRAPH KETIKA URL SUMBER KEHILANGAN FOKUS
  // ===========================================================================
  void _onSourceUrlFocusChanged() {
    if (!_sourceUrlFocusNode.hasFocus) {
      final trimmed = _sourceUrlController.text.trim();
      if (trimmed.isNotEmpty &&
          (trimmed.contains('.') || trimmed.startsWith('http'))) {
        _fetchMetadataFromUrl(trimmed);
      }
    }
  }

  Future<void> _fetchMetadataFromUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return;

    if (_lastFetchedUrl == trimmed && _ogImageUrl != null) return;

    setState(() {
      _isFetchingMetadata = true;
    });

    try {
      final meta = await OpenGraphService().extractMetadata(trimmed);

      if (!mounted) return;

      if (meta == null || meta.isEmpty) {
        setState(() {
          _isFetchingMetadata = false;
        });
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak dapat mengambil metadata artikel.'),
            backgroundColor: _AddArticleColors.requiredRed,
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 3),
          ),
        );
        return;
      }

      _lastFetchedUrl = trimmed;

      setState(() {
        _isFetchingMetadata = false;

        // 1. Thumbnail otomatis untuk Card List: disimpan ke _ogImageUrl di latar belakang
        if (meta.hasImage) {
          _ogImageUrl = meta.image;
        }

        // 2. Judul: opsional jika masih kosong, jangan overwrite data admin
        if (_titleController.text.trim().isEmpty && meta.hasTitle) {
          _titleController.text = meta.title!;
        }

        // 3. Deskripsi singkat: opsional jika masih kosong, jangan overwrite
        if (_descriptionController.text.trim().isEmpty && meta.hasDescription) {
          _descriptionController.text = meta.description!;
        }
      });

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Metadata artikel berhasil diambil.'),
          backgroundColor: Color(0xFF16A34A),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isFetchingMetadata = false;
      });
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak dapat mengambil metadata artikel.'),
          backgroundColor: _AddArticleColors.requiredRed,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  // ===========================================================================
  // UPLOAD GAMBAR ARTIKEL DARI GALERI (KHUSUS DETAIL ARTIKEL)
  // ===========================================================================
  Future<void> _pickArticleImage() async {
    try {
      final image = await StorageService().pickFromGallery(
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 80,
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _selectedArticleImageBytes = bytes;
          _selectedArticleImagePath = image.path;
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Gambar artikel berhasil dipilih dari Galeri.'),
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
  // TOOLBAR FORMATTING LOGIC UNTUK ISI ARTIKEL: [B] [I] [U] [• List] [1. List]
  // ===========================================================================
  void _formatSelectedContent({
    required String prefix,
    required String suffix,
    required String defaultPlaceholder,
  }) {
    final text = _contentController.text;
    var selection = _contentController.selection;

    if (!selection.isValid) {
      selection = TextSelection.collapsed(offset: text.length);
    }

    final start = selection.start;
    final end = selection.end;

    if (start != end) {
      // Ada teks yang dipilih admin
      final selectedText = text.substring(start, end);
      final newText =
          text.replaceRange(start, end, '$prefix$selectedText$suffix');
      _contentController.value = TextEditingValue(
        text: newText,
        selection: TextSelection(
          baseOffset: start + prefix.length,
          extentOffset: start + prefix.length + selectedText.length,
        ),
      );
    } else {
      // Kursor tanpa seleksi teks
      final insertText = '$prefix$defaultPlaceholder$suffix';
      final newText = text.replaceRange(start, end, insertText);
      _contentController.value = TextEditingValue(
        text: newText,
        selection: TextSelection(
          baseOffset: start + prefix.length,
          extentOffset: start + prefix.length + defaultPlaceholder.length,
        ),
      );
    }
    _contentFocusNode.requestFocus();
  }

  void _formatListContent({required bool isNumbered}) {
    final text = _contentController.text;
    var selection = _contentController.selection;

    if (!selection.isValid) {
      selection = TextSelection.collapsed(offset: text.length);
    }

    final start = selection.start;
    final end = selection.end;

    if (start != end) {
      final selectedText = text.substring(start, end);
      final lines = selectedText.split('\n');
      var num = 1;
      final formattedLines = lines.map((line) {
        if (line.trim().isEmpty) return line;
        if (isNumbered) {
          return RegExp(r'^\d+\.\s').hasMatch(line.trimLeft())
              ? line
              : '${num++}. $line';
        } else {
          return line.trimLeft().startsWith('- ') ||
                  line.trimLeft().startsWith('• ')
              ? line
              : '- $line';
        }
      }).join('\n');

      final newText = text.replaceRange(start, end, formattedLines);
      _contentController.value = TextEditingValue(
        text: newText,
        selection: TextSelection(
          baseOffset: start,
          extentOffset: start + formattedLines.length,
        ),
      );
    } else {
      final prefix = isNumbered ? '1. ' : '- ';
      const placeholder = 'Poin edukasi';
      final needsNewline = start > 0 && !text.endsWith('\n');
      final insertText = '${needsNewline ? '\n' : ''}$prefix$placeholder\n';
      final newText = text.replaceRange(start, end, insertText);
      final newStart = start + (needsNewline ? 1 : 0) + prefix.length;
      _contentController.value = TextEditingValue(
        text: newText,
        selection: TextSelection(
          baseOffset: newStart,
          extentOffset: newStart + placeholder.length,
        ),
      );
    }
    _contentFocusNode.requestFocus();
  }

  // ===========================================================================
  // WIDGET TOOLBAR EDITOR SEDERHANA: [B] [I] [U] [• List] [1. List]
  // ===========================================================================
  Widget _buildEditorToolbar() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _AddArticleColors.inputBorder,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildToolbarFormatButton(
              label: 'B',
              tooltip: 'Tebal (Bold)',
              isBold: true,
              onPressed: () => _formatSelectedContent(
                prefix: '**',
                suffix: '**',
                defaultPlaceholder: 'teks tebal',
              ),
            ),
            const SizedBox(width: 6),
            _buildToolbarFormatButton(
              label: 'I',
              tooltip: 'Miring (Italic)',
              isItalic: true,
              onPressed: () => _formatSelectedContent(
                prefix: '*',
                suffix: '*',
                defaultPlaceholder: 'teks miring',
              ),
            ),
            const SizedBox(width: 6),
            _buildToolbarFormatButton(
              label: 'U',
              tooltip: 'Garis Bawah (Underline)',
              isUnderline: true,
              onPressed: () => _formatSelectedContent(
                prefix: '<u>',
                suffix: '</u>',
                defaultPlaceholder: 'teks garis bawah',
              ),
            ),
            _buildToolbarDivider(),
            _buildToolbarListButton(
              label: '• List',
              tooltip: 'Daftar Poin (Bullet List)',
              onPressed: () => _formatListContent(isNumbered: false),
            ),
            const SizedBox(width: 6),
            _buildToolbarListButton(
              label: '1. List',
              tooltip: 'Daftar Nomor (Numbered List)',
              onPressed: () => _formatListContent(isNumbered: true),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildToolbarFormatButton({
    required String label,
    required String tooltip,
    bool isBold = false,
    bool isItalic = false,
    bool isUnderline = false,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onPressed,
          child: Container(
            constraints: const BoxConstraints(minWidth: 32),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: const Color(0xFFE2E8F0),
                width: 1,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isBold ? FontWeight.w900 : FontWeight.w700,
                fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
                decoration: isUnderline
                    ? TextDecoration.underline
                    : TextDecoration.none,
                color: _AddArticleColors.textDark,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbarListButton({
    required String label,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onPressed,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: const Color(0xFFE2E8F0),
                width: 1,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: _AddArticleColors.textDark,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToolbarDivider() {
    return Container(
      width: 1,
      height: 20,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: const Color(0xFFE2E8F0),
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
      _loadingStatusText = _selectedArticleImageBytes != null
          ? 'Mengunggah gambar artikel...'
          : 'Menyimpan artikel...';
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
          sourceName = OpenGraphService.deriveSiteName(uri);
        }
      } catch (_) {}
    }

    try {
      // 1. Gambar Artikel: Khusus untuk tampilan Detail Artikel
      String finalArticleImageUrl = 'assets/images/articles/ac1.jpeg';
      if (_selectedArticleImageBytes != null) {
        finalArticleImageUrl = await StorageService().uploadImage(
          destinationFolder: 'articles',
          bytes: _selectedArticleImageBytes!,
          filePath: _selectedArticleImagePath,
        );
      }

      if (!mounted) return;
      setState(() {
        _loadingStatusText = 'Menyimpan artikel...';
      });

      // 2. Thumbnail card: otomatis dari OpenGraph (og:image) atau fallback ke default asset
      final String finalThumbnailUrl =
        (_ogImageUrl != null && _ogImageUrl!.trim().isNotEmpty)
            ? _ogImageUrl!.trim()
            : 'assets/images/articles/ac1.jpeg';

      // 3. Simpan Dokumen ke Firestore sesuai field yang ditentukan
      final newArticle = ArticleModel(
        id: 'art_${DateTime.now().millisecondsSinceEpoch}',
        title: title,
        url: sourceUrl,
        articleImage: finalArticleImageUrl,
        imageAsset: finalArticleImageUrl,
        thumbnailUrl: finalThumbnailUrl,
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

                      // 2. Field Baru: Gambar Artikel (Upload Galeri untuk Detail Artikel)
                      _buildFieldLabel('Gambar Artikel', isRequired: false),
                      const Text(
                        'Upload gambar utama dari Galeri (khusus digunakan pada halaman Detail Artikel)',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _AddArticleColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildArticleImageUploader(),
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

                      // 4. Isi Artikel Lengkap * (dengan Toolbar Editor sederhana)
                      _buildFieldLabel('Isi Artikel', isRequired: true),
                      const Text(
                        'Tulis isi materi artikel lengkap yang akan dibaca pengguna',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _AddArticleColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _buildEditorToolbar(),
                      const SizedBox(height: 8),
                      _buildTextInput(
                        controller: _contentController,
                        focusNode: _contentFocusNode,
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

                      // 5. Sumber Artikel (Opsional)
                      _buildFieldLabel('Sumber Artikel (Opsional)', isRequired: false),
                      const Text(
                        'Tautan referensi artikel asli. Thumbnail card artikel otomatis diambil dari tautan ini saat kolom kehilangan fokus.',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: _AddArticleColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _buildTextInput(
                        controller: _sourceUrlController,
                        focusNode: _sourceUrlFocusNode,
                        hintText: 'https://www.alodokter.com/osteoporosis',
                        prefixIcon: Icons.link_rounded,
                        suffixIcon: _isFetchingMetadata
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: _AddArticleColors.amberDark,
                                  ),
                                ),
                              )
                            : (_sourceUrlController.text.trim().isNotEmpty
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.sync_rounded,
                                      size: 20,
                                      color: _AddArticleColors.amberDark,
                                    ),
                                    tooltip: 'Ambil metadata dari URL',
                                    onPressed: () => _fetchMetadataFromUrl(
                                      _sourceUrlController.text.trim(),
                                    ),
                                  )
                                : null),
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
  // WIDGET GAMBAR ARTIKEL DARI GALERI (UNTUK HALAMAN DETAIL ARTIKEL)
  // ===========================================================================
  Widget _buildArticleImageUploader() {
    if (_selectedArticleImageBytes != null) {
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
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.memory(
                  _selectedArticleImageBytes!,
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
                      'Gambar artikel dipilih dari Galeri',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: _AddArticleColors.textDark,
                      ),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _pickArticleImage,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('Ganti'),
                    style: TextButton.styleFrom(
                      foregroundColor: _AddArticleColors.amberDark,
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      setState(() {
                        _selectedArticleImageBytes = null;
                        _selectedArticleImagePath = null;
                      });
                    },
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    color: _AddArticleColors.requiredRed,
                    tooltip: 'Hapus gambar',
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return InkWell(
      onTap: _pickArticleImage,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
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
              width: 54,
              height: 54,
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
                size: 26,
                color: _AddArticleColors.amberDark,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Upload Gambar Artikel',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: _AddArticleColors.textHeading,
              ),
            ),
            const SizedBox(height: 4),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Pilih gambar dari Galeri HP untuk ditampilkan di halaman Detail Artikel',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: _AddArticleColors.textMuted,
                  height: 1.35,
                ),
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
