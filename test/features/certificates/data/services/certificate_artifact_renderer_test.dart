import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:certificate_crypto/certificate_crypto.dart';
import 'package:certificate_studio/features/certificates/data/services/certificate_artifact_renderer.dart';
import 'package:certificate_studio/features/verification/domain/certificate_qr_decoder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  test(
    'only enhances the background when its source resolution is insufficient',
    () {
      final source = img.Image(width: 20, height: 10);
      img.fill(source, color: img.ColorRgb8(220, 180, 40));
      final sourceBytes = img.encodePng(source);

      final prepared = CertificateArtifactRenderer.preparePdfBackground(
        sourceBytes,
        targetPixelRatio: 3,
        canvasWidth: 20,
        canvasHeight: 10,
      );
      final decoded = img.decodeImage(Uint8List.fromList(prepared!))!;

      expect(decoded.width, 60);
      expect(decoded.height, 30);
      for (final pixel in [
        decoded.getPixel(0, 0),
        decoded.getPixel(decoded.width - 1, 0),
        decoded.getPixel(0, decoded.height - 1),
        decoded.getPixel(decoded.width - 1, decoded.height - 1),
      ]) {
        expect(pixel.r, 220);
        expect(pixel.g, 180);
        expect(pixel.b, 40);
      }

      final alreadySharp = img.Image(width: 60, height: 30);
      img.fill(alreadySharp, color: img.ColorRgb8(220, 180, 40));
      final originalBytes = img.encodePng(alreadySharp);
      expect(
        CertificateArtifactRenderer.preparePdfBackground(
          originalBytes,
          targetPixelRatio: 3,
          canvasWidth: 20,
          canvasHeight: 10,
        ),
        same(originalBytes),
      );
    },
  );

  test('raster PDF preserves its embedded signed verification record', () async {
    final canvas = img.Image(width: 4, height: 3);
    img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
    final record = <String, dynamic>{
      'certificate_id': 'certificate-123',
      'signature': 'signed-payload',
      'fields': {'recipient': 'سارة أحمد'},
    };

    final pdfBytes = await CertificateArtifactRenderer.renderPdfFromPng(
      imageBytes: img.encodePng(canvas),
      record: record,
      template: {'width': 4, 'height': 3, 'dpi': 72},
    );
    final pdfText = latin1.decode(pdfBytes);
    final marker =
        'CSTUDIO_RECORD_V1:${base64UrlEncodeNoPadding(utf8.encode(canonicalJson(record)))}';

    expect(pdfText, startsWith('%PDF-'));
    expect(pdfText, endsWith(marker));
    expect(pdfText, isNot(contains('Verification hash:')));
  });

  test('redraws QR with hard pixel modules readable from the exported PNG', () {
    final canvas = img.Image(width: 600, height: 400);
    img.fill(canvas, color: img.ColorRgb8(20, 80, 120));
    final record = <String, dynamic>{'certificate_id': 'qr-test-record'};
    final fields = <Map<String, Object?>>[
      {
        'position_json': jsonEncode({
          'x': 20,
          'y': 5,
          'width': 80,
          'height': 80,
        }),
        'style_json': jsonEncode({'kind': 'qr'}),
      },
    ];

    final output = CertificateArtifactRenderer.redrawQrOnPng(
      imageBytes: img.encodePng(canvas),
      record: record,
      fields: fields,
      template: {'width': 150, 'height': 100, 'dpi': 96},
    );

    expect(decodeQrRecord(output)?['certificate_id'], 'qr-test-record');
  });

  test('keeps QR centered in a rectangular field and extractable from PNG', () {
    final background = img.Image(width: 300, height: 200);
    img.fill(background, color: img.ColorRgb8(255, 255, 255));
    final record = <String, dynamic>{
      'certificate_id': 'rectangular-qr-record',
      'signature': 'signed-record-for-qr-extraction',
    };
    final output = CertificateArtifactRenderer.renderPng(
      values: const {},
      fields: [
        {
          'position_json': jsonEncode({
            'x': 190,
            'y': 110,
            'width': 80,
            'height': 50,
          }),
          'style_json': jsonEncode({'kind': 'qr'}),
        },
      ],
      record: record,
      templateBytes: img.encodePng(background),
      template: const {'width': 300, 'height': 200},
    );

    final raster = img.decodeImage(Uint8List.fromList(output))!;
    var minX = raster.width;
    var minY = raster.height;
    var maxX = -1;
    var maxY = -1;
    for (var y = 0; y < raster.height; y++) {
      for (var x = 0; x < raster.width; x++) {
        final pixel = raster.getPixel(x, y);
        if (pixel.r < 32 && pixel.g < 32 && pixel.b < 32) {
          minX = x < minX ? x : minX;
          minY = y < minY ? y : minY;
          maxX = x > maxX ? x : maxX;
          maxY = y > maxY ? y : maxY;
        }
      }
    }
    final pixelScaleX = raster.width / 300;
    final pixelScaleY = raster.height / 200;
    expect(raster.width, greaterThan(600));
    expect(minX, greaterThanOrEqualTo((190 * pixelScaleX).floor()));
    expect(maxX, lessThan((270 * pixelScaleX).ceil()));
    expect(minY, greaterThanOrEqualTo((110 * pixelScaleY).floor()));
    expect(maxY, lessThan((160 * pixelScaleY).ceil()));
    expect(decodeQrRecord(output)?['certificate_id'], 'rectangular-qr-record');
  });

  test('renders bold fields with the bold Cairo font in PDF output', () async {
    final regularBytes = File(
      'assets/fonts/Cairo-Regular.ttf',
    ).readAsBytesSync();
    final boldBytes = File('assets/fonts/Cairo-Bold.ttf').readAsBytesSync();
    final record = <String, dynamic>{'certificate_id': 'bold-pdf-test'};
    final template = <String, Object?>{'width': 400, 'height': 200, 'dpi': 72};

    final normalPdf = await CertificateArtifactRenderer.renderPdf(
      values: const {'recipient': 'سارة'},
      fields: [
        {
          'source': 'recipient',
          'position_json': jsonEncode({
            'x': 20,
            'y': 20,
            'width': 200,
            'height': 60,
          }),
          'style_json': jsonEncode({'bold': false, 'font_family': 'Cairo'}),
        },
      ],
      record: record,
      templateBytes: null,
      template: template,
      fontBytesByFamily: {'Cairo': regularBytes},
      boldFontBytesByFamily: {'Cairo': boldBytes},
    );
    final boldPdf = await CertificateArtifactRenderer.renderPdf(
      values: const {'recipient': 'سارة'},
      fields: [
        {
          'source': 'recipient',
          'position_json': jsonEncode({
            'x': 20,
            'y': 20,
            'width': 200,
            'height': 60,
          }),
          'style_json': jsonEncode({'bold': true, 'font_family': 'Cairo'}),
        },
      ],
      record: record,
      templateBytes: null,
      template: template,
      fontBytesByFamily: {'Cairo': regularBytes},
      boldFontBytesByFamily: {'Cairo': boldBytes},
    );

    expect(boldPdf, isNot(equals(normalPdf)));
  });
}
