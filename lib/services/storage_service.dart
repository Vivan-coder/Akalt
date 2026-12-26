import 'dart:io';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:uuid/uuid.dart';

class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  /// Uploads to `{folder}/{userId}/...` and returns the public URL.
  Future<String> upload({
    required String folder,
    required String userId,
    required XFile file,
    required String contentType,
    void Function(double progress)? onProgress,
  }) async {
    final extension = contentType.startsWith('video/') ? 'mp4' : 'jpg';
    final ref = _storage.ref('$folder/$userId/${const Uuid().v4()}.$extension');
    final metadata = SettableMetadata(
      contentType: contentType,
      cacheControl: 'public,max-age=31536000',
    );
    final task = kIsWeb
        ? ref.putData(await file.readAsBytes(), metadata)
        : ref.putFile(File(file.path), metadata);
    if (onProgress != null) {
      task.snapshotEvents.listen((snapshot) {
        if (snapshot.totalBytes > 0) {
          onProgress(snapshot.bytesTransferred / snapshot.totalBytes);
        }
      }, onError: (_) {});
    }
    return (await task).ref.getDownloadURL();
  }

  Future<String> uploadImage(String folder, String userId, XFile file) =>
      upload(
        folder: folder,
        userId: userId,
        file: file,
        contentType: 'image/jpeg',
      );

  Future<void> deleteUrl(String url) async {
    if (url.isEmpty) return;
    try {
      await _storage.refFromURL(url).delete();
    } catch (e) {
      debugPrint('Could not delete file: $e');
    }
  }
}
