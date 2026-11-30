import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Halaman profil pasien — dibuka dokter dari chat AppBar.
/// Hanya membaca data; tidak mengubah struktur Firestore.
class PatientProfilePage extends StatelessWidget {
  final String patientId;
  final String? initialName;
  final String? initialNorm;

  const PatientProfilePage({
    super.key,
    required this.patientId,
    this.initialName,
    this.initialNorm,
  });

  // ── Warna tema Osteo ───────────────────────────────────────────────
  static const Color _background = Color(0xFFFFF9EF);
  static const Color _textDark   = Color(0xFF1F2937);
  static const Color _textMuted  = Color(0xFF6B7280);
  static const Color _orange     = Color(0xFFE8A317);
  static const Color _avatarBg   = Color(0xFFF59E0B);
  static const Color _iconCircle = Color(0xFFFFF4CC);
  static const Color _cardBorder = Color(0xFFF1F5F9);

  // ── Hitung usia dari string tanggal ───────────────────────────────
  String _calculateAge(String birthDateStr) {
    if (birthDateStr.isEmpty) return '-';
    DateTime? dob = DateTime.tryParse(birthDateStr);
    if (dob == null) {
      const months = [
        'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
        'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
      ];
      final parts = birthDateStr.trim().split(' ');
      if (parts.length == 3) {
        final day   = int.tryParse(parts[0]);
        final month = months.indexWhere(
              (m) => m.toLowerCase() == parts[1].toLowerCase()) + 1;
        final year  = int.tryParse(parts[2]);
        if (day != null && month > 0 && year != null) {
          dob = DateTime(year, month, day);
        }
      }
    }
    if (dob == null) return '-';
    final now = DateTime.now();
    int age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return '$age tahun';
  }

  // ── Widget avatar ─────────────────────────────────────────────────
  Widget _buildLetterAvatar(String initial) {
    return Container(
      width: 90,
      height: 90,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: _avatarBg,
      ),
      child: Center(
        child: Text(
          initial,
          style: const TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(String photoUrl, String name) {
    final initial =
        name.isNotEmpty && name != '-' ? name.trim()[0].toUpperCase() : '?';
    if (photoUrl.startsWith('http://') || photoUrl.startsWith('https://')) {
      return ClipOval(
        child: Image.network(
          photoUrl,
          width: 90,
          height: 90,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildLetterAvatar(initial),
        ),
      );
    }
    return _buildLetterAvatar(initial);
  }

  // ── Baris info ────────────────────────────────────────────────────
  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: _iconCircle,
            ),
            child: Icon(icon, size: 18, color: _orange),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    color: _textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value.isEmpty ? '-' : value,
                  style: const TextStyle(
                    fontSize: 14,
                    color: _textDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    print('PATIENT ID = $patientId');
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded,
              color: Color(0xFF1E293B), size: 24),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Profil Pasien',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(patientId)
            .snapshots(),
        builder: (context, snapshot) {
          // ── DEBUG SEMENTARA ──────────────────────────────────────
          print("===== PATIENT PROFILE =====");
          print("patientId = $patientId");
          print("connectionState = ${snapshot.connectionState}");
          print("hasData = ${snapshot.hasData}");
          print("exists = ${snapshot.data?.exists}");
          print("hasError = ${snapshot.hasError}");
          print("error = ${snapshot.error}");
          print("data = ${snapshot.data?.data()}");
          // ─────────────────────────────────────────────────────────

          // ── Loading ──────────────────────────────────────────────
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _orange),
            );
          }

          // ── Tidak ada data ───────────────────────────────────────
          if (!snapshot.hasData || !(snapshot.data?.exists ?? false)) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.person_off_rounded,
                      size: 56, color: _textMuted.withOpacity(0.5)),
                  const SizedBox(height: 12),
                  const Text(
                    'Data tidak ditemukan',
                    style: TextStyle(color: _textMuted, fontSize: 14),
                  ),
                ],
              ),
            );
          }

          final data = snapshot.data!.data() ?? {};

          // ── Ekstrak field ────────────────────────────────────────
          final name     = data['name']?.toString() ?? '-';
          final norm     = data['norm']?.toString() ?? '-';
          final gender   = data['gender']?.toString() ?? '-';
          final phone    = data['phone']?.toString() ?? '-';
          final birthDateStr =
              (data['birth_date'] ?? data['birthDate'])?.toString() ?? '';
          final weight   = data['weight'];
          final height   = data['height'];
          final photoUrl =
              (data['photoUrl'] ?? data['imageUrl'] ?? data['avatarUrl'])
                      ?.toString() ??
                  '';

          final weightStr = weight != null
              ? '${(weight as num).toStringAsFixed(0)} kg'
              : '-';
          final heightStr = height != null
              ? '${(height as num).toStringAsFixed(0)} cm'
              : '-';
          final ageStr       = _calculateAge(birthDateStr);
          final birthDisplay = birthDateStr.isNotEmpty ? birthDateStr : '-';

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // ── Avatar ──────────────────────────────────────────
                _buildAvatar(photoUrl, name),
                const SizedBox(height: 14),

                // ── Nama ────────────────────────────────────────────
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _textDark,
                  ),
                ),
                const SizedBox(height: 6),

                // ── Badge No RM ─────────────────────────────────────
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: _iconCircle,
                    borderRadius: BorderRadius.circular(20),
                    border:
                        Border.all(color: _orange.withOpacity(0.4), width: 1),
                  ),
                  child: Text(
                    'No RM: $norm',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _orange,
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ── Card Informasi ──────────────────────────────────
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 18, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _cardBorder, width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      _buildInfoRow(
                        Icons.wc_rounded,
                        'Jenis Kelamin',
                        gender,
                      ),
                      Divider(color: _cardBorder, height: 1),
                      _buildInfoRow(
                        Icons.cake_rounded,
                        'Usia',
                        ageStr,
                      ),
                      Divider(color: _cardBorder, height: 1),
                      _buildInfoRow(
                        Icons.calendar_today_rounded,
                        'Tanggal Lahir',
                        birthDisplay,
                      ),
                      Divider(color: _cardBorder, height: 1),
                      _buildInfoRow(
                        Icons.phone_rounded,
                        'Nomor HP',
                        phone,
                      ),
                      Divider(color: _cardBorder, height: 1),
                      _buildInfoRow(
                        Icons.monitor_weight_rounded,
                        'Berat Badan',
                        weightStr,
                      ),
                      Divider(color: _cardBorder, height: 1),
                      _buildInfoRow(
                        Icons.height_rounded,
                        'Tinggi Badan',
                        heightStr,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}
