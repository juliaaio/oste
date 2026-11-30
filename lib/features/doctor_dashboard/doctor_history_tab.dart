import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:oste/features/consultation/consultation_summary_page.dart';
import 'package:oste/features/doctor_dashboard/widgets/doctor_decorations.dart';
import 'package:oste/features/history/models/history_model.dart';
import 'package:oste/features/screening/hasil_page.dart';
import 'package:oste/models/consultation_history_model.dart';
import 'package:oste/services/chat_service.dart';
import 'package:oste/services/consultation_history_service.dart';
import 'package:oste/services/history_service.dart';
import 'package:oste/services/user_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:oste/services/doctor_repository.dart';
/// Tab Riwayat untuk Dokter
class DoctorHistoryTab extends StatefulWidget {
  const DoctorHistoryTab({super.key});

  @override
  State<DoctorHistoryTab> createState() => _DoctorHistoryTabState();
}

class _DoctorHistoryTabState extends State<DoctorHistoryTab> {
  int _selectedTabIndex = 0; // 0 = Skrining Pasien, 1 = Riwayat Konsultasi
  final Map<String, String> _patientNamesCache = {};
  final Map<String, String> _patientNormCache = {};
  final Set<String> _fetchingPatientIds = {};
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  Stream<QuerySnapshot<Map<String, dynamic>>>? _screeningStream;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _consultationStream;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _legacyConsultationStream;

  @override
  void initState() {
    super.initState();
    _initStreams();
    _populateInitialNames();
  }

