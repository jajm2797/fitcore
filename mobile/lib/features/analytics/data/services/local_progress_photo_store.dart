import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Stores compressed private progress photos strictly in the app's local documents directory.
/// Photos are never uploaded to any cloud storage.
abstract interface class ProgressPhotoLocalStore {
  Future<String?> captureAndSave({required bool fromCamera});
  Future<File?> resolveLocalFile(String fileName);
  Future<void> deleteLocalFile(String fileName);
}

/// Default [ProgressPhotoLocalStore] backed by [ImagePicker] and [getApplicationDocumentsDirectory].
class DeviceProgressPhotoLocalStore implements ProgressPhotoLocalStore {
  DeviceProgressPhotoLocalStore({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  Future<Directory> _photosDir() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}${Platform.pathSeparator}progress_photos');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  @override
  Future<String?> captureAndSave({required bool fromCamera}) async {
    final picked = await _picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      maxWidth: 1080,
      imageQuality: 80,
    );
    if (picked == null) return null;

    final dir = await _photosDir();
    final timestamp = DateTime.now().toUtc().millisecondsSinceEpoch;
    final fileName = 'progress_$timestamp.jpg';
    final destPath = '${dir.path}${Platform.pathSeparator}$fileName';
    await File(picked.path).copy(destPath);
    return fileName;
  }

  @override
  Future<File?> resolveLocalFile(String fileName) async {
    final sanitized = fileName.trim();
    if (sanitized.isEmpty ||
        sanitized.contains('/') ||
        sanitized.contains(r'\') ||
        sanitized.contains('..')) {
      return null;
    }
    final dir = await _photosDir();
    final file = File('${dir.path}${Platform.pathSeparator}$sanitized');
    if (await file.exists()) {
      return file;
    }
    return null;
  }

  @override
  Future<void> deleteLocalFile(String fileName) async {
    final file = await resolveLocalFile(fileName);
    if (file != null && await file.exists()) {
      await file.delete();
    }
  }
}
