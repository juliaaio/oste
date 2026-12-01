import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:oste/features/consultation/consultation_summary_page.dart';
import 'package:oste/features/dashboard/dashboard_page.dart';
import 'package:oste/features/education/education_page.dart';
import 'package:oste/features/history/models/history_model.dart';
import 'package:oste/features/history/widgets/consultation_history_card.dart';
import 'package:oste/features/history/widgets/empty_history_widget.dart';
import 'package:oste/features/history/widgets/history_header.dart';
import 'package:oste/features/history/widgets/history_summary_card.dart';
import 'package:oste/features/history/widgets/history_tab_bar.dart';
import 'package:oste/features/history/widgets/screening_history_card.dart';
import 'package:oste/features/profile/profile_page.dart';
import 'package:oste/features/screening/hasil_page.dart';
import 'package:oste/features/screening/screening_page.dart';
import 'package:oste/models/consultation_history_model.dart';
import 'package:oste/services/consultation_history_service.dart';
import 'package:oste/services/history_service.dart';
import 'package:oste/services/user_service.dart';

// ---------------------------------------------------------------------------
// Palet warna lokal (konsisten dengan DashboardPage & Figma)
// ---------------------------------------------------------------------------
class _HistoryPageColors {
  static const Color border     = Color(0xFFEAEAEA);
  static const Color textLight  = Color(0xFF94A3B8);
  static const Color orange     = Color(0xFFF59E0B);
}

