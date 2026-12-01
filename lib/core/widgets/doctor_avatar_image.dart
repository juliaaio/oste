import 'package:flutter/material.dart';
import 'package:oste/services/doctor_repository.dart';

/// Widget avatar foto dokter yang konsisten untuk URL jaringan (Cloudinary/HTTPS),
/// aset lokal, maupun fallback default, serta otomatis tersinkronisasi dengan
/// [DoctorRepository] berdasarkan [doctorId] (UID/ID dokter).
class DoctorAvatarImage extends StatelessWidget {
  final String imageUrl;
  final String? doctorId;
  final double? width;
  final double? height;
  final BoxFit fit;

  static const String fallbackAsset = 'assets/images/doctors/dr1.jpg';

  const DoctorAvatarImage({
    super.key,
    required this.imageUrl,
    this.doctorId,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  Widget _buildFallback() {
    return Image.asset(
      fallbackAsset,
      width: width,
      height: height,
      fit: fit,
    );
  }

  Widget _buildForUrl(String rawUrl) {
    final url = rawUrl.trim();
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return Image.network(
        url,
        key: ValueKey(url),
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => _buildFallback(),
      );
    }
    if (url.isNotEmpty && url.startsWith('assets/')) {
      return Image.asset(
        url,
        key: ValueKey(url),
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => _buildFallback(),
      );
    }
    return _buildFallback();
  }

  @override
  Widget build(BuildContext context) {
    final targetId = doctorId?.trim() ?? '';
    if (targetId.isEmpty) {
      return _buildForUrl(imageUrl);
    }

    DoctorRepository().ensureListener();
    return ListenableBuilder(
      listenable: DoctorRepository(),
      builder: (context, _) {
        final liveDoctor = DoctorRepository().getDoctorById(targetId);
        final resolvedUrl = (liveDoctor != null &&
                liveDoctor.imageUrl.trim().isNotEmpty)
            ? liveDoctor.imageUrl.trim()
            : imageUrl;
        return _buildForUrl(resolvedUrl);
      },
    );
  }
}
