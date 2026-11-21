import 'package:flutter/material.dart';
import 'package:oste/models/education_model.dart';
import 'package:oste/services/education_repository.dart';
import 'package:url_launcher/url_launcher.dart';

/// Halaman Detail Edukasi tunggal yang dinamis untuk seluruh kategori
/// (Latihan, Nutrisi, Vitamin, maupun materi baru buatan Admin).
/// Menggunakan desain dan layout yang seragam mengacu pada halaman Vitamin.
class EducationDetailPage extends StatefulWidget {
  final String educationId;
  final EducationModel? initialEducation;

  const EducationDetailPage({
    super.key,
    required this.educationId,
    this.initialEducation,
  });

  @override
  State<EducationDetailPage> createState() => _EducationDetailPageState();
}

class _EducationDetailPageState extends State<EducationDetailPage> {
  final EducationRepository _educationRepo = EducationRepository();

  /// Ekstraksi YouTube Video ID untuk mendapatkan thumbnail resolusi tinggi
  String? _getYoutubeThumbnail(String url) {
    if (url.trim().isEmpty) return null;
    final regExp = RegExp(
      r'(?:https?:\/\/)?(?:www\.)?(?:youtube\.com\/(?:[^\/\n\s]+\/\S+\/|(?:v|e(?:mbed)?)\/|\S*?[?&]v=)|youtu\.be\/)([a-zA-Z0-9_-]{11})',
      caseSensitive: false,
    );
    final match = regExp.firstMatch(url);
    if (match != null && match.groupCount >= 1) {
      final videoId = match.group(1);
      return 'https://img.youtube.com/vi/$videoId/hqdefault.jpg';
    }
    return null;
  }

  /// Membuka tautan video YouTube di aplikasi eksternal
  Future<void> _openVideo(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    try {
      final uri = Uri.parse(trimmed);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak dapat membuka tautan video.'),
          backgroundColor: Color(0xFFE11D48),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _educationRepo,
      builder: (context, _) {
        final education = _educationRepo.getEducationById(widget.educationId) ??
            widget.initialEducation;

        if (education == null) {
          return Scaffold(
            backgroundColor: Colors.white,
            appBar: AppBar(
              backgroundColor: Colors.white,
              elevation: 0,
              scrolledUnderElevation: 0,
              centerTitle: true,
              leading: IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 20,
                  color: Color(0xFF1E293B),
                ),
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              title: const Text(
                'Detail Edukasi',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(
                        Icons.menu_book_outlined,
                        size: 32,
                        color: Color(0xFF94A3B8),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Materi Edukasi Tidak Ditemukan',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Materi ini mungkin telah dihapus atau belum disinkronkan.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF64748B),
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF7C948),
                        foregroundColor: const Color(0xFF1E293B),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 12,
                        ),
                      ),
                      child: const Text(
                        'Kembali',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        final hasVideo = education.videoUrl.trim().isNotEmpty;
        final hasImage = education.imageUrl.trim().isNotEmpty;
        final youtubeThumbnail = _getYoutubeThumbnail(education.videoUrl);

        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: Colors.white,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: true,
            leading: IconButton(
              icon: const Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 20,
                color: Color(0xFF1E293B),
              ),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: Text(
              education.category.isNotEmpty ? education.category : 'Edukasi',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E293B),
              ),
            ),
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // =========================================================
                  // 1. HERO SECTION DI ATAS (Video Player / Cover Image)
                  // =========================================================
                  if (hasVideo)
                    _buildVideoHero(education, youtubeThumbnail)
                  else if (hasImage)
                    _buildCoverHero(education)
                  else
                    _buildDefaultHero(education),

                  const SizedBox(height: 20),

                  // =========================================================
                  // 2. KONTEN EDUKASI DENGAN SECTION KONSISTEN HALAMAN VITAMIN
                  // =========================================================
                  ..._buildDynamicSections(education),

                  const SizedBox(height: 18),

                  // =========================================================
                  // 3. SECTION "Ingat!" (Tips Edukasi Penting)
                  // =========================================================
                  const _TipsCard(),
                  const SizedBox(height: 16),

                  // =========================================================
                  // 4. QUOTE PENUTUP MOTIVASI
                  // =========================================================
                  const _QuoteCard(),
                  const SizedBox(height: 14),

                  // =========================================================
                  // 5. HOME INDICATOR HALUS DI BAGIAN PALING BAWAH
                  // =========================================================
                  Center(
                    child: Container(
                      width: 48,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF ).withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ===========================================================================
  // WIDGET HERO COVER (VIDEO PLAYER & GAMBAR COVER)
  // ===========================================================================

  Widget _buildVideoHero(EducationModel education, String? youtubeThumbnail) {
    final imageSource = youtubeThumbnail ??
        (education.imageUrl.isNotEmpty ? education.imageUrl : null);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFFDE68A).withValues(alpha: 0.9),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE5A124).withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openVideo(education.videoUrl),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Thumbnail Gambar YouTube / Network / Asset
                ClipRRect(
                  borderRadius: BorderRadius.circular(19),
                  child: imageSource != null && imageSource.startsWith('http')
                      ? Image.network(
                          imageSource,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _buildFallbackCover(education),
                        )
                      : (imageSource != null && imageSource.isNotEmpty
                          ? Image.asset(
                              imageSource,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) =>
                                  _buildFallbackCover(education),
                            )
                          : _buildFallbackCover(education)),
                ),

                // Lapisan redup lembut agar tombol play kontras
                ClipRRect(
                  borderRadius: BorderRadius.circular(19),
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.22),
                  ),
                ),

