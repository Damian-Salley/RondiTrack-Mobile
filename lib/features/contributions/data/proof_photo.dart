import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as image;
import 'package:image_picker/image_picker.dart';

abstract interface class ProofPicker {
  Future<Uint8List?> pick({required bool camera});
}

class NativeProofPicker implements ProofPicker {
  @override
  Future<Uint8List?> pick({required bool camera}) async {
    final photo = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
    );
    return await photo?.readAsBytes();
  }
}

Future<Uint8List> prepareProof(Uint8List bytes) =>
    Isolate.run(() => encodeProof(bytes));

Uint8List encodeProof(Uint8List bytes) {
  final decoded = image.decodeImage(bytes);
  if (decoded == null) throw const FormatException('Choose a readable photo.');
  var photo = image.bakeOrientation(decoded);
  const maxSide = 1600;
  if (photo.width > maxSide || photo.height > maxSide) {
    photo = photo.width >= photo.height
        ? image.copyResize(photo, width: maxSide)
        : image.copyResize(photo, height: maxSide);
  }
  // The JPEG encoder copies EXIF unless we clear it after orientation.
  photo.exif.clear();
  for (final quality in [88, 75, 60, 45]) {
    final jpeg = image.encodeJpg(photo, quality: quality);
    if (jpeg.length <= 5 * 1024 * 1024) return jpeg;
  }
  throw const FormatException('Choose a photo that fits under 5 MiB.');
}
