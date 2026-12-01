import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../models/exercise_video_model.dart';
import '../../../services/exercise_video_repository.dart';
import '../widgets/admin_bottom_navigation_bar.dart';
import 'add_education_page.dart';
import 'edit_education_page.dart';

/// Palet warna tema Admin Kelola Video Olahraga: Modern, Clean, & Premium
class _AdminVideoColors {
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

  static const Color youtubeRed = Color(0xFFDC2626);
  static const Color editIcon = Color(0xFF1E293B);
  static const Color deleteIcon = Color(0xFFEF4444);
}

/// Halaman Kelola Video Olahraga untuk POV Admin
class AdminEducationPage extends StatefulWidget {
  const AdminEducationPage({super.key});

  @override
  State<AdminEducationPage> createState() => _AdminEducationPageState();
}

class _AdminEducationPageState extends State<AdminEducationPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    ExerciseVideoRepository().ensureListener();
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

  Future<void> _openYoutubeUrl(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return;
    try {
      final uri = Uri.parse(trimmed);
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tidak dapat membuka tautan YouTube.'),
          backgroundColor: Color(0xFFDC2626),
        ),
      );
    }
  }

  Future<void> _confirmDeleteVideo(
    BuildContext context,
    ExerciseVideoModel video,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
        ),
        title: const Text(
          'Hapus Video Olahraga?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: _AdminVideoColors.textMain,
          ),
        ),
        content: Text(
          'Apakah Anda yakin ingin menghapus "${video.title}"? Video ini tidak akan lagi tampil di halaman edukasi pasien.',
          style: const TextStyle(
            fontSize: 13.5,
            color: _AdminVideoColors.textSecondary,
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
                color: _AdminVideoColors.textSecondary,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _AdminVideoColors.deleteIcon,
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
      await ExerciseVideoRepository().deleteVideo(video.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Video "${video.title}" berhasil dihapus.'),
            backgroundColor: _AdminVideoColors.deleteIcon,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final repo = ExerciseVideoRepository();

    return Scaffold(
      backgroundColor: _AdminVideoColors.background,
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
                                color: _AdminVideoColors.primaryYellow,
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Kelola Video Olahraga',
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: _AdminVideoColors.textMain,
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
                                  color: _AdminVideoColors.cardBorder,
                                  width: 1.2,
                                ),
                              ),
                              child: Text(
                                '${repo.totalCount} Video',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: _AdminVideoColors.textSecondary,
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
                    'Kelola video tutorial latihan pencegahan & penguatan tulang',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: _AdminVideoColors.textSecondary,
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
                        color: _AdminVideoColors.cardBorder,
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
                          color: _AdminVideoColors.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: _AdminVideoColors.textMain,
                              fontWeight: FontWeight.w500,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Cari judul video atau nama channel...',
                              hintStyle: TextStyle(
                                fontSize: 13,
                                color: _AdminVideoColors.textMuted,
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
                              color: _AdminVideoColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Tombol Tambah Video (Butter Yellow Pill)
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
                            builder: (_) => const AddEducationPage(),
                          ),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _AdminVideoColors.primaryYellow,
                        foregroundColor: _AdminVideoColors.textMain,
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
                              'Tambah Video Baru',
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

            // Daftar Card Video Gaya YouTube
            Expanded(
              child: AnimatedBuilder(
                animation: repo,
                builder: (context, _) {
                  final allVideos = repo.allVideos;
                  final filtered = _searchQuery.isEmpty
                      ? allVideos
                      : allVideos.where((v) {
                          return v.title.toLowerCase().contains(_searchQuery) ||
                              v.channel.toLowerCase().contains(_searchQuery);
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
                                  Icons.video_library_outlined,
                                  size: 36,
                                  color: _AdminVideoColors.textMuted,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              'Tidak ada video olahraga ditemukan',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: _AdminVideoColors.textMain,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Coba kata kunci lain atau tambahkan video baru',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 12,
                                color: _AdminVideoColors.textSecondary,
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
                      final video = filtered[index];
                      return _buildYoutubeVideoCard(context, video);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: const AdminBottomNavigationBar(currentIndex: 2),
    );
  }

  // ===========================================================================
  // MODERN YOUTUBE-STYLE VIDEO CARD: Thumbnail, Judul, Channel, Durasi, Aksi
  // ===========================================================================
  Widget _buildYoutubeVideoCard(
    BuildContext context,
    ExerciseVideoModel video,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: _AdminVideoColors.cardBorder,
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
          onTap: () => _openYoutubeUrl(video.youtubeUrl),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Thumbnail YouTube dengan Durasi Overlay & Tombol Play
                Stack(
                  alignment: Alignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: SizedBox(
                        width: 104,
                        height: 72,
                        child: video.thumbnailUrl.isNotEmpty
                            ? Image.network(
                                video.thumbnailUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    _buildFallbackThumbnail(),
                              )
                            : _buildFallbackThumbnail(),
                      ),
                    ),

                    // Play Icon Overlay di Tengah
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withValues(alpha: 0.55),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.play_arrow_rounded,
                          size: 20,
                          color: Colors.white,
                        ),
                      ),
                    ),

                    // Badge Durasi di Sudut Kanan Bawah
                    Positioned(
                      bottom: 5,
                      right: 5,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          video.duration,
                          style: const TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(width: 14),

                // 2. Info Video: Judul & Channel
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        video.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: _AdminVideoColors.textMain,
                          letterSpacing: -0.2,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 6),

                      // Nama Channel YouTube
                      Row(
                        children: [
                          const Icon(
                            Icons.smart_display_rounded,
                            size: 14,
                            color: _AdminVideoColors.youtubeRed,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              video.channel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _AdminVideoColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Tag Kategori
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Durasi: ${video.duration}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _AdminVideoColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),

                // 3. Tombol Edit & Hapus
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: _AdminVideoColors.editIcon,
                      ),
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => EditEducationPage(video: video),
                          ),
                        );
                      },
                      tooltip: 'Edit Video',
                      constraints: const BoxConstraints(),
                      padding: const EdgeInsets.all(6),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: _AdminVideoColors.deleteIcon,
                      ),
                      onPressed: () => _confirmDeleteVideo(context, video),
                      tooltip: 'Hapus Video',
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

  Widget _buildFallbackThumbnail() {
    return Container(
      color: const Color(0xFFFEF3C7),
      child: const Center(
        child: Icon(
          Icons.play_circle_fill_rounded,
          size: 32,
          color: Color(0xFFD97706),
        ),
      ),
    );
  }
}
