import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'article_model.dart';

/// Halaman detail artikel yang memenuhi seluruh layar ponsel Android (responsif)
/// dan mereplikasi desain visual dari screenshot referensi secara presisi.
class ArticleDetailPage extends StatelessWidget {
  final ArticleModel article;

  const ArticleDetailPage({
    super.key,
    required this.article,
  });

  Future<void> _launchExternalUrl(String url) async {
    final uri = Uri.parse(url);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      // Abaikan error jika url tidak bisa dibuka
    }
  }

  @override
  Widget build(BuildContext context) {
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
            color: Color(0xFF1E3A8A),
            size: 20,
          ),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          article.appBarTitle,
          style: const TextStyle(
            fontSize: 18.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E3A8A),
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Gambar Utama / Hero Banner (Thumbnail Besar)
              _buildHeroBanner(context),
              const SizedBox(height: 18),

              // 2. Judul Artikel
              Text(
                article.title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E293B),
                  height: 1.35,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 10),

              // 3. Sumber & Tanggal
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF9E5),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFDE68A), width: 1),
                    ),
                    child: Text(
                      article.source,
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFB45309),
                      ),
                    ),
                  ),
                  if (article.date.isNotEmpty)
                    Text(
                      article.date,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF94A3B8),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),

              // 4. Isi Artikel Lengkap (Menggunakan field content)
              _buildArticleContent(context),
              const SizedBox(height: 24),

              // 5. Tautan Sumber Eksternal di Bagian Bawah jika ada URL
              if (article.url.isNotEmpty) ...[
                _buildExternalSourceFooter(context),
                const SizedBox(height: 24),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Menampilkan konten artikel lengkap (mengutamakan parser teks artikel)
  Widget _buildArticleContent(BuildContext context) {
    // Jika artikel memiliki bab khusus kaya bawaan (seperti diagnosis box atau konsultasi dokter)
    final hasSpecialSections = article.sections.length > 1 &&
        article.sections.any((s) =>
            s.infoCards.isNotEmpty ||
            s.doctorConsultation != null ||
            s.diagnosisBox != null);

    if (hasSpecialSections) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: article.sections
            .map((section) => _buildSection(context, section))
            .toList(),
      );
    }

    // Artikel dari admin atau standar: parsing teks artikel baris-per-baris
    final contentText = article.content.trim();
    if (contentText.isEmpty) {
      return const SizedBox.shrink();
    }

    return _buildParsedContent(context, contentText);
  }

  /// Banner gambar utama yang responsif terhadap lebar layar perangkat (Thumbnail besar)
  Widget _buildHeroBanner(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: _buildThumbnailImage(),
        ),
      ),
    );
  }

  Widget _buildThumbnailImage() {
    // Gunakan articleImage (gambar detail), bukan thumbnail OpenGraph
    final hero = ArticleModel.sanitizeAssetPath(article.articleImage);
    if (hero.startsWith('data:image')) {
      try {
        final base64Data = hero.split(',').last;
        return Image.memory(
          base64Decode(base64Data),
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildHeroPlaceholder(),
        );
      } catch (_) {}
    }
    if (hero.startsWith('http://') || hero.startsWith('https://')) {
      return Image.network(
        hero,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildHeroPlaceholder(),
      );
    }
    if (hero.isNotEmpty) {
      return Image.asset(
        hero,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _buildHeroPlaceholder(),
      );
    }
    return _buildHeroPlaceholder();
  }

  Widget _buildHeroPlaceholder() {
    return Container(
      color: const Color(0xFFFFFBEB),
      child: const Center(
        child: Icon(
          Icons.image_outlined,
          size: 48,
          color: Color(0xFFE5A124),
        ),
      ),
    );
  }

  /// Menampilkan satu bab / section bernomor dengan garis kuning aksen
  Widget _buildSection(BuildContext context, ArticleSection section) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Baris Judul dengan Garis Kuning Aksen
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 4.5,
                height: 19,
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B), // Kuning aksen
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${section.number}.  ${section.title}',
                  style: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1E293B),
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Paragraf-paragraf penjelasan, subjudul, dan daftar bernomor
          ...section.paragraphs.map((p) => _buildParagraphOrItem(context, p)),

          // Kartu Informasi Tambahan (Faktor Risiko, Alert Gejala, dll)
          ...section.infoCards.map((card) => _buildInfoCard(context, card)),

          // Bagian Konsultasi Dokter (Seksi 5)
          if (section.doctorConsultation != null)
            _buildDoctorConsultationBox(context, section.doctorConsultation!),

          // Bagian Diagnosis & Tabel T-score (Seksi 6)
          if (section.diagnosisBox != null)
            _buildDiagnosisBox(context, section.diagnosisBox!),
        ],
      ),
    );
  }

  /// Merender keseluruhan teks artikel yang diparsing baris-per-baris
  Widget _buildParsedContent(BuildContext context, String rawContent) {
    final normalized =
        rawContent.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final rawLines = normalized.split('\n');

    final List<Widget> widgets = [];
    bool previousWasBlank = false;

    for (int i = 0; i < rawLines.length; i++) {
      final line = rawLines[i].trim();

      // Rule: Baris kosong → menjadi jarak antar paragraf
      if (line.isEmpty) {
        if (!previousWasBlank && widgets.isNotEmpty) {
          widgets.add(const SizedBox(height: 12));
          previousWasBlank = true;
        }
        continue;
      }

      previousWasBlank = false;
      widgets.add(_buildParsedLine(context, line));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  /// Parser baris teks artikel sesuai aturan visual Osteo:
  /// - Baris diawali #   → Judul utama dengan garis vertikal kuning di kiri, font lebih besar & bold
  /// - Baris diawali ##  → Subjudul bold tanpa garis kuning
  /// - Baris diawali -   → Bullet list item
  /// - Baris diawali 1., 2., dll → Numbered list item
  /// - Baris lainnya     → Paragraf biasa
  Widget _buildParsedLine(BuildContext context, String line) {
    // 1. Subjudul (diawali "##")
    if (line.startsWith('##')) {
      final subtitle = line.replaceFirst(RegExp(r'^##+\s*'), '').trim();
      return Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 4),
        child: _buildRichText(
          subtitle,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
            letterSpacing: -0.1,
          ),
        ),
      );
    }

    // 2. Judul Utama (diawali "#")
    if (line.startsWith('#')) {
      final mainTitle = line.replaceFirst(RegExp(r'^#\s*'), '').trim();
      return Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 4.5,
              height: 20,
              decoration: BoxDecoration(
                color: const Color(0xFFF59E0B), // Garis vertikal kuning
                borderRadius: BorderRadius.circular(2.5),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildRichText(
                mainTitle,
                style: const TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1E293B),
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // 3. Bullet list item (diawali "-", "•", atau "*")
    if (line.startsWith('-') ||
        line.startsWith('•') ||
        (line.startsWith('*') && !line.startsWith('**'))) {
      final bulletText = line.replaceFirst(RegExp(r'^[-•*]\s*'), '').trim();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 6.5, right: 10, left: 4),
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: Color(0xFFF59E0B), // Bullet point kuning amber
                shape: BoxShape.circle,
              ),
            ),
            Expanded(
              child: _buildRichText(
                bulletText,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  fontWeight: FontWeight.w500,
                  color: Color(0xFF334155),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // 4. Numbered list item (diawali "1.", "2.", dst)
    final numberMatch = RegExp(r'^(\d+)\.\s*(.*)$').firstMatch(line);
    if (numberMatch != null) {
      final numStr = numberMatch.group(1)!;
      final itemText = numberMatch.group(2)!.trim();
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3.5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 22,
              height: 22,
              margin: const EdgeInsets.only(right: 10, top: 1),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Center(
                child: Text(
                  numStr,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFFD97706),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _buildRichText(
                itemText,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  height: 1.5,
                  color: Color(0xFF334155),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // 5. Paragraf teks biasa
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: _buildRichText(
        line,
        style: const TextStyle(
          fontSize: 13.5,
          height: 1.6,
          color: Color(0xFF334155),
        ),
      ),
    );
  }

  /// Helper untuk merender teks dengan dukungan inline bold (**teks**) jika ada
  Widget _buildRichText(String text, {required TextStyle style}) {
    if (!text.contains('**')) {
      return Text(text, style: style);
    }
    final spans = <InlineSpan>[];
    final parts = text.split('**');
    for (int i = 0; i < parts.length; i++) {
      if (parts[i].isEmpty) continue;
      if (i % 2 == 1) {
        spans.add(TextSpan(
          text: parts[i],
          style: style.copyWith(fontWeight: FontWeight.bold),
        ));
      } else {
        spans.add(TextSpan(text: parts[i], style: style));
      }
    }
    return Text.rich(TextSpan(children: spans));
  }

  /// Merender paragraf atau subjudul/item daftar dari section
  Widget _buildParagraphOrItem(BuildContext context, String p) {
    return _buildParsedLine(context, p);
  }

  /// Kartu info berlatar kuning/krim atau alert bahaya dengan bullet list
  Widget _buildInfoCard(BuildContext context, ArticleInfoCard card) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8, bottom: 8),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: card.isAlert ? const Color(0xFFFFFBEB) : const Color(0xFFFFFDF5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFFDE68A).withValues(alpha: 0.9),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Kartu dengan Ikon & Judul
          if (card.icon != null || card.title != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (card.icon != null) ...[
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: card.iconBgColor ?? const Color(0xFFFEF3C7),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(
                        card.icon,
                        size: 19,
                        color: card.iconColor ?? const Color(0xFFD97706),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                if (card.title != null)
                  Expanded(
                    child: Text(
                      card.title!,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E293B),
                        letterSpacing: -0.1,
                      ),
                    ),
                  ),
              ],
            ),

          // Deskripsi singkat di dalam kartu
          if (card.description != null) ...[
            const SizedBox(height: 8),
            Text(
              card.description!,
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                color: Color(0xFF1E293B),
              ),
            ),
          ],

          if (card.bulletPoints.isNotEmpty) const SizedBox(height: 10),

          // Jika kartu adalah Alert Gejala (tampilan khas screenshot dengan ikon segitiga kuning)
          if (card.isAlert && card.title == null && card.icon == Icons.warning_amber_rounded)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFEF3C7),
                    shape: BoxShape.circle,
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.warning_amber_rounded,
                      size: 28,
                      color: Color(0xFFF59E0B),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: card.bulletPoints
                        .map(
                          (bp) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 6, right: 8),
                                  child: Icon(
                                    Icons.circle,
                                    size: 5,
                                    color: Color(0xFFF59E0B),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    bp,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      height: 1.35,
                                      color: Color(0xFF1E293B),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            )
          else
            // Bullet points reguler dengan dot kuning
            ...card.bulletPoints.map(
              (point) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 3.5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 6, right: 8),
                      child: Icon(
                        Icons.circle,
                        size: 5.5,
                        color: Color(0xFFF59E0B),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        point,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: Color(0xFF1E293B),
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

  /// Kotak Konsultasi Dokter dengan Ikon Stetoskop (Seksi 5)
  Widget _buildDoctorConsultationBox(
    BuildContext context,
    ArticleDoctorConsultation doc,
  ) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFFDE68A).withValues(alpha: 0.8),
          width: 1.2,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Ikon Stetoskop Medis
          CustomPaint(
            size: const Size(36, 42),
            painter: const _StethoscopePainter(color: Color(0xFF1E3A8A)),
          ),
          const SizedBox(width: 14),

          // Teks penjelasan dengan teks sumber berwarna kuning aksen yang dapat diklik
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: Color(0xFF1E293B),
                ),
                children: [
                  TextSpan(
                    text: doc.text.replaceAll(
                      'Chat Bersama Dokter atau booking dokter di aplikasi ${doc.highlightedSource}.',
                      '',
                    ),
                  ),
                  const TextSpan(text: 'Bila keluhan ringan mengarah pada osteoporosis, jangan tunda berkonsultasi ke dokter melalui '),
                  TextSpan(
                    text: 'Chat Bersama Dokter',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFD97706),
                    ),
                  ),
                  const TextSpan(text: ' atau '),
                  TextSpan(
                    text: 'booking',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFD97706),
                    ),
                  ),
                  const TextSpan(text: ' dokter di aplikasi '),
                  TextSpan(
                    text: '${doc.highlightedSource}.',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFD97706),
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

  /// Kotak Diagnosis dengan Ikon Kaca Pembesar & Dua Card (Pemeriksaan & Tabel T-score)
  Widget _buildDiagnosisBox(BuildContext context, ArticleDiagnosisBox box) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Baris Pengantar dengan Ikon Kaca Pembesar
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Icon(
                Icons.search_rounded,
                size: 26,
                color: Color(0xFF1E3A8A),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                box.introText,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: Color(0xFF1E293B),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Dua kartu: Pemeriksaan Penunjang (Kiri) dan Interpretasi T-Score (Kanan)
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 540;

            final leftCard = Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFFDE68A),
                  width: 1.1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: box.procedures
                    .map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 5, right: 6),
                              child: Icon(
                                Icons.circle,
                                size: 5,
                                color: Color(0xFFF59E0B),
                              ),
                            ),
                            Expanded(
                              child: RichText(
                                text: TextSpan(
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    height: 1.4,
                                    color: Color(0xFF1E293B),
                                  ),
                                  children: [
                                    TextSpan(
                                      text: '${item.name} ',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    TextSpan(
                                      text: item.description,
                                      style: const TextStyle(
                                        color: Color(0xFF64748B),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            );

            final rightCard = Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFFDE68A),
                  width: 1.1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Interpretasi T-score (DXA):',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...box.tScores.map(
                    (ts) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.circle,
                            size: 5,
                            color: Color(0xFFF59E0B),
                          ),
                          const SizedBox(width: 6),
                          SizedBox(
                            width: 74,
                            child: Text(
                              ts.scoreRange,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF334155),
                              ),
                            ),
                          ),
                          const Text(
                            ': ',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF64748B),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              ts.status,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: ts.status == 'Normal'
                                    ? const Color(0xFF16A34A)
                                    : (ts.status.contains('Osteopenia')
                                        ? const Color(0xFFD97706)
                                        : const Color(0xFFDC2626)),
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

            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: leftCard),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: rightCard),
                ],
              );
            } else {
              return Column(
                children: [
                  leftCard,
                  const SizedBox(height: 10),
                  rightCard,
                ],
              );
            }
          },
        ),
      ],
    );
  }

  /// Bagian Footer untuk membuka tautan sumber artikel eksternal
  Widget _buildExternalSourceFooter(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: article.sourceColor.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    article.sourceInitial,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: article.sourceColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sumber Resmi: ${article.source}',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Materi di atas dirangkum dari publikasi kesehatan resmi untuk memberikan edukasi terpercaya seputar pencegahan dan penanganan osteoporosis.',
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              color: Color(0xFF1E293B),
            ),
          ),
          if (article.url.isNotEmpty) ...[
            const SizedBox(height: 10),

            // Tautan URL Sumber Berwarna Kuning dan tetap bisa diklik
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () => _launchExternalUrl(article.url),
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.link_rounded,
                        size: 18,
                        color: Color(0xFFF59E0B),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          article.url,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFF59E0B),
                            decoration: TextDecoration.underline,
                            decorationColor: Color(0xFFF59E0B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Tombol Buka Website Eksternal berwarna kuning dan tetap bisa diklik
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => _launchExternalUrl(article.url),
                icon: const Icon(Icons.open_in_new_rounded, size: 16, color: Color(0xFF1E293B)),
                label: Text(
                  article.sourceActionLabel,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E293B),
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF59E0B),
                  foregroundColor: const Color(0xFF1E293B),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Custom painter untuk menggambar stetoskop medis yang presisi
