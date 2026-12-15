/// Source selection for picking a meal photo.
enum MealPhotoSource { camera, gallery }

/// Domain service contract for picking and compressing meal photos.
abstract interface class MealPhotoPicker {
  Future<String?> pickCompressedPhoto(MealPhotoSource source);
}
