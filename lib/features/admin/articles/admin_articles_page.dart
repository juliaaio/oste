import 'dart:convert';
import 'package:flutter/material.dart';
import '../../../services/article_repository.dart';
import '../../education/articles/article_model.dart';
import '../widgets/admin_bottom_navigation_bar.dart';
import 'add_article_page.dart';
import 'admin_article_detail_page.dart';
import 'edit_article_page.dart';

/// Palet warna tema Admin Kelola Artikel Osteo: Modern, Clean, & Premium
class _AdminArticleColors {
  static const Color primaryYellow = Color(0xFFF7C948);
  static const Color softButterYellow = Color(0xFFFFF9E5);
  static const Color yellowCardBg = Color(0xFFFFF7D6);
  static const Color yellowBorder = Color(0xFFFDE68A);
  static const Color amberDark = Color(0xFFD97706);

  static const Color background = Color(0xFFFAF9F5);
  static const Color cardSurface = Colors.white;
  static const Color cardBorder = Color(0xFFF1F5F9);
  static const Color searchBorder = Color(0xFFE2E8F0);

  static const Color textMain = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textMuted = Color(0xFF94A3B8);

  static const Color badgeGreen = Color(0xFF16A34A);
  static const Color badgeGreenBg = Color(0xFFDCFCE7);
  static const Color badgeDraft = Color(0xFFD97706);
  static const Color badgeDraftBg = Color(0xFFFEF3C7);

  static const Color editIcon = Color(0xFF1E293B);
  static const Color deleteIcon = Color(0xFFEF4444);
}

/// Halaman Kelola Artikel untuk POV Admin
class AdminArticlesPage extends StatefulWidget {
  const AdminArticlesPage({super.key});

  @override
  State<AdminArticlesPage> createState() => _AdminArticlesPageState();
}

