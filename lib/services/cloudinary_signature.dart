import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config.dart';
import '../supabase_client.dart';

/// Parameters returned by the authenticated Supabase signing function.
class UploadSignature {
  final String cloudName;
  final String apiKey;
  final String uploadPreset;
  final String folder;
  final String resourceType;
  final String timestamp;
  final String signature;

  const UploadSignature({
    required this.cloudName,
    required this.apiKey,
    required this.uploadPreset,
    required this.folder,
    required this.resourceType,
    required this.timestamp,
    required this.signature,
  });

  factory UploadSignature.fromJson(Map<String, dynamic> json) {
    return UploadSignature(
      cloudName: json['cloudName'] as String,
      apiKey: json['apiKey'] as String,
      uploadPreset: json['uploadPreset'] as String,
      folder: json['folder'] as String,
      resourceType: json['resourceType'] as String? ?? 'image',
      timestamp: json['timestamp'] as String,
      signature: json['signature'] as String,
    );
  }
}

/// Ask the backend for a signed upload. The API secret never reaches the app.
Future<UploadSignature> fetchUploadSignature(
  String purpose,
  String resourceType, {
  http.Client? client,
  String? accessToken,
}) async {
  final token = accessToken ?? supabase.auth.currentSession?.accessToken;
  if (token == null || token.isEmpty) {
    throw Exception('Please sign in again before uploading.');
  }

  final response = await (client ?? http.Client()).post(
    Uri.parse('${AppConfig.supabaseUrl}/functions/v1/create-upload-signature'),
    headers: <String, String>{
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
      'apikey': AppConfig.supabaseAnonKey,
    },
    body: jsonEncode(<String, String>{
      'purpose': purpose,
      'resourceType': resourceType,
    }),
  ).timeout(const Duration(seconds: 30));

  if (response.statusCode != 200) {
    throw Exception(_errorMessage(response.body));
  }
  return UploadSignature.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
}

String _errorMessage(String body) {
  try {
    final decoded = jsonDecode(body) as Map<String, dynamic>;
    final error = decoded['error'];
    if (error is String) return error;
    if (error is Map && error['message'] is String) return error['message'] as String;
  } catch (_) {
    // non-JSON body
  }
  return 'Upload failed';
}
