import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Pixel bounds of a supported template background image.
class TemplateImageDimensions {
  const TemplateImageDimensions({required this.width, required this.height});

  final int width;
  final int height;

  factory TemplateImageDimensions.fromBytes(List<int> bytes) {
    try {
      final data = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
      final decoder = img.findDecoderForData(data);
      final info = decoder?.startDecode(data);
      if (info == null || info.width <= 0 || info.height <= 0) {
        throw const FormatException(
          'Could not read template image dimensions.',
        );
      }
      return TemplateImageDimensions(width: info.width, height: info.height);
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('Could not read template image dimensions.');
    }
  }
}
