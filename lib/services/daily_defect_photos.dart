
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

// Longest side in pixels; keeps uploads small while staying sharp on screen
const int _maxSide = 1600;

/// Turns a picked photo into an upright JPEG with its longest side at most 1600 px.
/// Runs off the UI thread. Throws [FormatException] if the bytes are not an image.
Future<Uint8List> prepareDefectPhoto(Uint8List bytes) => compute(_resizeForUpload, bytes);

Uint8List _resizeForUpload(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) throw const FormatException('Not an image');
  // Applies the EXIF rotation so phone photos are not sideways
  final upright = img.bakeOrientation(decoded);
  final isLandscape = upright.width >= upright.height;
  final longest = isLandscape ? upright.width : upright.height;
  final resized = longest <= _maxSide
      ? upright
      : img.copyResize(
          upright,
          width: isLandscape ? _maxSide : null,
          height: isLandscape ? null : _maxSide,
        );
  return Uint8List.fromList(img.encodeJpg(resized, quality: 80));
}
