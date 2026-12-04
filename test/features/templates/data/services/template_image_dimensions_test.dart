import 'package:certificate_studio/features/templates/data/services/template_image_dimensions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test('reads the intrinsic dimensions of a PNG background', () {
    final source = img.Image(width: 1600, height: 900);
    final dimensions = TemplateImageDimensions.fromBytes(img.encodePng(source));

    expect(dimensions.width, 1600);
    expect(dimensions.height, 900);
  });

  test('reads the intrinsic dimensions of a JPEG background', () {
    final source = img.Image(width: 1200, height: 1600);
    final dimensions = TemplateImageDimensions.fromBytes(img.encodeJpg(source));

    expect(dimensions.width, 1200);
    expect(dimensions.height, 1600);
  });

  test('rejects bytes that do not contain a supported image', () {
    expect(
      () => TemplateImageDimensions.fromBytes([0, 1, 2, 3]),
      throwsFormatException,
    );
  });
}