class _AdminArticlesPageState extends State<AdminArticlesPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmDeleteArticle(
    BuildContext context,
    ArticleModel article,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        title: const Text(
          'Hapus Artikel?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: _AdminArticleColors.textMain,
          ),
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus artikel "${article.title}"? Tindakan ini akan menghapusnya dari tampilan pasien.',
          style: const TextStyle(
            fontSize: 13.5,
            color: _AdminArticleColors.textSecondary,
            height: 1.45,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: _AdminArticleColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _AdminArticleColors.deleteIcon,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Hapus',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await ArticleRepository().deleteArticle(article.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Artikel "${article.title}" berhasil dihapus.'),
            backgroundColor: _AdminArticleColors.deleteIcon,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ArticleRepository();

    return Scaffold(
      backgroundColor: _AdminArticleColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header & Search Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Row Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Container(
                              width: 4,
                              height: 20,
                              decoration: BoxDecoration(
                                color: _AdminArticleColors.primaryYellow,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Kelola Artikel',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: _AdminArticleColors.textMain,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        flex: 0,
                        child: AnimatedBuilder(
                          animation: repo,
                          builder: (context, _) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: _AdminArticleColors.cardBorder,
                                  width: 1.2,
                                ),
                              ),
                              child: Text(
                                '${repo.totalCount} Artikel',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: _AdminArticleColors.textSecondary,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Publikasikan dan kurasi artikel medis kesehatan tulang',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: _AdminArticleColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Search Bar Input
                  Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _AdminArticleColors.cardBorder,
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF1E293B).withValues(alpha: 0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: _AdminArticleColors.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: _AdminArticleColors.textMain,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Cari judul, topik, atau sumber artikel...',
                              hintStyle: TextStyle(
                                fontSize: 13,
                                color: _AdminArticleColors.textMuted,
                              ),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                        if (_searchQuery.isNotEmpty)
                          GestureDetector(
                            onTap: () => _searchController.clear(),
                            child: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: _AdminArticleColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Tombol Tambah Artikel (Butter Yellow Pill)
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: double.infinity,
                      minHeight: 46,
                    ),
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AddArticlePage(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _AdminArticleColors.primaryYellow,
                        foregroundColor: _AdminArticleColors.textMain,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_rounded, size: 20),
                          SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Tambah Artikel Baru',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),

            // Daftar Card Artikel Horizontal
            Expanded(
              child: AnimatedBuilder(
                animation: repo,
                builder: (context, _) {
                  final allArticles = repo.allArticles;
                  final filtered = _searchQuery.isEmpty
                      ? allArticles
                      : allArticles.where((a) {
                          return a.title.toLowerCase().contains(_searchQuery) ||
                              a.category.toLowerCase().contains(_searchQuery) ||
                              a.source.toLowerCase().contains(_searchQuery) ||
                              a.shortDescription.toLowerCase().contains(_searchQuery);
                        }).toList();

                  if (filtered.isEmpty) {
                    return Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 16,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 68,
                              height: 68,
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.article_outlined,
                                  size: 36,
                                  color: _AdminArticleColors.textMuted,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Tidak ada artikel ditemukan',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: _AdminArticleColors.textMain,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Coba kata kunci lain atau tambahkan artikel baru',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: _AdminArticleColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }

                  return ListView.builder(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return _buildArticleCardHorizontal(context, item);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AdminBottomNavigationBar(currentIndex: 3),
    );
  }

  // ===========================================================================
  // CARD ARTIKEL HORIZONTAL MODERN: Thumbnail, Judul, Deskripsi Singkat, Aksi
  // ===========================================================================
  Widget _buildArticleCardHorizontal(BuildContext context, ArticleModel item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _AdminArticleColors.cardBorder,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1E293B).withValues(alpha: 0.035),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AdminArticleDetailPage(article: item),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Thumbnail Artikel Modern
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 76,
                    height: 76,
                    child: _buildThumbnailImage(item),
                  ),
                ),
                const SizedBox(width: 14),

                // 2. Konten Artikel: Judul & Deskripsi Singkat
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Judul Artikel
                      Text(
                        item.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: _AdminArticleColors.textMain,
                          letterSpacing: -0.2,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 5),

                      // Deskripsi Singkat
                      Text(
                        item.shortDescription,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w400,
                          color: _AdminArticleColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Status Badge & Sumber
                      Row(
                        children: [
                          Flexible(
                            flex: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: item.isPublished
                                    ? _AdminArticleColors.badgeGreenBg
                                    : _AdminArticleColors.badgeDraftBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                item.isPublished ? 'Dipublikasikan' : 'Draft',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: item.isPublished
                                      ? _AdminArticleColors.badgeGreen
                                      : _AdminArticleColors.badgeDraft,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              item.source.isNotEmpty ? item.source : 'Osteo',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: _AdminArticleColors.amberDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // 3. Tombol Edit & Hapus
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: _AdminArticleColors.editIcon,
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => EditArticlePage(article: item),
                          ),
                        );
                      },
                      tooltip: 'Edit Artikel',
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(6),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: _AdminArticleColors.deleteIcon,
                      ),
                      onPressed: () => _confirmDeleteArticle(context, item),
                      tooltip: 'Hapus Artikel',
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(6),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildThumbnailImage(ArticleModel item) {
    final thumb = ArticleModel.sanitizeAssetPath(item.thumbnailUrl);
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
        errorBuilder: (_, __, ___) => _buildFallbackThumbnail(),
      );
    } else {
      final rawAsset = item.imageAsset.isNotEmpty ? item.imageAsset : thumb;
      final assetPath = ArticleModel.sanitizeAssetPath(rawAsset);
      if (assetPath.isNotEmpty && !assetPath.startsWith('http')) {
        return Image.asset(
          assetPath,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildFallbackThumbnail(),
        );
      } else {
        return _buildFallbackThumbnail();
      }
    }
  }

  Widget _buildFallbackThumbnail() {
    return Container(
      color: const Color(0xFFFFFBEB),
      child: const Center(
        child: Icon(
          Icons.article_rounded,
          size: 28,
          color: Color(0xFFD97706),
        ),
      ),
    );
  }
}
