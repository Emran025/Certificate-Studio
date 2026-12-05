import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:certificate_crypto/certificate_crypto.dart';
import 'package:certificate_studio/features/certificates/domain/utils/certificate_field_geometry.dart';
import 'package:certificate_studio/features/certificates/presentation/widgets/certificate_canvas_visual.dart';
import 'package:certificate_studio/features/templates/data/services/template_image_dimensions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:zxing2/qrcode.dart';

void main() {
  testWidgets('renders Arabic text and QR on the template-sized canvas', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: CertificateCanvasExportView(
            values: {'recipient': 'سارة أحمد'},
            fields: [
              {
                'class_name': 'recipient',
                'source': 'recipient',
                'position_json': jsonEncode({
                  'x': 20,
                  'y': 20,
                  'width': 240,
                  'height': 60,
                }),
                'style_json': jsonEncode({
                  'kind': 'text',
                  'font_family': 'Cairo',
                  'font_size': 28,
                  'color': '#20332B',
                  'alignment': 'center',
                  'direction': 'rtl',
                }),
              },
              {
                'class_name': 'verification_qr',
                'source': '',
                'position_json': jsonEncode({
                  'x': 300,
                  'y': 20,
                  'width': 80,
                  'height': 80,
                }),
                'style_json': jsonEncode({'kind': 'qr'}),
              },
            ],
            record: {'certificate_id': 'test-certificate'},
            templateBytes: _backgroundPng(),
            template: {'width': 400, 'height': 200, 'dpi': 96},
            fontFamilies: const ['Cairo'],
          ),
        ),
      ),
    );

    final canvasFinder = find.byType(CertificateCanvasExportView);
    expect(tester.getSize(canvasFinder), const Size(400, 200));
    expect(find.text('سارة أحمد'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.contain);
    expect(
      tester.widget<Text>(find.text('سارة أحمد')).style?.decoration,
      TextDecoration.none,
    );

    final fields = tester
        .widgetList<CertificateCanvasField>(find.byType(CertificateCanvasField))
        .toList();
    expect(fields, hasLength(2));
    expect(fields.first.text, 'سارة أحمد');
    expect(fields.first.direction, TextDirection.rtl);
    expect(fields.last.qr, isTrue);
    expect(fields.last.qrPayload, contains('cstudio://verify/'));
    expect(find.byType(CertificateQrCode), findsOneWidget);

    final textPosition = tester.widget<Positioned>(
      find.ancestor(
        of: find.text('سارة أحمد'),
        matching: find.byType(Positioned),
      ),
    );
    expect(textPosition.left, 20);
    expect(textPosition.top, 20);
    expect(textPosition.width, 240);
    expect(textPosition.height, 60);
    expect(
      certificateCanvasText(
        values: {'Recipient Name': 'Sara'},
        source: 'recipient-name',
      ),
      'Sara',
    );
    expect(
      certificateCanvasText(values: const {}, source: 'recipient'),
      'recipient',
    );
    expect(
      certificateCanvasText(values: {'recipient': ''}, source: 'recipient'),
      '',
    );
    expect(
      certificateCanvasText(
        values: const {},
        source: 'recipient',
        staticText: 'Explicit label',
      ),
      'Explicit label',
    );
  });

  testWidgets('legacy field renderer remains available on the same interface', (
    tester,
  ) async {
    const field = CertificateCanvasField(
      text: 'legacy QR preview',
      fontFamily: 'Cairo',
      fontFamilies: ['Cairo'],
      fontSize: 28,
      color: '#20332B',
      alignment: 'left',
      direction: TextDirection.ltr,
      bold: false,
      italic: false,
      qr: true,
    );
    final legacy = const LegacyCertificateCanvasFieldRenderer().render(field);

    await tester.pumpWidget(MaterialApp(home: Center(child: legacy)));

    expect(find.byIcon(Icons.qr_code_2), findsOneWidget);
    expect(find.byType(CertificateQrCode), findsNothing);
    expect(
      const LegacyCertificateCanvasFieldRenderer(),
      isA<CertificateCanvasFieldRenderer>(),
    );
    expect(
      const FlutterCertificateCanvasFieldRenderer(),
      isA<CertificateCanvasFieldRenderer>(),
    );
  });

  testWidgets('uses the decoded background image for deterministic capture', (
    tester,
  ) async {
    late ui.Codec codec;
    late ui.Image background;
    await tester.runAsync(() async {
      codec = await ui.instantiateImageCodec(
        Uint8List.fromList(_backgroundPng()),
      );
      background = (await codec.getNextFrame()).image;
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: CertificateCanvasExportView(
            values: const {},
            fields: const [],
            record: const {},
            templateBytes: null,
            template: const {'width': 400, 'height': 200, 'dpi': 96},
            fontFamilies: const ['Cairo'],
            backgroundImage: background,
          ),
        ),
      ),
    );

    expect(find.byType(RawImage), findsOneWidget);
    expect(tester.widget<RawImage>(find.byType(RawImage)).fit, BoxFit.contain);
    await tester.pumpWidget(const SizedBox.shrink());
    background.dispose();
    codec.dispose();
  });

  testWidgets('captures the image-sized design as one edge-to-edge canvas', (
    tester,
  ) async {
    final source = img.Image(width: 4, height: 2);
    img.fill(source, color: img.ColorRgb8(21, 82, 126));
    final backgroundBytes = img.encodePng(source);
    final dimensions = TemplateImageDimensions.fromBytes(backgroundBytes);
    late ui.Codec codec;
    late ui.Image background;
    await tester.runAsync(() async {
      codec = await ui.instantiateImageCodec(
        Uint8List.fromList(backgroundBytes),
      );
      background = (await codec.getNextFrame()).image;
    });

    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: RepaintBoundary(
            key: boundaryKey,
            child: CertificateCanvasExportView(
              values: const {},
              fields: const [],
              record: const {},
              templateBytes: backgroundBytes,
              template: {
                'width': dimensions.width,
                'height': dimensions.height,
                'dpi': 300,
              },
              fontFamilies: const [],
              backgroundImage: background,
            ),
          ),
        ),
      ),
    );

    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(boundaryKey),
    );
    final captured = await tester.runAsync(
      () => boundary.toImage(pixelRatio: 1),
    );
    expect(captured, isNotNull);
    final image = captured!;
    expect(image.width, dimensions.width);
    expect(image.height, dimensions.height);
    final data = await tester.runAsync(
      () => image.toByteData(format: ui.ImageByteFormat.png),
    );
    expect(data, isNotNull);
    final decoded = img.decodeImage(
      data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    )!;
    for (final pixel in [
      decoded.getPixel(0, 0),
      decoded.getPixel(decoded.width - 1, decoded.height - 1),
    ]) {
      expect(pixel.r, 21);
      expect(pixel.g, 82);
      expect(pixel.b, 126);
    }

    image.dispose();
    await tester.pumpWidget(const SizedBox.shrink());
    background.dispose();
    codec.dispose();
  });

  test('raises output density only for a QR field that needs it', () {
    final record = <String, dynamic>{'certificate_id': 'certificate-1'};
    final matrixWidth = Encoder.encode(
      encodeVerificationQrPayload(record),
      ErrorCorrectionLevel.l,
    ).matrix!.width;
    final smallQr = <String, Object?>{
      'position_json': jsonEncode({'width': 30, 'height': 30}),
      'style_json': jsonEncode({'kind': 'qr'}),
    };
    final largeQr = <String, Object?>{
      'position_json': jsonEncode({'width': 500, 'height': 500}),
      'style_json': jsonEncode({'kind': 'qr'}),
    };

    expect(
      certificateCapturePixelRatio(
        templateDpi: 300,
        canvasWidth: 1000,
        canvasHeight: 700,
        fields: const [],
        record: record,
      ),
      1,
    );
    expect(
      certificateCapturePixelRatio(
        templateDpi: 300,
        canvasWidth: 1000,
        canvasHeight: 700,
        fields: [largeQr],
        record: record,
      ),
      1,
    );
    expect(
      () => certificateCapturePixelRatio(
        templateDpi: 300,
        canvasWidth: 1000,
        canvasHeight: 700,
        fields: [smallQr],
        record: record,
      ),
      throwsA(isA<StateError>()),
    );

    final minimumFieldSize = certificateMinimumQrFieldSize(
      matrixWidth: matrixWidth,
      canvasWidth: 1000,
      canvasHeight: 700,
    );
    final scanSafeQr = <String, Object?>{
      'position_json': jsonEncode({
        'width': minimumFieldSize,
        'height': minimumFieldSize,
      }),
      'style_json': jsonEncode({'kind': 'qr'}),
    };
    final pixelRatio = certificateCapturePixelRatio(
      templateDpi: 300,
      canvasWidth: 1000,
      canvasHeight: 700,
      fields: [scanSafeQr],
      record: record,
    );
    expect(
      (minimumFieldSize - certificateQrFieldPadding) *
          pixelRatio /
          (matrixWidth + certificateQrQuietZoneModules),
      greaterThanOrEqualTo(certificateQrMinimumPixelsPerModule),
    );
    expect(pixelRatio, lessThanOrEqualTo(certificateQrMaxImageSide / 1000));
  });
}

List<int> _backgroundPng() {
  final image = img.Image(width: 2, height: 2);
  img.fill(image, color: img.ColorRgb8(255, 0, 0));
  return img.encodePng(image);
}
