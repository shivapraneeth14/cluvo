import 'dart:convert';

import 'package:cross_file/cross_file.dart';
import 'package:http/http.dart' as http;
import 'cloudinary_paths.dart';
import 'cloudinary_signature.dart';
import 'media_validator.dart';

Future<String> uploadToCloudinary(
  XFile image, {
  String? folder,
  http.Client? client,
  String? accessToken,
}) async {
  if (folder == null || folder.isEmpty) {
    throw Exception('Upload folder is required.');
  }
  final purpose = cloudinaryPurpose(folder);
  final signed = await fetchUploadSignature(
    purpose,
    'image',
    client: client,
    accessToken: accessToken,
  );

  final bytes = await image.readAsBytes();
  validateImageBytes(bytes, filename: image.name);

  final uri = Uri.parse(
    'https://api.cloudinary.com/v1_1/${signed.cloudName}/${signed.resourceType}/upload',
  );
  final request = http.MultipartRequest('POST', uri)
    ..files.add(
      http.MultipartFile.fromBytes('file', bytes, filename: image.name),
    )
    ..fields['api_key'] = signed.apiKey
    ..fields['timestamp'] = signed.timestamp
    ..fields['signature'] = signed.signature
    ..fields['folder'] = signed.folder
    ..fields['upload_preset'] = signed.uploadPreset;

  final response = await (client != null
          ? client.send(request)
          : request.send())
      .timeout(const Duration(seconds: 30));
  final body = await response.stream.bytesToString();
  final data = jsonDecode(body) as Map<String, dynamic>;

  if (response.statusCode != 200) {
    throw Exception(data['error']?['message'] ?? 'Upload failed');
  }

  return data['secure_url'] as String;
}
