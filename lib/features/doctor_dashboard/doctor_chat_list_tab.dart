import 'package:flutter/material.dart';
import 'package:oste/core/widgets/presence_status_text.dart';
import 'package:oste/features/consultation/chat_page.dart';
import 'package:oste/features/doctor_dashboard/widgets/doctor_decorations.dart';
import 'package:oste/models/doctor_model.dart';
import 'package:oste/services/chat_service.dart';
import 'package:oste/services/doctor_repository.dart';
import 'package:oste/services/patient_presence_service.dart';
import 'package:oste/services/user_service.dart';

/// Tab Chat Pasien sesuai Figma Screenshot 2
class DoctorChatListTab extends StatefulWidget {
  const DoctorChatListTab({super.key});

  @override
  State<DoctorChatListTab> createState() => _DoctorChatListTabState();
}

class _DoctorChatListTabState extends State<DoctorChatListTab>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  late TabController _tabController;
  String _streamDoctorUid = '';
  Stream<List<ConversationSummary>>? _conversationsStream;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
    _streamDoctorUid = UserService().currentUser?.uid ?? '';
    _conversationsStream =
        ChatService().streamDoctorConversations(_streamDoctorUid);
    PatientPresenceService().startListeningAllPatients();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    PatientPresenceService().stopListeningAllPatients();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final doctorUid = UserService().currentUser?.uid ?? '';
    if (doctorUid != _streamDoctorUid || _conversationsStream == null) {
      _streamDoctorUid = doctorUid;
      _conversationsStream =
          ChatService().streamDoctorConversations(doctorUid);
    }
    return StreamBuilder<List<ConversationSummary>>(
      stream: _conversationsStream,
      initialData: ChatService().conversations,
      builder: (context, snapshot) {
        final rawList = snapshot.data ?? ChatService().conversations;
        final cleanList = List<ConversationSummary>.from(rawList);
        ChatService.sortDoctorConversationsFifoInPlace(cleanList);

        // Bagi menjadi 3 kategori berdasarkan consultationStatus dari Firestore
        // All: seluruh percakapan pasien yang pernah dibuat
        // Active: chat yang statusnya 'active' di Firestore
        // Completed: chat yang statusnya 'completed' di Firestore
        final allList = cleanList;
        final activeList = cleanList
            .where((c) => c.consultationStatus == 'active')
            .toList();
        final completedList = cleanList
            .where((c) => c.consultationStatus == 'completed')
            .toList();

        return SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header Chat Pasien ──────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'Chat Pasien',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: DoctorThemeColors.textDark,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Kelola dan balas pesan dari pasien Anda',
                      style: TextStyle(
                        fontSize: 13,
                        color: DoctorThemeColors.textMuted,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              // ── Search Bar: "Cari nama pasien atau pesan..." ─────────────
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
                    decoration: const InputDecoration(
                      hintText: 'Cari nama pasien atau pesan...',
                      hintStyle: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF94A3B8),
                        fontWeight: FontWeight.w400,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: Color(0xFF94A3B8),
                        size: 22,
                      ),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // ── Horizontal Scrollable TabBar (WhatsApp-like) ───────────────
              TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                indicatorColor: Colors.transparent,
                dividerColor: Colors.transparent,
                splashFactory: NoSplash.splashFactory,
                overlayColor: WidgetStateProperty.all(Colors.transparent),
                tabs: [
                  _buildTabItem('All', allList.length, _tabController.index == 0),
                  _buildTabItem(
                      'Active', activeList.length, _tabController.index == 1),
                  _buildTabItem('Completed', completedList.length,
                      _tabController.index == 2),
                ],
              ),

              const SizedBox(height: 8),

              // ── TabBarView: Daftar Percakapan Tiap Kategori ────────────────
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _buildCategoryList(allList, 'all'),
                    _buildCategoryList(activeList, 'active'),
                    _buildCategoryList(completedList, 'completed'),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Tombol Tab kategori bergaya WhatsApp dengan badge hitungan dinamis
  Widget _buildTabItem(String title, int count, bool isSelected) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 38),
      child: Center(
        heightFactor: 1,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFFEF3C7) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFFF59E0B)
                  : const Color(0xFFE2E8F0),
              width: isSelected ? 1.4 : 1.2,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.18),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.02),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? const Color(0xFF92400E)
                      : const Color(0xFF64748B),
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFF59E0B)
                        : const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      color: isSelected ? Colors.white : const Color(0xFF475569),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// Membangun daftar chat untuk satu kategori spesifik dengan filter pencarian
  Widget _buildCategoryList(
    List<ConversationSummary> list,
    String categoryType,
  ) {
    final filtered = list.where((item) {
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return item.patientName.toLowerCase().contains(q) ||
          item.lastMessage.toLowerCase().contains(q);
    }).toList();

    if (filtered.isEmpty) {
      return _buildEmptyState(categoryType);
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      itemCount: filtered.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = filtered[index];
        return _buildPatientConversationCard(context, item, categoryType: categoryType);
      },
    );
  }

  /// Tampilan kosong khusus tiap kategori ketika tidak ada data atau hasil cari
  Widget _buildEmptyState(String categoryType) {
    final bool isSearching = _searchQuery.isNotEmpty;
    IconData icon;
    String title;
    String subtitle;

    switch (categoryType) {
      case 'active':
        icon = isSearching
            ? Icons.search_off_rounded
            : Icons.forum_outlined;
        title = isSearching
            ? 'Konsultasi aktif tidak ditemukan'
            : 'Tidak ada konsultasi aktif';
        subtitle = isSearching
            ? 'Coba gunakan kata kunci pencarian yang lain'
            : 'Balas pesan dari tab All untuk memulai sesi konsultasi';
        break;
      case 'completed':
        icon = isSearching
            ? Icons.search_off_rounded
            : Icons.check_circle_outline_rounded;
        title = isSearching
            ? 'Riwayat konsultasi tidak ditemukan'
            : 'Belum ada konsultasi selesai';
        subtitle = isSearching
            ? 'Coba gunakan kata kunci pencarian yang lain'
            : 'Konsultasi yang telah diselesaikan akan tercatat di sini';
        break;
      case 'all':
      default:
        icon = isSearching
            ? Icons.search_off_rounded
            : Icons.chat_bubble_outline_rounded;
        title = isSearching
            ? 'Percakapan tidak ditemukan'
            : 'Belum ada pesan masuk';
        subtitle = isSearching
            ? 'Coba gunakan kata kunci pencarian yang lain'
            : 'Pesan dari pasien dan admin akan muncul di sini';
        break;
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 48,
              color: const Color(0xFFCBD5E1),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF94A3B8),
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Kartu percakapan pasien sesuai mockup Figma
  Widget _buildPatientConversationCard(
    BuildContext context,
    ConversationSummary item, {
    String categoryType = 'all',
  }) {
    final int unreadCount = item.unreadCountDoctor > 0
        ? item.unreadCountDoctor
        : item.unreadCount;

    return ListenableBuilder(
      listenable: PatientPresenceService(),
      builder: (context, _) {
        final isPatientOnline = PatientPresenceService().isOnline(
          item.patientId,
          fallback: item.isOnline,
        );
        final DateTime? lastSeen =
            PatientPresenceService().getLastSeen(item.patientId) ??
                item.updatedAt;

        return InkWell(
      onTap: () async {
        // Tandai percakapan sebagai sudah dibaca
        ChatService().markConversationAsRead(item.chatId);

        if (!context.mounted) return;

        // Buka halaman chat konsultasi dalam POV DOKTER
        final currentUser = UserService().currentUser;
        final doctor = DoctorRepository().getDoctorById(item.doctorId) ??
            DoctorModel(
              uid: currentUser?.uid ?? item.doctorId,
              id: currentUser?.uid ?? item.doctorId,
              name: currentUser?.name.isNotEmpty == true
                  ? currentUser!.name
                  : 'Dokter',
              email: currentUser?.email ?? '',
              specialist: currentUser?.specialist ?? '',
            );

        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatPage(
              doctor: doctor,
              chatId: item.chatId,
              patientId: item.patientId,
              patientName: item.patientName,
              patientInitial: item.patientInitial,
              isPatientOnline: isPatientOnline,
              isDoctorPOV: true, // POV DOKTER AKTIF!
              initialStatus: item.consultationStatus,
            ),
          ),
        );

        // Setelah kembali dari chat, pastikan status read tetap tersinkronisasi
        ChatService().markConversationAsRead(item.chatId);
        if (mounted) {
          setState(() {});
        }
      },
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // ── Avatar inisial dengan badge status online/offline ──────
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: item.isFromAdmin
                        ? const Color(0xFF6B21A8) // Royal purple untuk admin
                        : const Color(0xFFF59E0B), // Butter yellow / amber avatar
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: item.isFromAdmin
                        ? const Icon(
                            Icons.shield_rounded,
                            size: 24,
                            color: Colors.white,
                          )
                        : Text(
                            item.patientInitial,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
                // Indikator status (hijau = online, abu-abu = offline)
                Positioned(
                  right: -1,
                  bottom: -1,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: isPatientOnline
                          ? const Color(0xFF10B981)
                          : const Color(0xFF94A3B8),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(width: 14),

            // ── Informasi Pasien & Kutipan Pesan Terakhir ───────────────
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.patientName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: DoctorThemeColors.textDark,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      if (item.isFromAdmin) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF3E8FF),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                                color: const Color(0xFFD8B4FE), width: 0.8),
                          ),
                          child: const Text(
                            'ADMIN',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF6B21A8),
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  PresenceStatusRow(
                    isOnline: isPatientOnline,
                    lastSeen: lastSeen,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.latestMessage,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: DoctorThemeColors.textMuted,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 10),

            // ── Waktu Pesan Terakhir & Badge Pesan Baru ───────────────────
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.latestTimestamp,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF94A3B8),
                  ),
                ),
                if (unreadCount > 0) ...[
                  const SizedBox(height: 6),
                  _buildUnreadBadge(unreadCount),
                ] else
                  const SizedBox(height: 20),
              ],
            ),
          ],
        ),
      ),
    );
      },
    );
  }

  /// Badge bulat hijau bergaya WhatsApp untuk jumlah pesan baru yang belum dibuka dokter
  Widget _buildUnreadBadge(int unreadCount) {
    final String label = unreadCount > 99 ? '99+' : '$unreadCount';
    final bool isSingleDigit = unreadCount <= 9;

    return Container(
      constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
      padding: EdgeInsets.symmetric(
        horizontal: isSingleDigit ? 5 : 6,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF16A34A),
        shape: isSingleDigit ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isSingleDigit ? null : BorderRadius.circular(10),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w800,
            color: Colors.white,
            height: 1.0,
          ),
        ),
      ),
    );
  }
}
