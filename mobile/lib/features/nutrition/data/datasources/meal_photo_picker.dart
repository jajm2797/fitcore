import 'package:image_picker/image_picker.dart';

import '../../domain/services/meal_photo_picker.dart';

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