class _StethoscopePainter extends CustomPainter {
  final Color color;
  const _StethoscopePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final strokePaint = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final w = size.width;
    final h = size.height;

    // Earpieces (ujung telinga)
    canvas.drawCircle(Offset(w * 0.22, h * 0.12), 2.2, fillPaint);
    canvas.drawCircle(Offset(w * 0.78, h * 0.12), 2.2, fillPaint);

    // Tabung binaural atas
    final path = Path();
    path.moveTo(w * 0.22, h * 0.14);
    path.cubicTo(w * 0.22, h * 0.40, w * 0.48, h * 0.43, w * 0.50, h * 0.46);
    path.moveTo(w * 0.78, h * 0.14);
    path.cubicTo(w * 0.78, h * 0.40, w * 0.52, h * 0.43, w * 0.50, h * 0.46);

    // Selang bawah berbelok ke chestpiece
    path.lineTo(w * 0.50, h * 0.64);
    path.cubicTo(w * 0.50, h * 0.94, w * 0.82, h * 0.94, w * 0.82, h * 0.72);

    canvas.drawPath(path, strokePaint);

    // Chestpiece (diafragma stetoskop)
    canvas.drawCircle(Offset(w * 0.82, h * 0.67), 4.5, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _StethoscopePainter oldDelegate) =>
      oldDelegate.color != color;
}