/// Halaman Riwayat (Skrining Osteoporosis & Konsultasi Dokter) sesuai desain Figma.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  int _selectedTabIndex = 0; // 0 = Skrining, 1 = Konsultasi Dokter

  static String _formatLongDate(DateTime dt) {
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  static String _formatShortDate(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final historyService = HistoryService();
    String uid = '';
    try {
      uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    } catch (_) {}
    if (uid.isEmpty) {
      uid = UserService().currentUser?.uid ?? '';
    }

    Stream<QuerySnapshot<Map<String, dynamic>>> screeningStream = const Stream.empty();
    Stream<QuerySnapshot<Map<String, dynamic>>> consultationStream = const Stream.empty();
    Stream<QuerySnapshot<Map<String, dynamic>>> sharedConsultationStream = const Stream.empty();
    if (uid.isNotEmpty) {
      try {
        screeningStream = FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('riwayat_skrining')
            .snapshots();
      } catch (_) {}
      try {
        consultationStream = FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .collection('riwayat_konsultasi')
            .snapshots();
      } catch (_) {}
      try {
        sharedConsultationStream = FirebaseFirestore.instance
            .collection('consultations')
            .where('patientId', isEqualTo: uid)
            .snapshots();
      } catch (_) {}
    }

    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F5),
      body: SafeArea(
        child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: screeningStream,
          builder: (context, screeningSnapshot) {
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: consultationStream,
              builder: (context, consultationSnapshot) {
                return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: sharedConsultationStream,
                  builder: (context, sharedSnapshot) {
                return AnimatedBuilder(
                  animation: historyService,
                  builder: (context, _) {
                    // Ambil data skrining dari Firestore jika ada, atau fallback ke memory
                    List<HistoryModel> screeningList = [];
                    if (screeningSnapshot.hasData &&
                        screeningSnapshot.data!.docs.isNotEmpty) {
                      screeningList = screeningSnapshot.data!.docs.map((doc) {
                        final data = doc.data();
                        data['id'] = doc.id;
                        return HistoryModel.fromMap(data);
                      }).toList();
                      // Urutkan dari yang terbaru ke terlama untuk daftar riwayat
                      screeningList
                          .sort((a, b) => b.tanggal.compareTo(a.tanggal));
                    } else if (historyService.screeningHistories.isNotEmpty) {
                      screeningList = historyService.screeningHistories;
                    }

                    // Ambil data riwayat konsultasi dari sumber data tunggal 'consultations' (+ legacy 'riwayat_konsultasi')
                    final Map<String, ConsultationHistory> byId = {};
                    if (consultationSnapshot.hasData &&
                        consultationSnapshot.data!.docs.isNotEmpty) {
                      for (final doc in consultationSnapshot.data!.docs) {
                        final item = ConsultationHistory.fromFirestore(doc);
                        byId[item.id] = item;
                      }
                    }
                    if (sharedSnapshot.hasData &&
                        sharedSnapshot.data!.docs.isNotEmpty) {
                      for (final doc in sharedSnapshot.data!.docs) {
                        final item = ConsultationHistory.fromFirestore(doc);
                        byId[item.id] = item;
                      }
                    }
                    final List<ConsultationHistory> consultationList =
                        byId.values.toList()
                          ..sort((a, b) {
                            final aTime = a.completedAt ?? a.createdAt;
                            final bTime = b.completedAt ?? b.createdAt;
                            if (aTime != null && bTime != null) {
                              return bTime.compareTo(aTime);
                            }
                            return b.id.compareTo(a.id);
                          });

                    final latestScreening = screeningList.isNotEmpty
                        ? screeningList.first
                        : historyService.latestScreening;

                    // Perhitungan Ringkasan Riwayat
                    final totalScreenings = screeningList.length;
                    final latestResult = latestScreening != null
                        ? '${latestScreening.probabilitas}%'
                        : '-';
                    final latestDate = latestScreening != null
                        ? _formatShortDate(latestScreening.tanggal)
                        : '-';

                    return CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(
                        parent: BouncingScrollPhysics(),
                      ),
                      slivers: [
                        // ── Header Riwayat ──────────────────────────────────
                        const SliverToBoxAdapter(
                          child: HistoryHeader(),
                        ),

                        const SliverToBoxAdapter(
                          child: SizedBox(height: 20),
                        ),

                        // ── Card Ringkasan Riwayat ──────────────────────────
                        SliverToBoxAdapter(
                          child: HistorySummaryCard(
                            totalScreening: totalScreenings,
                            latestResult: latestResult,
                            latestDate: latestDate,
                          ),
                        ),

                        const SliverToBoxAdapter(
                          child: SizedBox(height: 22),
                        ),

                        // ── Tab Bar (Skrining & Konsultasi Dokter) ───────────
                        SliverToBoxAdapter(
                          child: HistoryTabBar(
                            selectedIndex: _selectedTabIndex,
                            onTabSelected: (index) {
                              setState(() {
                                _selectedTabIndex = index;
                              });
                            },
                          ),
                        ),

                        const SliverToBoxAdapter(
                          child: SizedBox(height: 16),
                        ),

                        // ── Konten Tab Aktif ────────────────────────────────
                        if (_selectedTabIndex == 0)
                          _buildScreeningTabContent(screeningList)
                        else
                          _buildConsultationTabContent(consultationList),

                        const SliverToBoxAdapter(
                          child: SizedBox(height: 24),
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
      ),
      bottomNavigationBar: _buildBottomNav(context),
    );
  }

  /// Daftar riwayat skrining mandiri
  Widget _buildScreeningTabContent(List<HistoryModel> screenings) {
    if (screenings.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: 20),
          child: EmptyHistoryWidget(
            title: 'Belum ada riwayat',
            description:
                'Hasil skrining Anda akan muncul di sini setelah melakukan skrining.',
            buttonText: 'Mulai Skrining',
            onStartScreening: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ScreeningPage(),
                ),
              );
            },
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final item = screenings[index];
            return ScreeningHistoryCard(
              tanggal: _formatLongDate(item.tanggal),
              waktu: item.waktu,
              probabilitas: item.probabilitas.toDouble(),
              status: item.status,
              isPositive: item.isPositive,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => HasilScreeningPage(
                      scorePercentage: item.probabilitas.toDouble(),
                      modelConfidence: item.modelConfidence,
                      riskTitle: item.riskCategory ??
                          (item.isPositive ? 'risiko sedang' : 'risiko rendah'),
                      riskDescription: item.summary ?? '',
                      predictionData: item.predictionData,
                      recommendations: item.recommendations,
                      screeningId: item.id,
                      autoSave: false,
                      source: 'history',
                    ),
                  ),
                );
              },
            );
          },
          childCount: screenings.length,
        ),
      ),
    );
  }

  /// Daftar riwayat sesi konsultasi dokter
  Widget _buildConsultationTabContent(List<dynamic> consultations) {
    if (consultations.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.only(top: 20),
          child: EmptyHistoryWidget(
            title: 'Belum ada riwayat konsultasi',
            description:
                'Konsultasi yang telah selesai akan tersimpan secara otomatis di sini.',
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final item = consultations[index];
            return ConsultationHistoryCard(
              consultation: item,
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ConsultationSummaryPage(
                      consultation: item,
                    ),
                  ),
                );
              },
            );
          },
          childCount: consultations.length,
        ),
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFFAF9F5),
        border: Border(
          top: BorderSide(color: _HistoryPageColors.border, width: 1),
        ),
      ),
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(
            MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.3),
          ),
        ),
        child: BottomNavigationBar(
        currentIndex: 1, // Riwayat aktif
        onTap: (index) {
          if (index == 1) return; // sudah di halaman ini
          switch (index) {
            case 0:
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const DashboardPage()),
              );
              break;
            case 2:
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const EducationPage()),
              );
              break;
            case 3:
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const ProfilePage()),
              );
              break;
          }
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: const Color(0xFFFAF9F5),
        elevation: 0,
        selectedItemColor: _HistoryPageColors.orange,
        unselectedItemColor: _HistoryPageColors.textLight,
        selectedFontSize: 11,
        unselectedFontSize: 11,
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600),
        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500),
        items: const [
          BottomNavigationBarItem(
            icon: Padding(
              padding: EdgeInsets.only(bottom: 3),
              child: Icon(Icons.home_rounded, size: 24),
            ),
            label: 'Beranda',
          ),
          BottomNavigationBarItem(
            icon: Padding(
              padding: EdgeInsets.only(bottom: 3),
              child: Icon(Icons.calendar_today_outlined, size: 21),
            ),
            label: 'Riwayat',
          ),
          BottomNavigationBarItem(
            icon: Padding(
              padding: EdgeInsets.only(bottom: 3),
              child: Icon(Icons.menu_book_rounded, size: 22),
            ),
            label: 'Edukasi',
          ),
          BottomNavigationBarItem(
            icon: Padding(
              padding: EdgeInsets.only(bottom: 3),
              child: Icon(Icons.person_rounded, size: 24),
            ),
            label: 'Profil',
          ),
        ],
      ),
      ),
    );
  }
}
