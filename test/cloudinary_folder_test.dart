import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mobile/services/cloudinary.dart';

void main() {
  group('uploadToCloudinary folder', () {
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

    test('sends the avatars folder with the upload', () async {
      String? capturedBody;
      final client = MockClient((request) async {
        capturedBody = latin1.decode(request.bodyBytes);
        return http.Response(
          jsonEncode({'secure_url': 'https://res.cloudinary.com/test/image/upload/chigzo/avatars/a.png'}),
          200,
        );
      });

      final url = await uploadToCloudinary(
        image,
        folder: CloudinaryFolders.avatars,
        client: client,
      );

      expect(url, contains('chigzo/avatars/a.png'));
      expect(capturedBody, contains('name="folder"'));
      expect(capturedBody, contains('chigzo/avatars'));
      expect(capturedBody, contains('name="upload_preset"'));
    });

    test('omits the folder field when no folder is requested', () async {
      String? capturedBody;
      final client = MockClient((request) async {
        capturedBody = latin1.decode(request.bodyBytes);
        return http.Response(
          jsonEncode({'secure_url': 'https://res.cloudinary.com/test/image/upload/a.png'}),
          200,
        );
      });

      await uploadToCloudinary(image, client: client);

      expect(capturedBody, isNot(contains('name="folder"')));
    });
  });
}
