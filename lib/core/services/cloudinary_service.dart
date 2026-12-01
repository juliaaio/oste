import 'dart:convert';

import 'package:cross_file/cross_file.dart';
import 'package:http/http.dart' as http;

class CloudinaryService {
  static const String cloudName = "nimj93ac";
  static const String uploadPreset = "osteo_upload";

  static Future<String?> uploadImage(XFile image) async {
    print("===== CLOUDINARY MASUK =====");

    try {
      final url = Uri.parse(
        "https://api.cloudinary.com/v1_1/$cloudName/image/upload",
      );

      print("URL : $url");

      final request = http.MultipartRequest("POST", url);

      request.fields["upload_preset"] = uploadPreset;

      final bytes = await image.readAsBytes();

      print("Bytes : ${bytes.length}");

      request.files.add(
        http.MultipartFile.fromBytes(
          "file",
          bytes,
          filename: image.name,
        ),
      );

      final response = await request.send();

      final body = await response.stream.bytesToString();

      print("Status : ${response.statusCode}");
      print("Body : $body");

      if (response.statusCode == 200) {
        final json = jsonDecode(body);
        return json["secure_url"] as String?;
      }

      return null;
    } catch (e, s) {
      print("Cloudinary Error: $e");
      print(s);
      return null;
    }
  }
}