                // Tombol Play Segitiga di Tengah Khas Halaman Vitamin
                Center(
                  child: Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.50),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.85),
                        width: 2.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: 14,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Padding(
                        padding: EdgeInsets.only(left: 3.5),
                        child: Icon(
                          Icons.play_arrow_rounded,
                          size: 34,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),

                // Badge Indikator "Tonton Video" di Sudut Kanan Bawah
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.2),
                        width: 0.8,
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.smart_display_rounded,
                          size: 13,
                          color: Color(0xFFFF0000),
                        ),
                        SizedBox(width: 4.5),
                        Text(
                          'Tonton Video',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCoverHero(EducationModel education) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFFDE68A).withValues(alpha: 0.9),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE5A124).withValues(alpha: 0.10),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: education.imageUrl.startsWith('http')
              ? Image.network(
                  education.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _buildFallbackCover(education),
                )
              : Image.asset(
                  education.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _buildFallbackCover(education),
                ),
        ),
      ),
    );
  }

  Widget _buildDefaultHero(EducationModel education) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFFDE68A).withValues(alpha: 0.9),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE5A124).withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: _buildFallbackCover(education),
        ),
      ),
    );
  }

  Widget _buildFallbackCover(EducationModel education) {
    final cat = education.category.toLowerCase();
    IconData icon = Icons.menu_book_rounded;
    if (cat.contains('latih') || cat.contains('olahraga')) {
      icon = Icons.fitness_center_rounded;
    } else if (cat.contains('nutrisi') || cat.contains('makan')) {
      icon = Icons.restaurant_rounded;
    } else if (cat.contains('vitamin')) {
      icon = Icons.medication_rounded;
    }

    return Container(
      color: const Color(0xFFFEF3C7),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.8),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 30,
                color: const Color(0xFFD97706),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              education.title,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF78350F),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // PARSER KONTEN DINAMIS KONSISTEN DENGAN SECTION HALAMAN VITAMIN
  // ===========================================================================

  List<Widget> _buildDynamicSections(EducationModel education) {
    final widgets = <Widget>[];

    // Narasi Pembuka / Pendahuluan
    if (education.description.trim().isNotEmpty) {
      widgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Text(
            education.description.trim(),
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.55,
              color: Color(0xFF475569),
            ),
          ),
        ),
      );
    }

    final rawContent = education.content.trim();
    if (rawContent.isEmpty) {
      return widgets;
    }

    // Split teks per blok paragraf double-newline
    final blocks = rawContent.split(RegExp(r'\n{2,}'));

    for (final block in blocks) {
      final trimmed = block.trim();
      if (trimmed.isEmpty) continue;

      final lines = trimmed.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
      if (lines.isEmpty) continue;

      final firstLine = lines.first;

      // Cek apakah blok ini merupakan list poin / bullet / rekomendasi
      final isBulletList = lines.any((l) => l.startsWith('•') || l.startsWith('-'));
      final isNumberedList = lines.any((l) => RegExp(r'^\d+\.\s+').hasMatch(l));

      if (isBulletList || isNumberedList) {
        // Blok berupa daftar item / bullet points
        String cardTitle = 'Panduan & Rekomendasi';
        final items = <String>[];

        // Jika baris pertama adalah judul daftar (misal diakhiri titik dua ':')
        int startIndex = 0;
        if (!firstLine.startsWith('•') && !firstLine.startsWith('-') && !RegExp(r'^\d+\.\s+').hasMatch(firstLine)) {
          cardTitle = firstLine.replaceAll(RegExp(r':$'), '');
          startIndex = 1;
        }

        for (int i = startIndex; i < lines.length; i++) {
          final line = lines[i];
          final cleanItem = line.replaceFirst(RegExp(r'^(\d+\.\s*|[•\-]\s*)'), '').trim();
          if (cleanItem.isNotEmpty) {
            items.add(cleanItem);
          }
        }

        // Tentukan ikon card yang cocok berdasarkan judul
        IconData cardIcon = Icons.assignment_outlined;
        final tLower = cardTitle.toLowerCase();
        if (tLower.contains('makan') || tLower.contains('nutrisi') || tLower.contains('konsumsi')) {
          cardIcon = Icons.restaurant_rounded;
        } else if (tLower.contains('tips') || tLower.contains('ingat') || tLower.contains('aman')) {
          cardIcon = Icons.lightbulb_outline_rounded;
        } else if (tLower.contains('olahraga') || tLower.contains('latih') || tLower.contains('gerak')) {
          cardIcon = Icons.fitness_center_rounded;
        } else if (tLower.contains('usia') || tLower.contains('kebutuhan') || tLower.contains('dosis')) {
          cardIcon = Icons.assignment_outlined;
        }

        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: _InfoCard(
              icon: cardIcon,
              title: cardTitle,
              items: items,
            ),
          ),
        );
      } else {
        // Blok berupa Section Judul + Paragraf Narasi
        // Periksa apakah baris pertama berupa heading/judul section
        final looksLikeHeading = firstLine.length <= 60 &&
            (firstLine.endsWith('?') ||
                firstLine.endsWith(':') ||
                RegExp(r'^\d+\.').hasMatch(firstLine) ||
                firstLine.startsWith('Mengapa') ||
                firstLine.startsWith('Peran') ||
                firstLine.startsWith('Manfaat') ||
                firstLine.startsWith('Nutrisi') ||
                firstLine.startsWith('Jenis') ||
                firstLine.startsWith('Rekomendasi') ||
                firstLine.startsWith('Tips') ||
                firstLine.startsWith('Konsultasi'));

        if (looksLikeHeading && lines.length > 1) {
          final sectionTitle = firstLine.replaceAll(RegExp(r':$'), '');
          final paragraphs = lines.sublist(1);

          widgets.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 22),
              child: _ArticleBlock(
                title: sectionTitle,
                paragraphs: paragraphs,
              ),
            ),
          );
        } else if (looksLikeHeading && lines.length == 1) {
          final sectionTitle = firstLine.replaceAll(RegExp(r':$'), '');
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildSectionHeader(sectionTitle),
            ),
          );
        } else {
          // Paragraf narasi biasa
          widgets.add(
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Text(
                trimmed,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.55,
                  color: Color(0xFF475569),
                ),
              ),
            ),
          );
        }
      }
    }

    return widgets;
  }

  Widget _buildSectionHeader(String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: const Color(0xFFF7C948),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
              letterSpacing: -0.2,
            ),
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// KOMPONEN-KOMPONEN KONSISTEN DENGAN HALAMAN VITAMIN
// =============================================================================