  void _initStreams() {
    try {
      _screeningStream = FirebaseFirestore.instance
          .collectionGroup('riwayat_skrining')
          .snapshots();
    } catch (e) {
      _screeningStream = null;
    }

    try {
      _consultationStream = FirebaseFirestore.instance
          .collection('consultations')
          .snapshots();
    } catch (e) {
      _consultationStream = null;
    }

    try {
      _legacyConsultationStream = FirebaseFirestore.instance
          .collectionGroup('riwayat_konsultasi')
          .snapshots();
    } catch (e) {
      _legacyConsultationStream = null;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _populateInitialNames() {
    for (final conv in ChatService().conversations) {
      if (conv.patientId.isNotEmpty && conv.patientName.isNotEmpty) {
        _patientNamesCache[conv.patientId] = conv.patientName;
      }
    }
  }

  void _fetchAndCachePatientName(String patientId) {
    if (patientId.isEmpty ||
        (_patientNamesCache.containsKey(patientId) &&
            _patientNormCache.containsKey(patientId)) ||
        _fetchingPatientIds.contains(patientId)) {
      return;
    }
    _fetchingPatientIds.add(patientId);
    try {
      FirebaseFirestore.instance
          .collection('users')
          .doc(patientId)
          .get()
          .then((doc) {
        if (doc.exists && doc.data() != null) {
          final name = doc.data()!['name']?.toString().trim() ?? '';
          final norm = doc.data()!['norm']?.toString().trim() ?? '';
          if (mounted) {
            setState(() {
              if (name.isNotEmpty) _patientNamesCache[patientId] = name;
              if (norm.isNotEmpty) _patientNormCache[patientId] = norm;
            });
          }
        }
      }).catchError((_) {});
    } catch (_) {}
  }

  String _resolvePatientName(String? explicitName, String? patientId) {
    final trimmedExplicit = explicitName?.trim() ?? '';
    if (trimmedExplicit.isNotEmpty) {
      return trimmedExplicit;
    }
    final pid = patientId?.trim() ?? '';
    if (pid.isEmpty) return '';

    final cached = _patientNamesCache[pid]?.trim() ?? '';
    if (cached.isNotEmpty) return cached;

    for (final conv in ChatService().conversations) {
      if (conv.patientId.trim() == pid && conv.patientName.trim().isNotEmpty) {
        return conv.patientName.trim();
      }
    }
    _fetchAndCachePatientName(pid);
    return '';
  }

  String _resolvePatientNorm(String? explicitNorm, String? patientId) {
    final trimmedExplicit = explicitNorm?.trim() ?? '';
    if (trimmedExplicit.isNotEmpty) {
      return trimmedExplicit;
    }
    final pid = patientId?.trim() ?? '';
    if (pid.isEmpty) return '';

    final cached = _patientNormCache[pid]?.trim() ?? '';
    if (cached.isNotEmpty) return cached;

    _fetchAndCachePatientName(pid);
    return '';
  }

  String _resolvePatientNameForScreening(HistoryModel item) {
    return _resolvePatientName(item.patientName, item.patientId);
  }

  String _resolvePatientNormForScreening(HistoryModel item) {
    return _resolvePatientNorm(item.patientNorm, item.patientId);
  }

  String _resolvePatientNameForConsultation(dynamic c) {
    if (c is ConsultationHistory) {
      return _resolvePatientName(c.patientName, c.patientId);
    }
    return '';
  }

  String _resolvePatientNormForConsultation(dynamic c) {
    if (c is ConsultationHistory) {
      return _resolvePatientNorm(c.patientNorm, c.patientId);
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final historyService = HistoryService();
    final chatService = ChatService();

    return SafeArea(
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _screeningStream,
        builder: (context, firestoreSnapshot) {
          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: _consultationStream,
            builder: (context, consultationSnapshot) {
              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _legacyConsultationStream,
                builder: (context, legacySnapshot) {
              return AnimatedBuilder(
                animation: Listenable.merge([historyService, chatService]),
                builder: (context, _) {
                  // Sinkronkan cache nama pasien dari ChatService berdasarkan patientId
                  for (final conv in chatService.conversations) {
                    if (conv.patientId.isNotEmpty && conv.patientName.isNotEmpty) {
                      _patientNamesCache.putIfAbsent(conv.patientId, () => conv.patientName);
                    }
                  }

                  // Riwayat konsultasi dari sumber data tunggal 'consultations' (+ fallback legacy 'riwayat_konsultasi')
                  final currentUser = UserService().currentUser;
                  final currentDoctorUid = currentUser?.uid.trim() ?? '';
                  final linkedDoctorId = currentUser?.linkedDoctorId.trim() ?? '';
                  final authUid = FirebaseAuth.instance.currentUser?.uid.trim() ?? '';
                  final Set<String> currentDoctorIds = {
                    if (currentDoctorUid.isNotEmpty) currentDoctorUid,
                    if (linkedDoctorId.isNotEmpty) linkedDoctorId,
                    if (authUid.isNotEmpty) authUid,
                  };

                  // Tambahkan juga identifier dokter dari DoctorRepository jika terdaftar
                  for (final d in DoctorRepository().doctors) {
                    if ((currentDoctorUid.isNotEmpty && (d.uid == currentDoctorUid || d.id == currentDoctorUid)) ||
                        (authUid.isNotEmpty && (d.uid == authUid || d.id == authUid)) ||
                        (linkedDoctorId.isNotEmpty && (d.uid == linkedDoctorId || d.id == linkedDoctorId))) {
                      if (d.uid.isNotEmpty) currentDoctorIds.add(d.uid.trim());
                      if (d.id.isNotEmpty) currentDoctorIds.add(d.id.trim());
                    }
                  }

                  // Tambahkan doctorId dari chat conversations sebagai fallback
                  // agar doctorId tetap tersedia meskipun UserService belum selesai load
                  for (final conv in chatService.conversations) {
                    final cDoctorId = conv.doctorId.trim();
                    if (cDoctorId.isNotEmpty) {
                      // Hanya tambahkan jika doctorId conversation cocok dengan auth uid
                      // (artinya conversation ini milik dokter yang sedang login)
                      if (authUid.isNotEmpty &&
                          (conv.doctorId == authUid ||
                           conv.chatId.contains(authUid))) {
                        currentDoctorIds.add(cDoctorId);
                      }
                    }
                  }

                  final Map<String, ConsultationHistory> byId = {};

                  if (legacySnapshot.hasData &&
                      legacySnapshot.data!.docs.isNotEmpty) {
                    for (final doc in legacySnapshot.data!.docs) {
                      var item = ConsultationHistory.fromFirestore(doc);
                      if (item.patientId.isEmpty) {
                        final parentUid = doc.reference.parent.parent?.id ?? '';
                        if (parentUid.isNotEmpty) {
                          item = item.copyWith(patientId: parentUid);
                        }
                      }
                      byId[item.id] = item;
                    }
                  }
                  if (consultationSnapshot.hasData &&
                      consultationSnapshot.data!.docs.isNotEmpty) {
                    for (final doc in consultationSnapshot.data!.docs) {
                      final item = ConsultationHistory.fromFirestore(doc);
                      byId[item.id] = item;
                    }
                  }

                  // Hanya konsultasi yang selesai (status == completed) milik dokter ini
                  final List<ConsultationHistory> consultations =
                      ConsultationHistoryService.filterCompletedConsultationsForDoctor(
                    consultations: byId.values,
                    doctorIds: currentDoctorIds,
                  );

                  for (final c in consultations) {
                    if (c.patientId.isNotEmpty) {
                      if (c.patientName.trim().isNotEmpty) {
                        _patientNamesCache[c.patientId] = c.patientName.trim();
                      }
                      if (c.patientNorm.trim().isNotEmpty) {
                        _patientNormCache[c.patientId] = c.patientNorm.trim();
                      }
                      if (c.patientName.trim().isEmpty || c.patientNorm.trim().isEmpty) {
                        _fetchAndCachePatientName(c.patientId);
                      }
                    }
                  }

                  // Riwayat skrining seluruh pasien dari Firestore
                  List<HistoryModel> rawScreenings = [];
                  if (firestoreSnapshot.hasData &&
                      firestoreSnapshot.data!.docs.isNotEmpty) {
                    rawScreenings = firestoreSnapshot.data!.docs.map((doc) {
                      final data = doc.data();
                      data['id'] = doc.id;
                      final parentUid = doc.reference.parent.parent?.id ?? '';
                      final patientId =
                          (data['patientId'] ?? data['userId'] ?? parentUid).toString().trim();

                      String pName = (data['patientName'] ??
                              data['userName'] ??
                              data['namaPasien'] ??
                              '')
                          .toString()
                          .trim();
                      if (pName.isEmpty && patientId.isNotEmpty) {
                        pName = _patientNamesCache[patientId] ?? '';
                        if (pName.isEmpty) {
                          _fetchAndCachePatientName(patientId);
                        }
                      }

                      String pNorm = (data['patientNorm'] ??
                              data['norm'] ??
                              data['noRm'] ??
                              data['patient_norm'] ??
                              '')
                          .toString()
                          .trim();
                      if (pNorm.isEmpty && patientId.isNotEmpty) {
                        pNorm = _patientNormCache[patientId] ?? '';
                        if (pNorm.isEmpty) {
                          _fetchAndCachePatientName(patientId);
                        }
                      }

                      data['patientName'] = pName;
                      data['patientId'] = patientId;
                      data['patientNorm'] = pNorm;

                      return HistoryModel.fromMap(data);
                    }).toList();

                    rawScreenings.sort((a, b) => b.tanggal.compareTo(a.tanggal));
                  }

                  final List<HistoryModel> liveScreenings = rawScreenings;

                  final query = _searchQuery.trim().toLowerCase();
                  final filteredScreenings =
                      ConsultationHistoryService.filterByPatientNameSearch<HistoryModel>(
                    items: liveScreenings,
                    query: query,
                    resolvePatientName: (item) {
                      final name = _resolvePatientNameForScreening(item);
                      final norm = _resolvePatientNormForScreening(item);
                      return norm.isNotEmpty ? '$name $norm' : name;
                    },
                  );

                  final filteredConsultations =
                      ConsultationHistoryService.filterByPatientNameSearch<ConsultationHistory>(
                    items: consultations,
                    query: query,
                    resolvePatientName: (c) {
                      final name = _resolvePatientNameForConsultation(c);
                      final norm = _resolvePatientNormForConsultation(c);
                      return norm.isNotEmpty ? '$name $norm' : name;
                    },
                  );

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ── Header Riwayat Dokter ───────────────────────────────
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'Riwayat Pasien',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                                color: DoctorThemeColors.textDark,
                                letterSpacing: -0.3,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Pantau riwayat skrining dan konsultasi pasien',
                              style: TextStyle(
                                fontSize: 13,
                                color: DoctorThemeColors.textMuted,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // ── Tab Bar (Skrining Pasien vs Konsultasi) ───────────────
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _buildTabButton(
                                  title: 'Skrining Pasien',
                                  isSelected: _selectedTabIndex == 0,
                                  onTap: () => setState(() => _selectedTabIndex = 0),
                                ),
                              ),
                              Expanded(
                                child: _buildTabButton(
                                  title: 'Konsultasi',
                                  isSelected: _selectedTabIndex == 1,
                                  onTap: () => setState(() => _selectedTabIndex = 1),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 12),

                      // ── Search Field: "Cari nama pasien..." ─────────────────
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: const Color(0xFFE2E8F0),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.03),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: TextField(
                            controller: _searchController,
                            onChanged: (val) {
                              setState(() {
                                _searchQuery = val;
                              });
                            },
                            decoration: InputDecoration(
                              hintText: 'Cari nama pasien...',
                              hintStyle: const TextStyle(
                                fontSize: 13,
                                color: Color(0xFF94A3B8),
                                fontWeight: FontWeight.w400,
                              ),
                              prefixIcon: const Icon(
                                Icons.search_rounded,
                                color: Color(0xFF94A3B8),
                                size: 22,
                              ),
                              suffixIcon: _searchQuery.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                        color: Color(0xFF94A3B8),
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                        setState(() {
                                          _searchQuery = '';
                                        });
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 14),

                      // ── Daftar Riwayat Berdasarkan Tab Terpilih ─────────────
                      Expanded(
                        child: _selectedTabIndex == 0
                            ? _buildScreeningHistoryList(
                                filteredScreenings,
                                isSearching: query.isNotEmpty,
                              )
                            : _buildConsultationHistoryList(
                                filteredConsultations,
                                isSearching: query.isNotEmpty,
                              ),
                      ),
                    ],
                  );
                },
              );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildTabButton({
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
              color: isSelected
                  ? DoctorThemeColors.textDark
                  : DoctorThemeColors.textLight,
            ),
          ),
        ),
      ),
    );
  }

  /// Daftar riwayat skrining pasien
  Widget _buildScreeningHistoryList(
    List<HistoryModel> liveScreenings, {
    bool isSearching = false,
  }) {
    if (liveScreenings.isNotEmpty) {
      return ListView.separated(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        itemCount: liveScreenings.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = liveScreenings[index];
          final color = item.isPositive
              ? const Color(0xFFE11D48)
              : const Color(0xFF10B981);
          final category = item.riskCategory ?? item.status;
          final patientName = _resolvePatientNameForScreening(item);
          final patientNorm = _resolvePatientNormForScreening(item);

          return _buildScreeningCard(
            key: ValueKey('screening_${item.id}'),
            patientName: patientName,
            patientNorm: patientNorm,
            title: item.status,
            date:
                '${item.tanggal.day}/${item.tanggal.month}/${item.tanggal.year}',
            probability: '${item.probabilitas}%',
            category: category,
            categoryColor: color,
            description: item.summary ??
                'Riwayat analisis skrining risiko osteoporosis pasien.',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => HasilScreeningPage(
                    scorePercentage: item.probabilitas.toDouble(),
                    modelConfidence: item.modelConfidence,
                    prediction: item.isPositive ? 1 : 0,
                    riskTitle: item.riskCategory ??
                        (item.isPositive ? 'risiko sedang' : 'risiko rendah'),
                    riskDescription: item.summary ?? '',
                    predictionData: item.predictionData,
                    recommendations: item.recommendations,
                    screeningId: item.id,
                    autoSave: false,
                    source: 'history',
                    isReadOnly: true,
                    patientNorm: patientNorm.isNotEmpty
                        ? patientNorm
                        : (item.patientId != null
                            ? (_patientNormCache[item.patientId!] ?? '')
                            : ''),
                  ),
                ),
              );
            },
          );
        },
      );
    }

