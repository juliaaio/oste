import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:oste/features/consultation/consultation_summary_page.dart';
import 'package:oste/features/doctor_dashboard/widgets/doctor_decorations.dart';
import 'package:oste/features/history/models/history_model.dart';
import 'package:oste/features/screening/hasil_page.dart';
import 'package:oste/models/consultation_history_model.dart';
import 'package:oste/services/chat_service.dart';
import 'package:oste/services/consultation_history_service.dart';
import 'package:oste/services/user_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:oste/services/doctor_repository.dart';
/// Tab Riwayat untuk Dokter
class DoctorHistoryTab extends StatefulWidget {
  final bool isActive;

  const DoctorHistoryTab({
    super.key,
    this.isActive = true,
  });

  @override
  State<DoctorHistoryTab> createState() => _DoctorHistoryTabState();
}

class _DoctorHistoryTabState extends State<DoctorHistoryTab>
    with WidgetsBindingObserver {
  int _selectedTabIndex = 0; // 0 = Skrining Pasien, 1 = Riwayat Konsultasi
  final Map<String, String> _patientNamesCache = {};
  final Map<String, String> _patientNormCache = {};
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Single authoritative data maps — tidak pernah di-reset oleh error stream kedua
  final Map<String, ConsultationHistory> _primaryConsultations = {};
  final Map<String, Map<String, ConsultationHistory>>
      _legacyConsultationsByPatient = {};
  final Map<String, List<HistoryModel>> _screeningsByPatient = {};

  List<ConsultationHistory> _consultations = const [];
  List<HistoryModel> _screenings = const [];
  Set<String> _allowedPatientIds = const {};

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _consultationSub;
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
      _legacyConsultationSubs = {};
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
      _screeningSubs = {};
  final Map<String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>
      _patientProfileSubs = {};
  Timer? _streamRetryTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _populateInitialNames();
    ChatService().addListener(_onServiceUpdated);
    ConsultationHistoryService().addListener(_onServiceUpdated);
    UserService().addListener(_onServiceUpdated);
    DoctorRepository().addListener(_onServiceUpdated);
    _ensureConsultationStream();
    _recomputeLists(triggerSetState: false);
  }

  @override
  void didUpdateWidget(covariant DoctorHistoryTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _ensureConsultationStream();
      _recomputeLists();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      _ensureConsultationStream();
      _recomputeLists();
    }
  }

  void _onServiceUpdated() {
    if (!mounted) return;
    _ensureConsultationStream();
    _recomputeLists();
  }

  void _scheduleStreamRetry() {
    if (!mounted || (_streamRetryTimer?.isActive ?? false)) return;
    _streamRetryTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      _ensureConsultationStream();
      _recomputeLists();
    });
  }

  void _ensureConsultationStream() {
    if (_consultationSub != null) return;
    try {
      _consultationSub = FirebaseFirestore.instance
          .collection('consultations')
          .snapshots(includeMetadataChanges: true)
          .listen((snapshot) {
        if (snapshot.docs.isEmpty &&
            snapshot.metadata.isFromCache &&
            _primaryConsultations.isNotEmpty) {
          return;
        }
        final next = <String, ConsultationHistory>{};
        for (final doc in snapshot.docs) {
          try {
            final item = ConsultationHistory.fromFirestore(doc);
            next[item.id] = item;
          } catch (e) {
            debugPrint('[DoctorHistoryTab] Skip invalid consultation doc ${doc.id}: $e');
          }
        }
        _primaryConsultations
          ..clear()
          ..addAll(next);
        if (mounted) _recomputeLists();
      }, onError: (e) {
        debugPrint('[DoctorHistoryTab] Error stream consultations: $e');
        _consultationSub?.cancel();
        _consultationSub = null;
        _scheduleStreamRetry();
      });
    } catch (_) {
      _consultationSub = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _streamRetryTimer?.cancel();
    ChatService().removeListener(_onServiceUpdated);
    ConsultationHistoryService().removeListener(_onServiceUpdated);
    UserService().removeListener(_onServiceUpdated);
    DoctorRepository().removeListener(_onServiceUpdated);
    _consultationSub?.cancel();
    for (final sub in _legacyConsultationSubs.values) {
      sub.cancel();
    }
    _legacyConsultationSubs.clear();
    for (final sub in _screeningSubs.values) {
      sub.cancel();
    }
    _screeningSubs.clear();
    for (final sub in _patientProfileSubs.values) {
      sub.cancel();
    }
    _patientProfileSubs.clear();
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

  void _ensurePatientProfileSubscription(String patientId) {
    final pid = patientId.trim();
    if (pid.isEmpty || _patientProfileSubs.containsKey(pid)) {
      return;
    }
    try {
      final sub = FirebaseFirestore.instance
          .collection('users')
          .doc(pid)
          .snapshots(includeMetadataChanges: true)
          .listen((doc) {
        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          final name = data['name']?.toString().trim() ?? '';
          final norm =
              (data['norm'] ?? data['patientNorm'] ?? '').toString().trim();
          bool changed = false;
          if (name.isNotEmpty && _patientNamesCache[pid] != name) {
            _patientNamesCache[pid] = name;
            changed = true;
          }
          if (norm.isNotEmpty && _patientNormCache[pid] != norm) {
            _patientNormCache[pid] = norm;
            changed = true;
          }
          if (changed && mounted) {
            setState(() {});
          }
        }
      }, onError: (e) {
        debugPrint('[DoctorHistoryTab] Error profile stream ($pid): $e');
        _patientProfileSubs.remove(pid)?.cancel();
      });
      _patientProfileSubs[pid] = sub;
    } catch (_) {}
  }

  String _firstNonEmpty(Iterable<dynamic> values) {
    for (final v in values) {
      final s = v?.toString().trim() ?? '';
      if (s.isNotEmpty) return s;
    }
    return '';
  }

  HistoryModel? _parseScreeningDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc, {
    Set<String>? allowedPatientIds,
    String? fallbackPatientId,
  }) {
    try {
      final data = Map<String, dynamic>.from(doc.data());
      data['id'] = doc.id;
      final parentUid = doc.reference.parent.parent?.id ?? '';
      final patientId = _firstNonEmpty([
        data['patientId'],
        data['userId'],
        parentUid,
        fallbackPatientId,
      ]);
      final bool isAllowed =
          allowedPatientIds == null || allowedPatientIds.contains(patientId);

      String pName = _firstNonEmpty([
        data['patientName'],
        data['userName'],
        data['namaPasien'],
      ]);
      if (pName.isEmpty && patientId.isNotEmpty && isAllowed) {
        pName = _patientNamesCache[patientId] ?? '';
        if (pName.isEmpty) {
          _ensurePatientProfileSubscription(patientId);
        }
      }

      String pNorm = _firstNonEmpty([
        data['patientNorm'],
        data['norm'],
        data['noRm'],
        data['patient_norm'],
      ]);
      if (pNorm.isEmpty && patientId.isNotEmpty && isAllowed) {
        pNorm = _patientNormCache[patientId] ?? '';
        if (pNorm.isEmpty) {
          _ensurePatientProfileSubscription(patientId);
        }
      }

      data['patientName'] = pName;
      data['patientId'] = patientId;
      data['patientNorm'] = pNorm;

      return HistoryModel.fromMap(data);
    } catch (e) {
      debugPrint('[DoctorHistoryTab] Skip invalid screening doc ${doc.id}: $e');
      return null;
    }
  }

  void _syncLegacyConsultationSubscriptions(Set<String> knownPatientIds) {
    final removedPids = _legacyConsultationSubs.keys
        .where((pid) => !knownPatientIds.contains(pid))
        .toList();
    for (final pid in removedPids) {
      _legacyConsultationSubs.remove(pid)?.cancel();
      _legacyConsultationsByPatient.remove(pid);
    }

    for (final pid in knownPatientIds) {
      if (_legacyConsultationSubs.containsKey(pid)) continue;
      try {
        final sub = FirebaseFirestore.instance
            .collection('users')
            .doc(pid)
            .collection('riwayat_konsultasi')
            .snapshots(includeMetadataChanges: true)
            .listen((snapshot) {
          if (snapshot.docs.isEmpty &&
              snapshot.metadata.isFromCache &&
              (_legacyConsultationsByPatient[pid]?.isNotEmpty ?? false)) {
            return;
          }
          final next = <String, ConsultationHistory>{};
          for (final doc in snapshot.docs) {
            try {
              var item = ConsultationHistory.fromFirestore(doc);
              if (item.patientId.isEmpty) {
                item = item.copyWith(patientId: pid);
              }
              next[item.id] = item;
            } catch (_) {}
          }
          _legacyConsultationsByPatient[pid] = next;
          if (mounted) _recomputeLists();
        }, onError: (e) {
          debugPrint('[DoctorHistoryTab] Error stream riwayat_konsultasi ($pid): $e');
          _legacyConsultationSubs.remove(pid)?.cancel();
          _scheduleStreamRetry();
        });
        _legacyConsultationSubs[pid] = sub;
      } catch (_) {}
    }
  }

  void _syncScreeningSubscriptions(Set<String> allowedPatientIds) {
    final removedPids = _screeningSubs.keys
        .where((pid) => !allowedPatientIds.contains(pid))
        .toList();
    for (final pid in removedPids) {
      _screeningSubs.remove(pid)?.cancel();
      _screeningsByPatient.remove(pid);
      _patientProfileSubs.remove(pid)?.cancel();
    }

    for (final pid in allowedPatientIds) {
      _ensurePatientProfileSubscription(pid);
      if (_screeningSubs.containsKey(pid)) continue;
      try {
        final sub = FirebaseFirestore.instance
            .collection('users')
            .doc(pid)
            .collection('riwayat_skrining')
            .snapshots(includeMetadataChanges: true)
            .listen((snap) {
          if (snap.docs.isEmpty &&
              snap.metadata.isFromCache &&
              (_screeningsByPatient[pid]?.isNotEmpty ?? false)) {
            return;
          }
          final list = <HistoryModel>[];
          for (final doc in snap.docs) {
            final parsed = _parseScreeningDoc(
              doc,
              allowedPatientIds: {pid},
              fallbackPatientId: pid,
            );
            if (parsed != null) list.add(parsed);
          }
          _screeningsByPatient[pid] = list;
          if (mounted) {
            setState(() {
              _screenings = _computeFilteredScreenings(_allowedPatientIds);
            });
          }
        }, onError: (e) {
          debugPrint('[DoctorHistoryTab] Error stream riwayat_skrining ($pid): $e');
          _screeningSubs.remove(pid)?.cancel();
          _scheduleStreamRetry();
        });
        _screeningSubs[pid] = sub;
      } catch (_) {}
    }
  }

  List<HistoryModel> _computeFilteredScreenings(Set<String> allowedPatientIds) {
    if (allowedPatientIds.isEmpty) return const [];
    final rawScreenings = <HistoryModel>[];
    for (final pid in allowedPatientIds) {
      final list = _screeningsByPatient[pid];
      if (list != null) {
        rawScreenings.addAll(list);
      }
    }
    return ConsultationHistoryService.filterScreeningsForDoctor(
      screenings: rawScreenings,
      allowedPatientIds: allowedPatientIds,
    );
  }

  void _mergeConsultationIntoMap(
    Map<String, ConsultationHistory> byId,
    ConsultationHistory item,
  ) {
    final existing = byId[item.id];
    if (existing != null) {
      final itemStatus = item.consultationStatus.toLowerCase().trim();
      final existingStatus = existing.consultationStatus.toLowerCase().trim();
      final keepExistingStatus =
          (existingStatus == 'completed' || existingStatus == 'closed') &&
              itemStatus != 'completed' &&
              itemStatus != 'closed';
      item = item.copyWith(
        patientId:
            item.patientId.isNotEmpty ? item.patientId : existing.patientId,
        doctorId:
            item.doctorId.isNotEmpty ? item.doctorId : existing.doctorId,
        patientName: item.patientName.isNotEmpty
            ? item.patientName
            : existing.patientName,
        patientNorm: item.patientNorm.isNotEmpty
            ? item.patientNorm
            : existing.patientNorm,
        soap: item.soap ?? existing.soap,
        consultationStatus:
            keepExistingStatus ? existing.consultationStatus : null,
      );
    }
    byId[item.id] = item;
  }

  void _recomputeLists({bool triggerSetState = true}) {
    final chatService = ChatService();
    for (final conv in chatService.conversations) {
      if (conv.patientId.isNotEmpty && conv.patientName.isNotEmpty) {
        _patientNamesCache.putIfAbsent(conv.patientId, () => conv.patientName);
      }
    }

    final currentUser = UserService().currentUser;
    final currentDoctorUid = currentUser?.uid.trim() ?? '';
    final linkedDoctorId = currentUser?.linkedDoctorId.trim() ?? '';
    String authUid = '';
    try {
      authUid = FirebaseAuth.instance.currentUser?.uid.trim() ?? '';
    } catch (_) {}

    final Set<String> currentDoctorIds = {
      if (currentDoctorUid.isNotEmpty) currentDoctorUid,
      if (linkedDoctorId.isNotEmpty) linkedDoctorId,
      if (authUid.isNotEmpty) authUid,
    };

    for (final d in DoctorRepository().doctors) {
      if ((currentDoctorUid.isNotEmpty &&
              (d.uid == currentDoctorUid || d.id == currentDoctorUid)) ||
          (authUid.isNotEmpty && (d.uid == authUid || d.id == authUid)) ||
          (linkedDoctorId.isNotEmpty &&
              (d.uid == linkedDoctorId || d.id == linkedDoctorId))) {
        if (d.uid.isNotEmpty) currentDoctorIds.add(d.uid.trim());
        if (d.id.isNotEmpty) currentDoctorIds.add(d.id.trim());
      }
    }

    final Set<String> chatPatientIds = {};
    for (final conv in chatService.conversations) {
      final cDoctorId = conv.doctorId.trim();
      final bool belongsToDoctor = cDoctorId.isNotEmpty &&
          (currentDoctorIds.contains(cDoctorId) ||
              (authUid.isNotEmpty && conv.chatId.contains(authUid)));
      if (cDoctorId.isNotEmpty &&
          authUid.isNotEmpty &&
          (conv.doctorId == authUid || conv.chatId.contains(authUid))) {
        currentDoctorIds.add(cDoctorId);
      }
      if (belongsToDoctor && conv.patientId.trim().isNotEmpty) {
        chatPatientIds.add(conv.patientId.trim());
      }
    }

    // Sinkronkan subkoleksi legacy users/{pid}/riwayat_konsultasi untuk pasien yang berinteraksi
    final Set<String> knownPatientIds = {
      ...chatPatientIds,
      for (final c in _primaryConsultations.values)
        if (c.patientId.trim().isNotEmpty &&
            currentDoctorIds.contains(c.doctorId.trim()))
          c.patientId.trim(),
    };
    _syncLegacyConsultationSubscriptions(knownPatientIds);

    final Map<String, ConsultationHistory> byId = {};
    for (final patientMap in _legacyConsultationsByPatient.values) {
      for (final item in patientMap.values) {
        _mergeConsultationIntoMap(byId, item);
      }
    }
    for (final item in ConsultationHistoryService().allConsultations) {
      _mergeConsultationIntoMap(byId, item);
    }
    for (final item in _primaryConsultations.values) {
      _mergeConsultationIntoMap(byId, item);
    }

    final List<ConsultationHistory> nextConsultations =
        ConsultationHistoryService.filterCompletedConsultationsForDoctor(
      consultations: byId.values,
      doctorIds: currentDoctorIds,
    );

    final Set<String> nextAllowedPatientIds =
        ConsultationHistoryService.extractDoctorPatientIds(
      consultations: nextConsultations,
      doctorIds: currentDoctorIds,
    );

    for (final c in nextConsultations) {
      if (c.patientId.isNotEmpty) {
        if (c.patientName.trim().isNotEmpty) {
          _patientNamesCache[c.patientId] = c.patientName.trim();
        }
        if (c.patientNorm.trim().isNotEmpty) {
          _patientNormCache[c.patientId] = c.patientNorm.trim();
        }
        if (c.patientName.trim().isEmpty || c.patientNorm.trim().isEmpty) {
          _ensurePatientProfileSubscription(c.patientId);
        }
      }
    }

    _allowedPatientIds = nextAllowedPatientIds;
    _syncScreeningSubscriptions(nextAllowedPatientIds);
    final nextScreenings = _computeFilteredScreenings(nextAllowedPatientIds);

    if (triggerSetState && mounted) {
      setState(() {
        _consultations = nextConsultations;
        _screenings = nextScreenings;
      });
    } else {
      _consultations = nextConsultations;
      _screenings = nextScreenings;
    }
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
    final query = _searchQuery.trim().toLowerCase();
    final filteredScreenings =
        ConsultationHistoryService.filterByPatientNameSearch<HistoryModel>(
      items: _screenings,
      query: query,
      resolvePatientName: (item) {
        final name = _resolvePatientNameForScreening(item);
        final norm = _resolvePatientNormForScreening(item);
        return norm.isNotEmpty ? '$name $norm' : name;
      },
    );

    final filteredConsultations =
        ConsultationHistoryService.filterByPatientNameSearch<ConsultationHistory>(
      items: _consultations,
      query: query,
      resolvePatientName: (c) {
        final name = _resolvePatientNameForConsultation(c);
        final norm = _resolvePatientNormForConsultation(c);
        return norm.isNotEmpty ? '$name $norm' : name;
      },
    );

    return SafeArea(
      child: Column(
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
              constraints: const BoxConstraints(minHeight: 44),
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
              constraints: const BoxConstraints(minHeight: 48),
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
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
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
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
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: Color(0xFF64748B),
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Coba gunakan nama pasien yang lain.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0xFF94A3B8),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Tampilkan empty state jika belum ada data riwayat skrining
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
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
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Hasil skrining pasien akan otomatis tercatat di sini',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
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
                  Expanded(
                    flex: 3,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          const TextSpan(
                            text: 'Nama Pasien: ',
                            style: TextStyle(
                              fontSize: 12,
                              color: DoctorThemeColors.textMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          TextSpan(
                            text: patientName.isNotEmpty
                                ? patientName
                                : 'Pasien',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: DoctorThemeColors.textDark,
                            ),
                          ),
                        ],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    flex: 2,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 7, vertical: 2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        patientNorm.isNotEmpty
                            ? 'No. RM: $patientNorm'
                            : 'No. RM: -',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF475569),
                        ),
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
                  const SizedBox(width: 8),
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: categoryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: categoryColor,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.calendar_today_outlined,
                          size: 13, color: Color(0xFF94A3B8)),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          date,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF94A3B8),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.analytics_outlined,
                          size: 13, color: Color(0xFFF59E0B)),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Probabilitas: $probability',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: Color(0xFF475569),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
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
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Coba gunakan nama pasien yang lain.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.history_toggle_off_rounded,
                  size: 48, color: Color(0xFFCBD5E1)),
              SizedBox(height: 8),
              Text(
                'Belum ada riwayat konsultasi',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Color(0xFF94A3B8),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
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
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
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
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3.5),
                          decoration: BoxDecoration(
                            color: const Color(0xFFECFDF5),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Completed',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF10B981),
                            ),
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