/// Widget section artikel dengan aksen kuning dan paragraf naratif
class _ArticleBlock extends StatelessWidget {
  final String title;
  final List<String> paragraphs;

  const _ArticleBlock({
    required this.title,
    required this.paragraphs,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                color: const Color(0xFFF7C948),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...paragraphs.map(
          (text) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.55,
                color: Color(0xFF475569),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Info card berisi icon box, judul tebal, dan daftar poin rekomendasi/makanan/kebutuhan
class _InfoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<String> items;

  const _InfoCard({
    required this.icon,
    required this.title,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFFDE68A),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE5A124).withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Icon box + Judul tebal
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3D0),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFFDE68A).withValues(alpha: 0.8),
                    width: 1,
                  ),
                ),
                child: Icon(
                  icon,
                  color: const Color(0xFFE5A124),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                    height: 1.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Daftar bullet points emas
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '•  ',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFE5A124),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      item,
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.45,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Card Tips edukasi penting ("Ingat!")
class _TipsCard extends StatelessWidget {
  const _TipsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFFDE68A),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE5A124).withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(
              color: Color(0xFFFFF3D0),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.wb_sunny_rounded,
              color: Color(0xFFF59E0B),
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ingat!',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                SizedBox(height: 5),
                Text(
                  'Aktivitas fisik teratur, nutrisi seimbang, dan asupan vitamin yang cukup bekerja saling melengkapi menjaga kesehatan tulang. Selalu konsultasikan dengan dokter atau fisioterapis untuk mendapatkan anjuran yang paling sesuai dengan kondisi tubuh Anda.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: Color(0xFF785535),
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

/// Card Quote penutup motivasi
class _QuoteCard extends StatelessWidget {
  const _QuoteCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3D6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFFDE68A),
          width: 1.2,
        ),
      ),
      child: const Row(
        children: [
          Icon(
            Icons.format_quote_rounded,
            color: Color(0xFFD97706),
            size: 28,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Kesehatan tulang adalah fondasi mobilitas hidup. Rawat dan jaga kepadatan tulang Anda mulai hari ini.',
              style: TextStyle(
                fontSize: 13,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w500,
                height: 1.4,
                color: Color(0xFF78350F),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
