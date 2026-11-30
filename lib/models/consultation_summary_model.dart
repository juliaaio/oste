import 'package:cloud_firestore/cloud_firestore.dart';

/// Model catatan klinis SOAP (Subjective, Objective, Assessment, Plan)
class SoapNote {
  final String subjective;
  final String objective;
  final String assessment;
  final String plan;

  const SoapNote({
    required this.subjective,
    required this.objective,
    required this.assessment,
    required this.plan,
  });

  bool get isValid =>
      subjective.trim().isNotEmpty &&
      objective.trim().isNotEmpty &&
      assessment.trim().isNotEmpty &&
      plan.trim().isNotEmpty;

  Map<String, dynamic> toMap() {
    return {
      'subjective': subjective,
      'objective': objective,
      'assessment': assessment,
      'plan': plan,
    };
  }

  factory SoapNote.fromMap(Map<String, dynamic> data) {
    return SoapNote(
      subjective: data['subjective']?.toString() ?? '',
      objective: data['objective']?.toString() ?? '',
      assessment: data['assessment']?.toString() ?? '',
      plan: data['plan']?.toString() ?? '',
    );
  }

  SoapNote copyWith({
    String? subjective,
    String? objective,
    String? assessment,
    String? plan,
  }) {
    return SoapNote(
      subjective: subjective ?? this.subjective,
      objective: objective ?? this.objective,
      assessment: assessment ?? this.assessment,
      plan: plan ?? this.plan,
    );
  }
}

/// Model ringkasan konsultasi dokter-pasien berbasis SOAP (single source of truth)
class ConsultationSummary {
  final String consultationId;
  final String doctorId;
  final String patientId;
  final DateTime? createdAt;
  final DateTime? completedAt;
  final String status;
  final SoapNote soap;
  final String chatId;
  final String sessionId;
  final String patientName;
  final String patientPhoto;
  final String doctorName;
  final String doctorSpecialist;
  final String doctorPhoto;
  final int messageCount;

  const ConsultationSummary({
    required this.consultationId,
    required this.doctorId,
    required this.patientId,
    this.createdAt,
    this.completedAt,
    this.status = 'Completed',
    required this.soap,
    required this.chatId,
    this.sessionId = '',
    this.patientName = '',
    this.patientPhoto = '',
    this.doctorName = '',
    this.doctorSpecialist = '',
    this.doctorPhoto = '',
    this.messageCount = 0,
  });

  /// Menghitung durasi konsultasi dalam format yang mudah dibaca
  String get durationLabel {
    if (createdAt == null || completedAt == null) return '-';
    final diff = completedAt!.difference(createdAt!);
    if (diff.isNegative) return '-';
    final minutes = diff.inMinutes;
    if (minutes < 1) return '< 1 menit';
    if (minutes < 60) return '$minutes menit';
    final hours = diff.inHours;
    final remMinutes = minutes % 60;
    return remMinutes > 0 ? '$hours jam $remMinutes menit' : '$hours jam';
  }

  Map<String, dynamic> toFirestore() {
    return {
      'consultationId': consultationId,
      'sessionId': sessionId.isNotEmpty ? sessionId : consultationId,
      'doctorId': doctorId,
      'patientId': patientId,
      'chatId': chatId,
      'status': status,
      'consultationStatus': 'completed',
      'soap': soap.toMap(),
      'diagnosis': soap.assessment,
      'summary': soap.assessment,
      'doctorNotes': soap.objective,
      'doctorRecommendation': soap.plan,
      'patientName': patientName,
      'patientPhoto': patientPhoto,
      'doctorName': doctorName,
      'doctorSpecialist': doctorSpecialist,
      'doctorPhoto': doctorPhoto,
      'messageCount': messageCount,
      'createdAt': createdAt != null
          ? Timestamp.fromDate(createdAt!)
          : FieldValue.serverTimestamp(),
      'completedAt': completedAt != null
          ? Timestamp.fromDate(completedAt!)
          : FieldValue.serverTimestamp(),
    };
  }

  factory ConsultationSummary.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    return ConsultationSummary.fromMap(doc.id, doc.data() ?? {});
  }

  factory ConsultationSummary.fromMap(String docId, Map<String, dynamic> data) {
    DateTime? parseDt(dynamic raw) {
      if (raw is Timestamp) return raw.toDate();
      if (raw is String) return DateTime.tryParse(raw);
      if (raw is DateTime) return raw;
      return null;
    }

    final rawSoap = data['soap'];
    final soap = rawSoap is Map<String, dynamic>
        ? SoapNote.fromMap(rawSoap)
        : SoapNote(
            subjective: data['summary']?.toString() ?? '',
            objective: data['doctorNotes']?.toString() ?? '',
            assessment: data['diagnosis']?.toString() ?? 'Konsultasi Selesai',
            plan: data['doctorRecommendation']?.toString() ?? '',
          );

    final id = (data['consultationId'] as String?)?.isNotEmpty == true
        ? data['consultationId'] as String
        : docId;

    return ConsultationSummary(
      consultationId: id,
      doctorId: data['doctorId']?.toString() ?? '',
      patientId: data['patientId']?.toString() ?? '',
      createdAt: parseDt(data['createdAt'] ?? data['startedAt']),
      completedAt: parseDt(data['completedAt'] ?? data['endedAt']),
      status: data['status']?.toString() ?? 'Completed',
      soap: soap,
      chatId: data['chatId']?.toString() ?? '',
      sessionId: data['sessionId']?.toString() ?? id,
      patientName: data['patientName']?.toString() ?? '',
      patientPhoto: data['patientPhoto']?.toString() ?? '',
      doctorName: data['doctorName']?.toString() ?? '',
      doctorSpecialist: data['doctorSpecialist']?.toString() ?? '',
      doctorPhoto:
          (data['doctorPhoto'] ?? data['doctorImageUrl'])?.toString() ?? '',
      messageCount: (data['messageCount'] as num?)?.toInt() ?? 0,
    );
  }

  ConsultationSummary copyWith({
    String? consultationId,
    String? doctorId,
    String? patientId,
    DateTime? createdAt,
    DateTime? completedAt,
    String? status,
    SoapNote? soap,
    String? chatId,
    String? sessionId,
    String? patientName,
    String? patientPhoto,
    String? doctorName,
    String? doctorSpecialist,
    String? doctorPhoto,
    int? messageCount,
  }) {
    return ConsultationSummary(
      consultationId: consultationId ?? this.consultationId,
      doctorId: doctorId ?? this.doctorId,
      patientId: patientId ?? this.patientId,
      createdAt: createdAt ?? this.createdAt,
      completedAt: completedAt ?? this.completedAt,
      status: status ?? this.status,
      soap: soap ?? this.soap,
      chatId: chatId ?? this.chatId,
      sessionId: sessionId ?? this.sessionId,
      patientName: patientName ?? this.patientName,
      patientPhoto: patientPhoto ?? this.patientPhoto,
      doctorName: doctorName ?? this.doctorName,
      doctorSpecialist: doctorSpecialist ?? this.doctorSpecialist,
      doctorPhoto: doctorPhoto ?? this.doctorPhoto,
      messageCount: messageCount ?? this.messageCount,
    );
  }
}
