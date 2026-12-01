import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:oste/core/utils/presence_formatter.dart';
import 'package:oste/core/widgets/doctor_avatar_image.dart';
import 'package:oste/core/widgets/presence_status_text.dart';
import 'package:oste/features/consultation/chat_bubble.dart';
import 'package:oste/features/consultation/patient_profile_page.dart';
import 'package:oste/models/consultation_summary_model.dart';
import 'package:oste/models/doctor_model.dart';
import 'package:oste/services/chat_service.dart';
import 'package:oste/services/doctor_presence_service.dart';
import 'package:oste/services/doctor_repository.dart';
import 'package:oste/services/patient_presence_service.dart';
import 'package:oste/services/user_service.dart';

/// Halaman Chat Konsultasi Dokter Osteo dengan dukungan POV Pasien & Dokter
class ChatPage extends StatefulWidget {
  final Doctor doctor;
  final DateTime? consultationStartTime;
  final bool isDoctorPOV;
  final String? chatId;
  final String? patientId;
  final String? patientName;
  final String? patientInitial;
  final bool isPatientOnline;
  final String? initialStatus;
  final bool isFromUnreadCategory;
  final bool isReadOnly;

  const ChatPage({
    super.key,
    required this.doctor,
    this.consultationStartTime,
    this.isDoctorPOV = false,
    this.chatId,
    this.patientId,
    this.patientName,
    this.patientInitial,
    this.isPatientOnline = true,
    this.initialStatus,
    this.isFromUnreadCategory = false,
    this.isReadOnly = false,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> with WidgetsBindingObserver {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  int _lastMessageCount = 0;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _chatMetaSubscription;
  late final Stream<List<ChatMessage>> _messagesStream;
  String _consultationStatus = 'unread';
  String _chatStatus = 'active'; // 'active' | 'closed'
  String _currentSessionId = '';
  String _patientNorm = ''; // NORM pasien — diisi saat isDoctorPOV
  DateTime? _fallbackChatUpdatedAt;
  String get _effectiveDoctorId =>
      widget.doctor.uid.isNotEmpty ? widget.doctor.uid : widget.doctor.id;

  String get _liveDoctorImageUrl {
    final live = DoctorRepository().getDoctorById(_effectiveDoctorId);
    if (live != null && live.imageUrl.trim().isNotEmpty) {
      return live.imageUrl.trim();
    }
    return widget.doctor.imageUrl;
  }
  String get _effectiveChatId {
    if (widget.chatId != null && widget.chatId!.isNotEmpty) {
      return widget.chatId!;
    }
    final patientUid = widget.patientId ??
        (widget.isDoctorPOV
            ? ''
            : (UserService().currentUser?.uid ??
                (UserService().currentUser?.isAdmin == true
                    ? 'admin_osteo'
                    : 'local_user')));
    return ChatService.formatChatId(
      doctorId: _effectiveDoctorId,
      patientId: patientUid,
    );
  }

  String get _effectivePatientId {
    if (widget.patientId != null && widget.patientId!.isNotEmpty) {
      return widget.patientId!;
    }
    if (_effectiveChatId.startsWith('chat_${_effectiveDoctorId}_')) {
      final pid =
          _effectiveChatId.substring('chat_${_effectiveDoctorId}_'.length);
      if (pid.isNotEmpty) return pid;
    }
    final user = UserService().currentUser;
    if (user?.isAdmin == true) return user?.uid ?? 'admin_osteo';
    return widget.isDoctorPOV
        ? ''
        : (user?.uid ?? 'local_user');
  }

  String get _patientInitial {
    if (widget.patientInitial != null && widget.patientInitial!.isNotEmpty) {
      return widget.patientInitial!;
    }
    if (widget.patientName != null && widget.patientName!.isNotEmpty) {
      return widget.patientName![0].toUpperCase();
    }
    return 'P';
  }

  void _navigateToPatientProfile() {
    final pid = _effectivePatientId;
    if (!widget.isDoctorPOV || pid.isEmpty) return;
    final isPartnerAdmin =
        (widget.patientName?.toLowerCase().contains('admin') == true) ||
        (widget.patientId?.toLowerCase().contains('admin') == true);
    if (isPartnerAdmin) return;
    debugPrint('==============================');
    debugPrint('PATIENT ID = $pid');
    debugPrint('patientName = ${widget.patientName}');
    debugPrint('patientNorm = $_patientNorm');
    debugPrint('==============================');
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PatientProfilePage(
          patientId: pid,
          initialName: widget.patientName,
          initialNorm: _patientNorm,
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _messagesStream = ChatService().getMessagesStream(_effectiveChatId);

    // Inisialisasi presence real-time untuk POV Dokter maupun POV Pasien
    if (widget.isDoctorPOV) {
      final targetPatientId = _effectivePatientId;
      if (targetPatientId.isNotEmpty) {
        PatientPresenceService().startListeningPatient(targetPatientId);

        // Ambil NORM pasien untuk ditampilkan di AppBar
        FirebaseFirestore.instance
            .collection('users')
            .doc(targetPatientId)
            .get()
            .then((doc) {
          if (mounted) {
            setState(() {
              _patientNorm = doc.data()?['norm']?.toString() ?? '';
            });
          }
        }).catchError((_) {});
      }
    } else {
      final patientUid = _effectivePatientId;
      if (patientUid.isNotEmpty) {
        PatientPresenceService().setOnline(
          patientUid,
          patientName:
              UserService().currentUser?.name ?? widget.patientName ?? '',
        );
      }
    }

    // Inisialisasi status konsultasi awal dari initialStatus atau metadata cache ChatService
    final found = ChatService().conversations.firstWhere(
      (c) => c.chatId == _effectiveChatId,
      orElse: () => ChatService().patientConversations.firstWhere(
        (c) => c.chatId == _effectiveChatId,
        orElse: () => ConversationSummary.empty,
      ),
    );
    if (widget.initialStatus != null && widget.initialStatus!.isNotEmpty) {
      _consultationStatus = widget.initialStatus!;
    } else if (found.chatId.isNotEmpty) {
      _consultationStatus = found.consultationStatus;
    } else {
      _consultationStatus = 'unread';
    }
    if (found.chatId.isNotEmpty) {
      _chatStatus = found.status;
      _currentSessionId = found.sessionId;
      _fallbackChatUpdatedAt = found.updatedAt;
    }
    if (_consultationStatus == 'completed') {
      _chatStatus = 'closed';
    }

    // 1. Tandai pesan sebagai sudah dibaca sesuai peran pengguna saat ini
    _markCurrentConversationAsRead();

    // 2. Dengarkan pembaruan status konsultasi dari dokumen induk chat di Firestore
    try {
      _chatMetaSubscription = FirebaseFirestore.instance
          .collection('chats')
          .doc(_effectiveChatId)
          .snapshots(includeMetadataChanges: true)
          .listen((snap) {
        if (snap.exists && mounted) {
          final data = snap.data();
          final status = (data?['consultationStatus'] ??
                  data?['consultation_status'] ??
                  data?['status'])
              ?.toString()
              .toLowerCase()
              .trim();
          String nextConsultationStatus = _consultationStatus;
          if (status != null &&
              (status == 'unread' ||
                  status == 'active' ||
                  status == 'completed' ||
                  status == 'closed' ||
                  status == 'selesai' ||
                  status == 'aktif' ||
                  status == 'belum dibaca')) {
            nextConsultationStatus = (status == 'selesai' || status == 'closed')
                ? 'completed'
                : (status == 'aktif'
                    ? 'active'
                    : (status == 'belum dibaca' ? 'unread' : status));
          }

          final rawChatStatus =
              data?['status']?.toString().toLowerCase().trim() ?? '';
          final nextChatStatus = (rawChatStatus == 'closed' ||
                  rawChatStatus == 'completed' ||
                  rawChatStatus == 'selesai' ||
                  nextConsultationStatus == 'completed')
              ? 'closed'
              : 'active';
          final nextSessionId = data?['sessionId']?.toString() ?? _currentSessionId;
          final nextUpdatedAt = PresenceFormatter.parseTimestamp(
            data?['latestTimestamp'] ?? data?['updatedAt'],
          );

          if (_consultationStatus != nextConsultationStatus ||
              _chatStatus != nextChatStatus ||
              _currentSessionId != nextSessionId ||
              (nextUpdatedAt != null && nextUpdatedAt != _fallbackChatUpdatedAt)) {
            setState(() {
              _consultationStatus = nextConsultationStatus;
              _chatStatus = nextChatStatus;
              _currentSessionId = nextSessionId;
              if (nextUpdatedAt != null) {
                _fallbackChatUpdatedAt = nextUpdatedAt;
              }
            });
          }
        }
      });
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.inactive) {
      if (widget.isDoctorPOV) {
        final doctorUid = UserService().currentUser?.uid ?? widget.doctor.id;
        if (doctorUid.isNotEmpty) {
          DoctorPresenceService().setOffline(doctorUid);
        }
      } else {
        final patientUid = _effectivePatientId;
        if (patientUid.isNotEmpty) {
          PatientPresenceService().setOffline(patientUid);
        }
      }
    } else if (state == AppLifecycleState.resumed) {
      if (widget.isDoctorPOV) {
        final doctorUid = UserService().currentUser?.uid ?? widget.doctor.id;
        if (doctorUid.isNotEmpty) {
          DoctorPresenceService().setOnline(
            doctorUid,
            doctorId: widget.doctor.id,
          );
        }
      } else {
        final patientUid = _effectivePatientId;
        if (patientUid.isNotEmpty) {
          PatientPresenceService().setOnline(
            patientUid,
            patientName:
                UserService().currentUser?.name ?? widget.patientName ?? '',
          );
        }
      }
    }
  }

  void _markCurrentConversationAsRead() {
    if (widget.isDoctorPOV) {
      ChatService().markConversationAsRead(_effectiveChatId);
    } else {
      final patientUid = widget.patientId ??
          (UserService().currentUser?.uid ?? 'local_user');
      ChatService().markConversationAsReadByPatient(
        _effectiveChatId,
        patientUid,
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.isDoctorPOV) {
      ChatService().markConversationAsRead(_effectiveChatId);
      PatientPresenceService().stopListeningPatient(_effectivePatientId);
    }
    _chatMetaSubscription?.cancel();
    _textController.dispose();
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _handleSendMessage() async {
    final currentMessages = ChatService().getMessages(_effectiveChatId);
    if (!ChatService.canSendMessage(
      messages: currentMessages,
      isDoctorPOV: widget.isDoctorPOV,
      activeSessionId: _currentSessionId,
      isClosed: _chatStatus == 'closed',
    )) {
      _focusNode.unfocus();
      FocusManager.instance.primaryFocus?.unfocus();
      return;
    }

    final text = _textController.text.trim();
    if (text.isEmpty) return;

    _textController.clear();

    // ── KONDISI 1: PENGIRIMAN PESAN DALAM POV DOKTER ────────────────────────
    if (widget.isDoctorPOV) {
      final doctorUid = UserService().currentUser?.uid ?? widget.doctor.uid;
      final targetPatientId = widget.patientId ??
          (_effectiveChatId.startsWith('chat_${widget.doctor.uid}_')
              ? _effectiveChatId.substring('chat_${widget.doctor.uid}_'.length)
              : '');

      final msgId = 'msg_${DateTime.now().millisecondsSinceEpoch}';
      setState(() {
        _consultationStatus = 'active';
      });

      _scrollToBottom();
      _focusNode.unfocus();
      FocusManager.instance.primaryFocus?.unfocus();

      // Simpan langsung ke Cloud Firestore chats/{chatId}/messages
      await ChatService().sendMessage(
        chatId: _effectiveChatId,
        text: text,
        isFromDoctor: true,
        messageId: msgId,
        senderId: doctorUid,
        receiverId: targetPatientId,
        patientName: widget.patientName ?? '',
        patientId: targetPatientId,
        doctorId: doctorUid,
        doctorName: widget.doctor.name,
        doctorSpecialist: widget.doctor.specialist,
        doctorImageUrl: _liveDoctorImageUrl,
      );
      return;
    }

    // ── KONDISI 2: PENGIRIMAN PESAN DALAM POV PASIEN / ADMIN ────────────────
    final currentUser = UserService().currentUser;
    final isAdmin = currentUser?.isAdmin == true;
    final patientUid = _effectivePatientId;
    final patientName = widget.patientName ??
        (currentUser?.name.isNotEmpty == true
            ? (isAdmin ? 'Admin (${currentUser!.name})' : currentUser!.name)
            : (isAdmin ? 'Admin Osteo' : 'Pasien'));
    final senderRole = isAdmin ? 'admin' : 'patient';
    final targetDoctorId = widget.doctor.uid;

    final msgId = 'msg_${DateTime.now().millisecondsSinceEpoch}';
    _scrollToBottom();
    _focusNode.unfocus();
    FocusManager.instance.primaryFocus?.unfocus();

    // Simpan pesan pasien/admin langsung ke Cloud Firestore chats/{chatId}/messages
    await ChatService().sendMessage(
      chatId: _effectiveChatId,
      text: text,
      isFromDoctor: false,
      messageId: msgId,
      senderId: patientUid,
      receiverId: targetDoctorId,
      patientName: patientName,
      patientId: patientUid,
      doctorId: targetDoctorId,
      doctorName: widget.doctor.name,
      doctorSpecialist: widget.doctor.specialist,
      doctorImageUrl: _liveDoctorImageUrl,
      senderRole: senderRole,
    );
  }

  String _formatDateSeparator(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final messageDay = DateTime(date.year, date.month, date.day);
    final diff = today.difference(messageDay).inDays;

    if (diff == 0) {
      return 'Hari ini';
    } else if (diff == 1) {
      return 'Kemarin';
    } else {
      const days = [
        'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'
      ];
      const months = [
        'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
        'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
      ];
      final dayName = days[date.weekday - 1];
      final monthName = months[date.month - 1];
      return '$dayName, ${date.day} $monthName ${date.year}';
    }
  }

  String _formatShortTime(DateTime dt) {
    final local = dt.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  List<Widget> _buildMessageItems(List<ChatMessage> messages) {
    final List<Widget> items = [];
    DateTime? lastDay;
    String? previousSessionId;
    DateTime? previousMsgDt;

    for (final msg in messages) {
      final msgDt = ChatService.resolveMessageDateTime(msg);
      final msgDay = DateTime(msgDt.year, msgDt.month, msgDt.day);
      final msgSession =
          (msg.sessionId != null && msg.sessionId!.isNotEmpty)
              ? msg.sessionId!
              : '__legacy__';

      if (previousSessionId != null && msgSession != previousSessionId) {
        items.add(SessionEndedSeparator(
          endTime: previousMsgDt != null ? _formatShortTime(previousMsgDt) : null,
        ));
        items.add(SessionStartedSeparator(
          startTime: _formatShortTime(msgDt),
        ));
      }

      if (lastDay == null || msgDay != lastDay) {
        items.add(ChatDateBadge(dateText: _formatDateSeparator(msgDt)));
        lastDay = msgDay;
      }

      items.add(
        ChatBubble(
          key: ValueKey(msg.id),
          message: msg,
          doctorAvatarUrl: _liveDoctorImageUrl,
          isDoctorPOV: widget.isDoctorPOV,
          patientInitial: _patientInitial,
        ),
      );

      previousSessionId = msgSession;
      previousMsgDt = msgDt;
    }

    if (messages.isNotEmpty && _chatStatus == 'closed') {
      items.add(SessionEndedSeparator(
        endTime: previousMsgDt != null ? _formatShortTime(previousMsgDt) : null,
      ));
    } else if (messages.isNotEmpty &&
        _chatStatus == 'active' &&
        _currentSessionId.isNotEmpty &&
        previousSessionId != null &&
        previousSessionId != _currentSessionId) {
      items.add(SessionEndedSeparator(
        endTime: previousMsgDt != null ? _formatShortTime(previousMsgDt) : null,
      ));
      items.add(const SessionStartedSeparator());
    }

    if (items.isEmpty) {
      items.add(const ChatDateBadge());
    }

    items.add(const ChatDividerNotice());
    items.add(const SizedBox(height: 8));
    return items;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: _buildAppBar(),
      body: SafeArea(
        child: StreamBuilder<List<ChatMessage>>(
          stream: _messagesStream,
          initialData: ChatService().getMessages(_effectiveChatId),
          builder: (context, snapshot) {
            final messages = snapshot.data ?? const <ChatMessage>[];
            final hasUnreadIncoming = messages.any(
              (m) => widget.isDoctorPOV
                  ? (!m.isFromDoctor && !m.isRead)
                  : (m.isFromDoctor && !m.isRead),
            );
            final effectiveIsClosed =
                widget.isReadOnly || _chatStatus == 'closed';
            final canSend = ChatService.canSendMessage(
              messages: messages,
              isDoctorPOV: widget.isDoctorPOV,
              activeSessionId: _currentSessionId,
              isClosed: effectiveIsClosed,
            );
            if (messages.length != _lastMessageCount) {
              _lastMessageCount = messages.length;
              _scrollToBottom();
            }
            if (hasUnreadIncoming) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _markCurrentConversationAsRead();
              });
            }
            if (!canSend && _focusNode.hasFocus) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _focusNode.unfocus();
                  FocusManager.instance.primaryFocus?.unfocus();
                }
              });
            }

            return Column(
              children: [
                // Area pesan chat yang dapat discroll (Realtime StreamBuilder Firestore)
                Expanded(
                  child: ListView(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 8),
                    children: _buildMessageItems(messages),
                  ),
                ),

                // Kolom input pesan dan tombol kirim (Turn-based & Status Closed)
                if (effectiveIsClosed) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF3C7),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                              color: Color(0xFFB45309),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                widget.isDoctorPOV || widget.isReadOnly
                                    ? 'Konsultasi telah selesai'
                                    : 'Konsultasi telah selesai. Terima kasih telah berkonsultasi.',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (!widget.isDoctorPOV && !widget.isReadOnly) ...[
                          const SizedBox(height: 10),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 40),
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                final newSessionId = await ChatService()
                                    .startNewSession(_effectiveChatId);
                                if (mounted) {
                                  setState(() {
                                    _chatStatus = 'active';
                                    _currentSessionId = newSessionId;
                                    _consultationStatus = 'active';
                                  });
                                }
                              },
                              icon: const Icon(
                                Icons.add_comment_rounded,
                                size: 17,
                              ),
                              label: const Text(
                                'Mulai Konsultasi Baru',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFF7C948),
                                foregroundColor: const Color(0xFF1E293B),
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  MessageInput(
                    controller: _textController,
                    focusNode: _focusNode,
                    isEnabled: false,
                    onSend: _handleSendMessage,
                    hintText: 'Konsultasi telah selesai',
                    disabledHintText: 'Konsultasi telah selesai',
                  ),
                ] else ...[
                  MessageInput(
                    controller: _textController,
                    focusNode: _focusNode,
                    isEnabled: canSend,
                    onSend: _handleSendMessage,
                    hintText: widget.isDoctorPOV
                        ? 'Ketik pesan balasan untuk ${widget.patientName ?? "pasien"}...'
                        : 'Type your message...',
                    disabledHintText: widget.isDoctorPOV
                        ? 'Menunggu pesan pasien...'
                        : "Waiting for doctor's reply...",
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  /// AppBar yang menampilkan identitas lawan bicara (Pasien di POV Dokter, atau Dokter di POV Pasien)
  PreferredSizeWidget _buildAppBar() {
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
    final actionMaxWidth = MediaQuery.sizeOf(context).width * 0.42;
    return AppBar(
      toolbarHeight: textScale > 1.0 ? 68.0 * textScale : 64,
      backgroundColor: Colors.white,
      elevation: 0,
      leading: IconButton(
        icon: const Icon(
          Icons.arrow_back_rounded,
          color: Color(0xFF1E293B),
          size: 24,
        ),
        onPressed: () => Navigator.pop(context),
      ),
      titleSpacing: 0,
      title: ListenableBuilder(
        listenable: Listenable.merge([
          DoctorPresenceService(),
          PatientPresenceService(),
        ]),
        builder: (context, _) {
          final isDoctorOnline =
              DoctorPresenceService().isOnline(_effectiveDoctorId);
          final isPatientOnline = PatientPresenceService().isOnline(
            _effectivePatientId,
            fallback: widget.isPatientOnline,
          );
          final isOnline =
              widget.isDoctorPOV ? isPatientOnline : isDoctorOnline;
          final DateTime? rawLastSeen = widget.isDoctorPOV
              ? (PatientPresenceService().getLastSeen(_effectivePatientId) ??
                  _fallbackChatUpdatedAt)
              : (DoctorPresenceService().getLastSeen(_effectiveDoctorId) ??
                  _fallbackChatUpdatedAt);

          final isPartnerAdmin = widget.isDoctorPOV &&
              ((widget.patientName?.toLowerCase().contains('admin') == true) ||
                  (widget.patientId?.toLowerCase().contains('admin') == true));

          return Row(
            children: [
              // ── AVATAR LAWAN BICARA ─────────────────────────────────────
              if (widget.isDoctorPOV)
                // Avatar Pasien atau Admin
                GestureDetector(
                  onTap: _navigateToPatientProfile,
                  child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isPartnerAdmin
                            ? const Color(0xFF6B21A8)
                            : const Color(0xFFF59E0B),
                      ),
                      child: Center(
                        child: isPartnerAdmin
                            ? const Icon(
                                Icons.shield_rounded,
                                size: 20,
                                color: Colors.white,
                              )
                            : Text(
                                _patientInitial,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: isPatientOnline
                              ? const Color(0xFF10B981)
                              : const Color(0xFF94A3B8),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                  ],
                  ),
                )
              else
                // Avatar Dokter (foto profil dokter)
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: const Color(0xFFF1F5F9),
                        border: Border.all(
                          color: const Color(0xFFE2E8F0),
                          width: 1,
                        ),
                      ),
                      child: ClipOval(
                        child: DoctorAvatarImage(
                          imageUrl: widget.doctor.imageUrl,
                          doctorId: _effectiveDoctorId,
                          width: 40,
                          height: 40,
                        ),
                      ),
                    ),
                    Positioned(
                      right: -1,
                      bottom: -1,
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: isDoctorOnline
                              ? const Color(0xFF10B981)
                              : const Color(0xFF94A3B8),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

              const SizedBox(width: 12),

              // ── NAMA & STATUS LAWAN BICARA ──────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        if (widget.isDoctorPOV)
                          Flexible(
                            child: GestureDetector(
                              onTap: _navigateToPatientProfile,
                              child: Text(
                                widget.patientName ?? 'Pasien',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E293B),
                                  letterSpacing: -0.2,
                                ),
                              ),
                            ),
                          )
                        else
                          Flexible(
                            child: Text(
                              widget.doctor.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1E293B),
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                        if (isPartnerAdmin) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3E8FF),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                  color: const Color(0xFFD8B4FE), width: 0.8),
                            ),
                            child: const Text(
                              'ADMIN',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF6B21A8),
                                letterSpacing: 0.4,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      widget.isDoctorPOV
                          ? (isPartnerAdmin
                              ? 'Administrator Osteo'
                              : 'Pasien OsteoCare')
                          : widget.doctor.specialist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    PresenceStatusRow(
                      isOnline: isOnline,
                      lastSeen: rawLastSeen,
                      dotSize: 6.5,
                      dotSpacing: 5,
                      onlineStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF10B981),
                      ),
                      lastSeenStyle: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    if (widget.isDoctorPOV && !isPartnerAdmin && _patientNorm.isNotEmpty) ...[
                      const SizedBox(height: 1),
                      Text(
                        'No. RM: $_patientNorm',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
      actions: [
        if (widget.isDoctorPOV &&
            !widget.isReadOnly &&
            _consultationStatus == 'active' &&
            _chatStatus != 'closed')
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: InkWell(
                onTap: _showCompleteConsultationDialog,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  constraints: BoxConstraints(maxWidth: actionMaxWidth),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFFF59E0B),
                      width: 1.1,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_outline_rounded,
                        size: 15,
                        color: Color(0xFFB45309),
                      ),
                      SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          'Selesaikan Konsultasi',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Dialog konfirmasi untuk menyelesaikan konsultasi aktif oleh dokter
  void _showCompleteConsultationDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Row(
          children: const [
            Icon(
              Icons.check_circle_rounded,
              color: Color(0xFFF59E0B),
              size: 24,
            ),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Selesaikan Konsultasi',
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1E293B),
                ),
              ),
            ),
          ],
        ),
        content: const Text(
          'Apakah konsultasi telah selesai?',
          style: TextStyle(
            fontSize: 13.5,
            color: Color(0xFF475569),
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(
              'Batal',
              style: TextStyle(
                color: Color(0xFF94A3B8),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF7C948),
              foregroundColor: const Color(0xFF1E293B),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              _showSoapFormBottomSheet();
            },
            child: const Text(
              'Lanjutkan',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  /// Menampilkan Form Ringkasan Konsultasi (SOAP) sebelum konsultasi ditutup
  void _showSoapFormBottomSheet() {
    final formKey = GlobalKey<FormState>();
    final subjectiveCtrl = TextEditingController();
    final objectiveCtrl = TextEditingController();
    final assessmentCtrl = TextEditingController();
    final planCtrl = TextEditingController();
    bool isSaving = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  14,
                  20,
                  MediaQuery.of(sheetCtx).viewInsets.bottom + 20,
                ),
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Ringkasan Konsultasi (SOAP)',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1E293B),
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Lengkapi catatan medis untuk ${widget.patientName ?? "pasien"} sebelum mengakhiri sesi.',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _buildSoapField(
                          controller: subjectiveCtrl,
                          label: 'Subjective (S)',
                          hint: 'Keluhan utama pasien',
                          maxLines: 2,
                        ),
                        const SizedBox(height: 12),
                        _buildSoapField(
                          controller: objectiveCtrl,
                          label: 'Objective (O)',
                          hint: 'Hasil observasi atau informasi yang didapat dokter',
                          maxLines: 2,
                        ),
                        const SizedBox(height: 12),
                        _buildSoapField(
                          controller: assessmentCtrl,
                          label: 'Assessment (A)',
                          hint: 'Diagnosis / Penilaian dokter',
                          maxLines: 2,
                        ),
                        const SizedBox(height: 12),
                        _buildSoapField(
                          controller: planCtrl,
                          label: 'Plan (P)',
                          hint: 'Edukasi, Saran, Obat (jika ada), Tindak lanjut',
                          maxLines: 3,
                        ),
                        const SizedBox(height: 20),
                        ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: double.infinity,
                            minHeight: 48,
                          ),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF7C948),
                              foregroundColor: const Color(0xFF1E293B),
                              elevation: 0,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                              ),
                            ),
                            onPressed: isSaving
                                ? null
                                : () async {
                                    if (!(formKey.currentState?.validate() ??
                                        false)) {
                                      return;
                                    }
                                    setSheetState(() => isSaving = true);
                                    final soap = SoapNote(
                                      subjective: subjectiveCtrl.text.trim(),
                                      objective: objectiveCtrl.text.trim(),
                                      assessment: assessmentCtrl.text.trim(),
                                      plan: planCtrl.text.trim(),
                                    );
                                    await ChatService().completeConsultation(
                                      _effectiveChatId,
                                      soap: soap,
                                    );
                                    if (sheetCtx.mounted) {
                                      Navigator.pop(sheetCtx);
                                    }
                                    if (mounted) {
                                      setState(() {
                                        _consultationStatus = 'completed';
                                        _chatStatus = 'closed';
                                      });
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: const Text(
                                            'Konsultasi telah selesai',
                                            style: TextStyle(
                                                fontWeight: FontWeight.w600),
                                          ),
                                          backgroundColor:
                                              const Color(0xFF1E293B),
                                          behavior: SnackBarBehavior.floating,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                        ),
                                      );
                                    }
                                  },
                            child: isSaving
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Color(0xFF1E293B),
                                    ),
                                  )
                                : const Text(
                                    'Simpan Ringkasan Konsultasi',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Helper field input konsisten untuk Form SOAP
  Widget _buildSoapField({
    required TextEditingController controller,
    required String label,
    required String hint,
    int maxLines = 2,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E293B),
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF1E293B),
          ),
          validator: (val) {
            if (val == null || val.trim().isEmpty) {
              return '$label wajib diisi';
            }
            return null;
          },
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: const TextStyle(
              fontSize: 12.5,
              color: Color(0xFF94A3B8),
            ),
            filled: true,
            fillColor: const Color(0xFFF8FAFC),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFF59E0B), width: 1.4),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: const BorderSide(color: Color(0xFFE11D48)),
            ),
          ),
        ),
      ],
    );
  }
}