    if (isSearching) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(
              Icons.search_off,
              size: 48,
              color: Color(0xFFCBD5E1),
            ),
            SizedBox(height: 10),
            Text(
              'Tidak ada pasien ditemukan',
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Coba gunakan nama pasien yang lain.',
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      );
    }

    // Tampilkan empty state jika belum ada data riwayat skrining
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: const [
          Icon(
            Icons.assignment_outlined,
            size: 48,
            color: Color(0xFFCBD5E1),
          ),
          SizedBox(height: 10),
          Text(
            'Belum ada riwayat skrining pasien',
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 4),
          Text(
            'Hasil skrining pasien akan otomatis tercatat di sini',
            style: TextStyle(
              fontSize: 12,
              color: Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildScreeningCard({
    Key? key,
    required String patientName,
    required String patientNorm,
    required String title,
    required String date,
    required String probability,
    required String category,
    required Color categoryColor,
    required String description,
    VoidCallback? onTap,
  }) {
    return Material(
      key: key,
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFFF1F5F9),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.025),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.person_outline_rounded,
                    size: 14,
                    color: Color(0xFF64748B),
                  ),
                  const SizedBox(width: 5),
                  const Text(
                    'Nama Pasien: ',
                    style: TextStyle(
                      fontSize: 12,
                      color: DoctorThemeColors.textMuted,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      patientName.isNotEmpty ? patientName : 'Pasien',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: DoctorThemeColors.textDark,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      patientNorm.isNotEmpty ? 'No. RM: $patientNorm' : 'No. RM: -',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: DoctorThemeColors.textDark,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: categoryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      category,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: categoryColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.calendar_today_outlined,
                      size: 13, color: Color(0xFF94A3B8)),
                  const SizedBox(width: 4),
                  Text(
                    date,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF94A3B8),
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Icon(Icons.analytics_outlined,
                      size: 13, color: Color(0xFFF59E0B)),
                  const SizedBox(width: 4),
                  Text(
                    'Probabilitas: $probability',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF475569),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                description,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: DoctorThemeColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Daftar riwayat konsultasi pasien
  Widget _buildConsultationHistoryList(
    dynamic consultations, {
    bool isSearching = false,
  }) {
    if (consultations == null || consultations.isEmpty) {
      if (isSearching) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(
                Icons.search_off,
                size: 48,
                color: Color(0xFFCBD5E1),
              ),
              SizedBox(height: 10),
              Text(
                'Tidak ada pasien ditemukan',
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Coba gunakan nama pasien yang lain.',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
        );
      }

      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: const [
            Icon(Icons.history_toggle_off_rounded,
                size: 48, color: Color(0xFFCBD5E1)),
            SizedBox(height: 8),
            Text(
              'Belum ada riwayat konsultasi',
              style: TextStyle(
                fontSize: 13,
                color: Color(0xFF94A3B8),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      itemCount: consultations.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final c = consultations[index];
        final patientName = _resolvePatientNameForConsultation(c);
        final patientNorm = _resolvePatientNormForConsultation(c);
        final displayPatientName =
            patientName.isNotEmpty ? patientName : 'Pasien';
        final patientInitial = displayPatientName[0].toUpperCase();
        final patientPhoto = c is ConsultationHistory ? c.patientPhoto : '';
        final assessmentText = (c is ConsultationHistory &&
                c.soap != null &&
                c.soap!.assessment.isNotEmpty)
            ? c.soap!.assessment
            : c.diagnosis.toString();

        return Material(
          key: ValueKey('consultation_${c.id}'),
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ConsultationSummaryPage(
                    consultation: c is ConsultationHistory ? c : null,
                    doctor: c.doctor,
                    messages: c.messages,
                    isDoctorPOV: true,
                  ),
                ),
              );
            },
            borderRadius: BorderRadius.circular(18),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: const Color(0xFFF1F5F9),
                  width: 1.2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.025),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Foto pasien (atau inisial bila foto belum tersedia)
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFFFEF3C7),
                          border: Border.all(
                            color: const Color(0xFFFDE68A),
                            width: 1,
                          ),
                        ),
                        child: ClipOval(
                          child: patientPhoto.isNotEmpty
                              ? Image.network(
                                  patientPhoto,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Center(
                                    child: Text(
                                      patientInitial,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFFB45309),
                                      ),
                                    ),
                                  ),
                                )
                              : Center(
                                  child: Text(
                                    patientInitial,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFB45309),
                                    ),
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayPatientName,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: DoctorThemeColors.textDark,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              patientNorm.isNotEmpty ? 'No. RM: $patientNorm' : 'No. RM: -',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                const Icon(Icons.calendar_today_outlined,
                                    size: 12, color: Color(0xFF94A3B8)),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    c.time.toString().isNotEmpty
                                        ? '${c.date} · ${c.time}'
                                        : c.date.toString(),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Color(0xFF94A3B8),
                                      fontWeight: FontWeight.w400,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3.5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Completed',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF10B981),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Color(0xFF94A3B8),
                        size: 20,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    assessmentText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                      color: DoctorThemeColors.textMuted,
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
}
