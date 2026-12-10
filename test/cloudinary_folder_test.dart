import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/services/cloudinary.dart';

void main() {
  group('signed uploadToCloudinary folder', () {
    late Directory tempDir;
    late XFile image;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('cloudinary_folder_test');
      final file = File('${tempDir.path}/avatar.png');
      await file.writeAsBytes(Uint8List.fromList(<int>[
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0, 0, 0, 0, 0,
      ]));
      image = XFile(file.path);
    });

    tearDown(() => tempDir.delete(recursive: true));

    MockClient signatureAndUploadClient(
      void Function(String body) onUpload, {
      String folder = 'chigzo/test/avatars',
    }) {
      return MockClient((request) async {
        if (request.url.path.contains('create-upload-signature')) {
          return http.Response(
            jsonEncode(<String, dynamic>{
              'cloudName': 'test',
              'apiKey': 'test-api-key',
              'uploadPreset': 'chigzo_test_preset',
              'folder': folder,
              'resourceType': 'image',
              'timestamp': '1700000000',
              'signature': 'test-signature',
            }),
            200,
          );
        }
        onUpload(latin1.decode(request.bodyBytes));
        return http.Response(
          jsonEncode(<String, dynamic>{
            'secure_url': 'https://res.cloudinary.com/test/image/upload/$folder/a.png',
          }),
          200,
        );
      });
    }

    test('uses the server-provided test folder and preset', () async {
      String? capturedBody;
      final client = signatureAndUploadClient((body) => capturedBody = body);

      final url = await uploadToCloudinary(
        image,
        folder: CloudinaryFolders.avatars,
        client: client,
        accessToken: 'test-jwt',
      );

      expect(url, contains('chigzo/test/avatars/a.png'));
      expect(capturedBody, contains('name="folder"'));
      expect(capturedBody, contains('chigzo/test/avatars'));
      expect(capturedBody, contains('name="upload_preset"'));
      expect(capturedBody, contains('chigzo_test_preset'));
      expect(capturedBody, contains('name="signature"'));
    });

    test('requires a folder so the purpose is unambiguous', () async {
      final client = signatureAndUploadClient((_) {});

      await expectLater(
        uploadToCloudinary(image, client: client, accessToken: 'test-jwt'),
        throwsA(isA<Exception>()),
      );
    });
  });
}
