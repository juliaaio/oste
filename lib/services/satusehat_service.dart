import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:oste/models/user_model.dart';
import 'package:oste/services/api_service.dart';

/// Hasil sinkronisasi identitas pasien ke SATUSEHAT Sandbox melalui FastAPI.
class SatuSehatSyncResult {
  final bool success;
  final String status; // 'synced' | 'failed'
  final String source; // 'existing' | 'created' | ''
  final String ihsNumber;
  final String errorType;
  final String message;

  const SatuSehatSyncResult({
    required this.success,
    required this.status,
    this.source = '',
    this.ihsNumber = '',
    this.errorType = '',
    this.message = '',
  });
}

/// Service klien Flutter untuk sinkronisasi Patient/IHS SATUSEHAT ke backend FastAPI.
///
/// Tidak pernah menyimpan Client Secret di Flutter; seluruh kredensial SATUSEHAT
/// dikelola oleh backend FastAPI melalui file `.env`.
class SatuSehatService {
  static final SatuSehatService _instance = SatuSehatService._internal();
  factory SatuSehatService() => _instance;
  SatuSehatService._internal();

  /// Sinkronkan identitas pasien ke FastAPI `/satusehat/patient/sync`.
  ///
  /// Hanya mengirim data identitas kependudukan (tidak mengirim skrining/konsultasi).
  Future<SatuSehatSyncResult> syncPatient(
    UserModel user, {
    http.Client? client,
    List<String>? baseUrlsOverride,
  }) async {
    final cleanNik = user.nik.trim();
    if (!RegExp(r'^\d{16}$').hasMatch(cleanNik)) {
      return const SatuSehatSyncResult(
        success: false,
        status: 'failed',
        errorType: 'validation_error',
        message: 'NIK wajib terdiri dari tepat 16 digit angka.',
      );
    }

    // Jika sudah memiliki Nomor IHS valid dengan status synced, jangan panggil ulang API.
    if (user.isSatuSehatSynced) {
      return SatuSehatSyncResult(
        success: true,
        status: 'synced',
        source: 'existing',
        ihsNumber: user.ihsNumber.trim(),
        message: 'Nomor IHS SATUSEHAT sudah tersinkronisasi.',
      );
    }

    final payload = <String, dynamic>{
      'uid': user.uid,
      'nik': cleanNik,
      'name': user.name.trim(),
      'gender': user.gender.trim(),
      'birth_date': user.birthDate.trim(),
      'birth_place': user.birthPlace.trim(),
      'phone': user.phone.trim(),
      'email': user.email.trim(),
      'address': user.address.trim(),
      'province': user.province.trim(),
      'city': user.city.trim(),
      'district': user.district.trim(),
      'village': user.village.trim(),
      'rt': user.rt.trim(),
      'rw': user.rw.trim(),
      'postal_code': user.postalCode.trim(),
      'marital_status': user.maritalStatus.trim(),
      'contact_name': user.contactName.trim(),
      'contact_phone': user.contactPhone.trim(),
    };

    final headers = const <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final body = json.encode(payload);
    final urls = baseUrlsOverride ?? ApiService.candidateBaseUrls;

    final httpClient = client ?? http.Client();
    final shouldCloseClient = client == null;

    try {
      http.Response? lastHttpErrorResponse;

      for (final base in urls) {
        final uri = Uri.parse('${base.replaceAll(RegExp(r'/+$'), '')}/satusehat/patient/sync');
        try {
          debugPrint('[SatuSehatService] POST $uri');
          final resp = await httpClient
              .post(uri, headers: headers, body: body)
              .timeout(const Duration(seconds: 15));

          if (resp.statusCode == 200 || resp.statusCode == 201) {
            final parsed = json.decode(resp.body) as Map<String, dynamic>;
            final ihs = parsed['ihs_number']?.toString().trim() ?? '';
            if (parsed['success'] == true && ihs.isNotEmpty) {
              return SatuSehatSyncResult(
                success: true,
                status: 'synced',
                source: parsed['source']?.toString() ?? '',
                ihsNumber: ihs,
                message: parsed['message']?.toString() ??
                    'Sinkronisasi SATUSEHAT berhasil.',
              );
            }
            return SatuSehatSyncResult(
              success: false,
              status: 'failed',
              errorType: parsed['error_type']?.toString() ?? 'api_error',
              message: parsed['detail']?.toString() ??
                  parsed['message']?.toString() ??
                  'Nomor IHS tidak ditemukan pada respons server.',
            );
          }

          // Server merespons HTTP error (validasi/Dukcapil/auth/API) — jangan coba URL lain
          lastHttpErrorResponse = resp;
          break;
        } catch (e) {
          debugPrint('[SatuSehatService] Gagal terhubung ke $uri: $e');
          continue;
        }
      }

      if (lastHttpErrorResponse != null) {
        try {
          final errJson =
              json.decode(lastHttpErrorResponse.body) as Map<String, dynamic>;
          return SatuSehatSyncResult(
            success: false,
            status: 'failed',
            errorType: errJson['error_type']?.toString() ?? 'api_error',
            message: errJson['detail']?.toString() ??
                errJson['message']?.toString() ??
                'Gagal sinkronisasi SATUSEHAT (HTTP ${lastHttpErrorResponse.statusCode}).',
          );
        } catch (_) {
          return SatuSehatSyncResult(
            success: false,
            status: 'failed',
            errorType: 'api_error',
            message:
                'Gagal sinkronisasi SATUSEHAT (HTTP ${lastHttpErrorResponse.statusCode}).',
          );
        }
      }

      return const SatuSehatSyncResult(
        success: false,
        status: 'failed',
        errorType: 'network_error',
        message:
            'Server FastAPI tidak terjangkau. Pastikan backend FastAPI aktif dan perangkat terhubung jaringan.',
      );
    } finally {
      if (shouldCloseClient) {
        httpClient.close();
      }
    }
  }
}
