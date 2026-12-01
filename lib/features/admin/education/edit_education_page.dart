import 'package:flutter/material.dart';
import '../../../models/exercise_video_model.dart';
import '../../../services/exercise_video_repository.dart';
import '../widgets/admin_bottom_navigation_bar.dart';

/// Palet warna tema Edit Video Olahraga
class _EditVideoColors {
  static const Color primaryYellow = Color(0xFFF7C948);
  static const Color softYellowBg = Color(0xFFFFFBEA);
  static const Color yellowBorder = Color(0xFFFEED9F);
  static const Color background = Colors.white;
  static const Color cardBorder = Color(0xFFEDE7DE);
  static const Color textMain = Color(0xFF332011);
  static const Color textSecondary = Color(0xFF6B635B);
  static const Color textMuted = Color(0xFF8A827A);
}

/// Halaman Edit Video Olahraga untuk POV Admin
class EditEducationPage extends StatefulWidget {
  final ExerciseVideoModel video;

  const EditEducationPage({
    super.key,
    required this.video,
  });

  @override
  State<EditEducationPage> createState() => _EditEducationPageState();
}

class _EditEducationPageState extends State<EditEducationPage> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _youtubeUrlController;
  late final TextEditingController _thumbnailUrlController;
  late final TextEditingController _durationController;
  late final TextEditingController _channelController;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final vid = widget.video;
    _titleController = TextEditingController(text: vid.title);
    _youtubeUrlController = TextEditingController(text: vid.youtubeUrl);
    _thumbnailUrlController = TextEditingController(text: vid.thumbnailUrl);
    _durationController = TextEditingController(text: vid.duration);
    _channelController = TextEditingController(text: vid.channel);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _youtubeUrlController.dispose();
    _thumbnailUrlController.dispose();
    _durationController.dispose();
    _channelController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final youtube = _youtubeUrlController.text.trim();
      var thumbnail = _thumbnailUrlController.text.trim();

      if (thumbnail.isEmpty && youtube.isNotEmpty) {
        thumbnail = ExerciseVideoModel.extractYoutubeThumbnail(youtube);
      }

      final updated = widget.video.copyWith(
        title: _titleController.text.trim(),
        youtubeUrl: youtube,
        thumbnailUrl: thumbnail,
        duration: _durationController.text.trim().isNotEmpty
            ? _durationController.text.trim()
            : widget.video.duration,
        channel: _channelController.text.trim().isNotEmpty
            ? _channelController.text.trim()
            : widget.video.channel,
      );

      await ExerciseVideoRepository().updateVideo(updated);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Perubahan video olahraga berhasil disimpan.'),
          backgroundColor: Color(0xFF16A34A),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal memperbarui video: $e'),
          backgroundColor: const Color(0xFFE11D48),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _EditVideoColors.background,
      body: Stack(
        children: [
          // Latar belakang gradasi butter yellow di kanan atas
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 240,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [
                    const Color(0xFFFDEAA8).withValues(alpha: 0.55),
                    const Color(0xFFFFF8E5).withValues(alpha: 0.25),
                    Colors.white,
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                // Header dengan tombol kembali & judul Edit Video
                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(20),
                        child: const Padding(
                          padding: EdgeInsets.all(6),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            size: 24,
                            color: _EditVideoColors.textMain,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Edit Video Olahraga',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: _EditVideoColors.textMain,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                ),

                // Form Edit Video
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 20, vertical: 12),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Judul Video
                          _buildFieldLabel('Judul Video Olahraga *'),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _titleController,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: _inputDecoration(
                              hintText: 'Judul video...',
                              prefixIcon: Icons.fitness_center_rounded,
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'Judul video wajib diisi';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),

                          // URL YouTube
                          _buildFieldLabel('URL Video YouTube *'),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _youtubeUrlController,
                            style: const TextStyle(fontSize: 13),
                            decoration: _inputDecoration(
                              hintText: 'https://youtu.be/...',
                              prefixIcon: Icons.play_circle_outline_rounded,
                            ),
                            validator: (val) {
                              if (val == null || val.trim().isEmpty) {
                                return 'URL YouTube wajib diisi';
                              }
                              if (!val.trim().contains('youtu')) {
                                return 'Masukkan URL YouTube yang valid';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),

                          // URL Thumbnail (Opsional)
                          _buildFieldLabel('URL Thumbnail (Opsional)'),
                          const SizedBox(height: 4),
                          const Text(
                            'Kosongkan untuk otomatis mengambil dari YouTube',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: _EditVideoColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _thumbnailUrlController,
                            style: const TextStyle(fontSize: 13),
                            decoration: _inputDecoration(
                              hintText: 'https://img.youtube.com/vi/...',
                              prefixIcon: Icons.image_outlined,
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Durasi & Nama Channel (Row 2 kolom)
                          Row(
                            children: [
                              // Durasi Video
                              Expanded(
                                flex: 45,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    _buildFieldLabel('Durasi *'),
                                    const SizedBox(height: 6),
                                    TextFormField(
                                      controller: _durationController,
                                      style: const TextStyle(fontSize: 13),
                                      decoration: _inputDecoration(
                                        hintText: 'Misal: 15:40',
                                        prefixIcon: Icons.access_time_rounded,
                                      ),
                                      validator: (val) {
                                        if (val == null || val.trim().isEmpty) {
                                          return 'Wajib diisi';
                                        }
                                        return null;
                                      },
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),

                              // Nama Channel
                              Expanded(
                                flex: 55,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    _buildFieldLabel('Nama Channel *'),
                                    const SizedBox(height: 6),
                                    TextFormField(
                                      controller: _channelController,
                                      style: const TextStyle(fontSize: 13),
                                      decoration: _inputDecoration(
                                        hintText: 'Nama channel...',
                                        prefixIcon: Icons.smart_display_rounded,
                                      ),
                                      validator: (val) {
                                        if (val == null || val.trim().isEmpty) {
                                          return 'Wajib diisi';
                                        }
                                        return null;
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 28),

                          // Tombol Simpan Perubahan
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              minWidth: double.infinity,
                              minHeight: 52,
                            ),
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _handleSave,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _EditVideoColors.primaryYellow,
                                foregroundColor: _EditVideoColors.textMain,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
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
                                        color: _EditVideoColors.textMain,
                                      ),
                                    )
                                  : const Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.check_circle_outline_rounded,
                                            size: 20),
                                        SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            'Simpan Perubahan Video',
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -0.2,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: const AdminBottomNavigationBar(currentIndex: 2),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: _EditVideoColors.textMain,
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
        fontSize: 13,
        color: _EditVideoColors.textMuted,
      ),
      prefixIcon: Icon(
        prefixIcon,
        color: _EditVideoColors.textSecondary,
        size: 20,
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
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
          color: _EditVideoColors.primaryYellow,
          width: 1.8,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: Color(0xFFEF4444),
          width: 1.2,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: Color(0xFFEF4444),
          width: 1.6,
        ),
      ),
    );
  }
}
