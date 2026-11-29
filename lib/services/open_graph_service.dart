import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Model data untuk menampung metadata Open Graph dari sebuah halaman web.
class OpenGraphMetadata {
  final String? title;
  final String? description;
  final String? image;
  final String? siteName;
  final String url;

  const OpenGraphMetadata({
    required this.url,
    this.title,
    this.description,
    this.image,
    this.siteName,
  });

  bool get hasImage => image != null && image!.trim().isNotEmpty;
  bool get hasTitle => title != null && title!.trim().isNotEmpty;
  bool get hasDescription => description != null && description!.trim().isNotEmpty;

  bool get isEmpty => !hasImage && !hasTitle && !hasDescription;
  bool get isNotEmpty => !isEmpty;
}

/// Service untuk mengekstrak metadata Open Graph (og:image, og:title, og:description)
/// secara aman, cepat, dan bekerja lintas platform (Android, iOS, Web).
class OpenGraphService {
  static final OpenGraphService _instance = OpenGraphService._internal();
  factory OpenGraphService() => _instance;
  OpenGraphService._internal();

  /// Mengambil metadata Open Graph dari URL yang diberikan.
  /// Mengembalikan `null` jika URL tidak valid atau metadata tidak dapat diakses.
  Future<OpenGraphMetadata?> extractMetadata(String rawUrl) async {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    Uri? uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || (uri.scheme != 'http' && uri.scheme != 'https')) {
      // Coba tambahkan https:// jika belum ada skema
      uri = Uri.tryParse('https://$trimmed');
      if (uri == null || !uri.hasScheme) {
        return null;
      }
    }

    try {
      final response = await http
          .get(
            uri,
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
              'Accept':
                  'text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,*/*;q=0.8',
            },
          )
          .timeout(const Duration(seconds: 8));

      if (response.statusCode != 200 || response.body.isEmpty) {
        return null;
      }

      final html = response.body;

      // 1. Ekstraksi og:title (fallback ke <title>)
      String? title = _findMetaContent(html, 'og:title') ??
          _findMetaContent(html, 'twitter:title') ??
          _findTagContent(html, 'title');

      // 2. Ekstraksi og:description (fallback ke meta description)
      String? description = _findMetaContent(html, 'og:description') ??
          _findMetaContent(html, 'description') ??
          _findMetaContent(html, 'twitter:description');

      // 3. Ekstraksi og:image (fallback ke twitter:image)
      String? image = _findMetaContent(html, 'og:image') ??
          _findMetaContent(html, 'twitter:image') ??
          _findMetaContent(html, 'image');

      // 4. Ekstraksi nama situs / domain
      String? siteName = _findMetaContent(html, 'og:site_name');
      if (siteName == null || siteName.isEmpty) {
        siteName = deriveSiteName(uri);
      }

      // Normalisasi teks
      title = _cleanHtmlEntities(title);
      description = _cleanHtmlEntities(description);

      // Resolusi URL gambar jika relatif
      if (image != null && image.isNotEmpty) {
        final cleanImage = _cleanHtmlEntities(image);

        try {
          final imgUri = Uri.parse(cleanImage);

          if (!imgUri.hasScheme) {
            image = uri.resolveUri(imgUri).toString();
          } else {
            image = cleanImage;
          }
        } catch (_) {
          image = cleanImage;
        }
      }

      final meta = OpenGraphMetadata(
        url: uri.toString(),
        title: title,
        description: description,
        image: image,
        siteName: siteName,
      );

      return meta.isNotEmpty ? meta : null;
    } catch (e) {
      debugPrint('[OpenGraphService] Gagal mengambil metadata dari $rawUrl: $e');
      return null;
    }
  }

  /// Mencari nilai content dari tag <meta> berdasarkan property atau name
  static String? _findMetaContent(String html, String propertyName) {
    // Pola 1: property="og:..." content="..."
    final pattern1 = RegExp(
      '<meta[^>]+(?:property|name)=[\\"\'](?:og:)?$propertyName[\\"\'][^>]+content=[\\"\']([^\\"\']*)',
      caseSensitive: false,
    );
    var match = pattern1.firstMatch(html);
    if (match != null && match.group(1)?.trim().isNotEmpty == true) {
      return match.group(1)!.trim();
    }

    // Pola 2: content="..." property="og:..."
    final pattern2 = RegExp(
      '<meta[^>]+content=[\\"\']([^\\"\']*)[\\"\'][^>]+(?:property|name)=[\\"\'](?:og:)?$propertyName[\\"\']',
      caseSensitive: false,
    );
    match = pattern2.firstMatch(html);
    if (match != null && match.group(1)?.trim().isNotEmpty == true) {
      return match.group(1)!.trim();
    }

    return null;
  }

  /// Mencari isi konten dari tag tertutup seperti <title>...</title>
  static String? _findTagContent(String html, String tagName) {
    final pattern = RegExp(
      '<$tagName[^>]*>([^<]+)<\\/$tagName>',
      caseSensitive: false,
    );
    final match = pattern.firstMatch(html);
    if (match != null && match.group(1)?.trim().isNotEmpty == true) {
      return match.group(1)!.trim();
    }
    return null;
  }

  /// Membersihkan entity HTML umum (&amp;, &quot;, &#39;, &lt;, &gt;)
  static String _cleanHtmlEntities(String? text) {
  if (text == null) return '';

  return text
      .replaceAll('&quot;', '"')
      .replaceAll('&amp;', '&')
      .replaceAll('&#39;', "'")
      .replaceAll('&apos;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

  /// Menghasilkan nama sumber artikel yang bersih dari host URL
  static String deriveSiteName(Uri uri) {
    var host = uri.host.toLowerCase();
    if (host.startsWith('www.')) host = host.substring(4);
    if (host.contains('alodokter.com')) return 'Alodokter';
    if (host.contains('halodoc.com')) return 'Halodoc';
    if (host.contains('kemkes.go.id') || host.contains('kemenkes.go.id')) {
      return 'Kemenkes RI';
    }
    if (host.contains('hellosehat.com')) return 'Hello Sehat';
    if (host.contains('klikdokter.com')) return 'KlikDokter';
    if (host.contains('siloamhospitals.com')) return 'Siloam Hospitals';
    if (host.contains('rspondokindah.co.id')) return 'RSPI';
    if (host.contains('who.int')) return 'WHO';

    // Format umum: Domain capitalize
    final parts = host.split('.');
    if (parts.isNotEmpty && parts.first.isNotEmpty) {
      return parts.first[0].toUpperCase() + parts.first.substring(1);
    }
    return host;
  }
}
