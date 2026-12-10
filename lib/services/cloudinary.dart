import 'package:cross_file/cross_file.dart';
import 'package:http/http.dart' as http;
import 'cloudinary_io.dart'
    if (dart.library.js_interop) 'cloudinary_web.dart'
    as impl;

/// Folder paths that already exist in the Cloudinary Media Library.
class CloudinaryFolders {
  static const String avatars = 'chigzo/avatars';
}

Future<String> uploadToCloudinary(
  XFile image, {
  String? folder,
  http.Client? client,
  String? accessToken,
}) => impl.uploadToCloudinary(
      image,
      folder: folder,
      client: client,
      accessToken: accessToken,
    );
