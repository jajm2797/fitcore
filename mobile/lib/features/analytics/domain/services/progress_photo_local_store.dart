import 'dart:io';

/// Port for storing compressed private progress photos strictly in the app's
/// local documents directory. Photos are never uploaded to cloud storage.
abstract interface class ProgressPhotoLocalStore {
  Future<String?> captureAndSave({required bool fromCamera});
  Future<File?> resolveLocalFile(String fileName);
  Future<void> deleteLocalFile(String fileName);
}
