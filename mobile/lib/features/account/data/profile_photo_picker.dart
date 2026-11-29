import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

/// Selected profile photo payload ready for client validation and preview.
class PickedProfilePhoto {
  const PickedProfilePhoto({required this.bytes, required this.filename});

  final Uint8List bytes;
  final String filename;

  String get extension {
    final dotIndex = filename.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == filename.length - 1) {
      return '';
    }
    return filename.substring(dotIndex + 1).toLowerCase();
  }
}

/// Client-side photo constraints aligned with `API_SPECS.md` (`POST /profile/photo`).
class ProfilePhotoValidation {
  const ProfilePhotoValidation._();

  static const int maxBytes = 2 * 1024 * 1024;
  static const Set<String> allowedExtensions = <String>{
    'jpg',
    'jpeg',
    'png',
    'webp',
  };

  /// Returns an Indonesian error message if invalid, or `null` when valid.
  static String? validate(PickedProfilePhoto photo) {
    if (photo.bytes.isEmpty) {
      return 'File foto tidak boleh kosong.';
    }
    if (!allowedExtensions.contains(photo.extension)) {
      return 'Format foto harus JPG, JPEG, PNG, atau WebP.';
    }
    if (photo.bytes.length > maxBytes) {
      return 'Ukuran foto maksimal 2 MB.';
    }
    return null;
  }
}

/// Abstraction over camera/gallery photo picking so widgets/controllers stay testable.
abstract class ProfilePhotoPicker {
  Future<PickedProfilePhoto?> pickFromCamera();
  Future<PickedProfilePhoto?> pickFromGallery();
}

class ImagePickerProfilePhotoPicker implements ProfilePhotoPicker {
  ImagePickerProfilePhotoPicker({ImagePicker? picker})
      : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  @override
  Future<PickedProfilePhoto?> pickFromCamera() =>
      _pick(ImageSource.camera);

  @override
  Future<PickedProfilePhoto?> pickFromGallery() =>
      _pick(ImageSource.gallery);

  Future<PickedProfilePhoto?> _pick(ImageSource source) async {
    final file = await _picker.pickImage(
      source: source,
      maxWidth: 2048,
      maxHeight: 2048,
      imageQuality: 90,
    );
    if (file == null) {
      return null;
    }
    final bytes = await file.readAsBytes();
    final name = file.name.trim().isNotEmpty ? file.name.trim() : 'photo.jpg';
    return PickedProfilePhoto(bytes: bytes, filename: name);
  }
}
