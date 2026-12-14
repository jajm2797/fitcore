import 'package:image_picker/image_picker.dart';

/// Source selection for picking a meal photo.
enum MealPhotoSource { camera, gallery }

/// Abstraction over [ImagePicker] for compressed meal photo capture.
abstract interface class MealPhotoPicker {
  Future<String?> pickCompressedPhoto(MealPhotoSource source);
}

/// [ImagePicker] implementation compressing images to max 1280px at quality 80.
class ImagePickerMealPhotoPicker implements MealPhotoPicker {
  ImagePickerMealPhotoPicker({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<String?> pickCompressedPhoto(MealPhotoSource source) async {
    final xfile = await _picker.pickImage(
      source: source == MealPhotoSource.camera
          ? ImageSource.camera
          : ImageSource.gallery,
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 80,
    );
    return xfile?.path;
  }
}
