import 'dart:async';
import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

/// Service terpadu untuk membuka galeri/kamera dan mengunggah gambar ke Firebase Storage.
/// Digunakan bersama oleh POV Admin untuk manajemen Foto Dokter dan Thumbnail Artikel.
class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  final FirebaseStorage _storage = FirebaseStorage.instance;
  final ImagePicker _picker = ImagePicker();

  /// Memilih gambar dari Galeri atau Kamera dengan kompresi dan resize otomatis
  Future<XFile?> pickImage({
    required ImageSource source,
    double maxWidth = 1280,
    double maxHeight = 1280,
    int imageQuality = 80,
  }) async {
    return await _picker.pickImage(
      source: source,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
    );
  }

  /// Memilih gambar khusus dari Galeri
  Future<XFile?> pickFromGallery({
    double maxWidth = 1280,
    double maxHeight = 1280,
    int imageQuality = 80,
  }) async {
    return await pickImage(
      source: ImageSource.gallery,
      maxWidth: maxWidth,
      maxHeight: maxHeight,
      imageQuality: imageQuality,
    );
  }

  /// Mengunggah file gambar ke Firebase Storage dan mengembalikan Download URL murni.
  /// Memastikan data yang tersimpan di Firestore berupa URL resmi, bukan Base64/file lokal.
  Future<String> uploadImage({
    required String destinationFolder,
    required Uint8List bytes,
    String? filePath,
  }) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final cleanFolder = destinationFolder.replaceAll(RegExp(r'[^a-zA-Z0-9_/]'), '');
    final storagePath = '$cleanFolder/${timestamp}_img.jpg';
    final storageRef = _storage.ref().child(storagePath);

    final metadata = SettableMetadata(
      contentType: 'image/jpeg',
      cacheControl: 'public, max-age=31536000',
    );

    // 1. Tentukan strategi upload tunggal (tanpa upload ganda)
    UploadTask uploadTask;
    if (!kIsWeb && filePath != null && File(filePath).existsSync()) {
      debugPrint('[StorageService] Mulai upload via putFile: $filePath');
      uploadTask = storageRef.putFile(File(filePath), metadata);
    } else {
      debugPrint('[StorageService] Mulai upload via putData (${bytes.length} bytes)');
      uploadTask = storageRef.putData(bytes, metadata);
    }

    // 2. Tunggu upload selesai sepenuhnya (TaskSnapshot) dengan timeout wajar 120 detik
    debugPrint('[StorageService] Menunggu proses upload ke Firebase Storage...');
    final snapshot = await uploadTask.timeout(
      const Duration(seconds: 120),
      onTimeout: () {
        uploadTask.cancel();
        throw TimeoutException(
            'Batas waktu unggah foto ke Firebase Storage tercapai (timeout 120 detik). Mohon periksa koneksi internet Anda.');
      },
    );

    debugPrint(
        '[StorageService] Upload selesai dengan state: ${snapshot.state} (${snapshot.bytesTransferred}/${snapshot.totalBytes} bytes).');

    // 3. Pastikan snapshot sukses sebelum mengambil downloadURL
    if (snapshot.state != TaskState.success) {
      throw Exception('Upload foto gagal dengan status: ${snapshot.state}');
    }

    // 4. Ambil Download URL murni dari referensi storage
    debugPrint('[StorageService] Mengambil downloadURL...');
    final downloadUrl = await snapshot.ref.getDownloadURL().timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        throw TimeoutException(
            'Batas waktu pengambilan URL gambar dari Firebase Storage tercapai (timeout 30 detik).');
      },
    );

    if (downloadUrl.isEmpty) {
      throw Exception('Gagal mendapatkan Download URL dari Firebase Storage.');
    }

    debugPrint('[StorageService] DownloadURL berhasil didapatkan: $downloadUrl');
    return downloadUrl;
  }
}
