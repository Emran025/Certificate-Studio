import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:certificate_crypto/certificate_crypto.dart';
import 'package:image/image.dart' as img;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:zxing2/qrcode.dart';

import '../../domain/utils/certificate_field_geometry.dart';
import '../../domain/utils/certificate_field_layer_order.dart';
import '../../domain/utils/certificate_text_case.dart';

class CertificateArtifactRenderer {
  /// Appends the same portable verification record used by the PDF artifact
  /// to a PNG byte stream. PNG decoders ignore trailing bytes, while the
  /// verifier can recover the signed record when QR raster decoding fails.
  static List<int> appendEmbeddedRecord(
    List<int> artifactBytes,
    Map<String, dynamic> record,
  ) => [...artifactBytes, ...utf8.encode(_embeddedMarker(record))];

  /// Replaces the Flutter-painted QR with integer-pixel modules so export
  /// filtering cannot blur the verification code during rasterization.
  static List<int> redrawQrOnPng({
    required List<int> imageBytes,
    required Map<String, dynamic> record,
    required List<Map<String, Object?>> fields,
    required Map<String, Object?> template,
  }) {
    final canvas = img.decodeImage(Uint8List.fromList(imageBytes));
    if (canvas == null) return imageBytes;
    final sortedFields = _sortedFields(fields);
    Map<String, Object?>? qrField;
    var qrFieldIndex = -1;
    for (var index = 0; index < sortedFields.length; index++) {
      final field = sortedFields[index];
      if (_fieldIsVisible(field) && _isQrField(field)) {
        qrField = field;
        qrFieldIndex = index;
      }
    }
    if (qrField == null) return imageBytes;
    if (sortedFields.skip(qrFieldIndex + 1).any(_fieldIsVisible)) {
      return imageBytes;
    }

    final canvasWidth = _number(template['width'], 1000);
    final canvasHeight = _number(template['height'], 700);
    final position = _jsonMap(qrField['position_json']);
    final fieldX = _number(position['x'], 0);
    final fieldY = _number(position['y'], 0);
    final fieldWidth = _number(position['width'], 220);
    final fieldHeight = _number(position['height'], 220);
    final qrLogicalSize = math.max(
      1.0,
      math.min(fieldWidth, fieldHeight) - certificateQrFieldPadding,
    );
    final scaleX = canvas.width / canvasWidth;
    final scaleY = canvas.height / canvasHeight;
    final qrScale = math.min(scaleX, scaleY);
    _drawQr(
      canvas,
      encodeVerificationQrPayload(record),
      x: ((fieldX + (fieldWidth - qrLogicalSize) / 2) * scaleX).round(),
      y: ((fieldY + (fieldHeight - qrLogicalSize) / 2) * scaleY).round(),
      size: (qrLogicalSize * qrScale).floor(),
    );
    return img.encodePng(canvas);
  }

  /// Prepares the immutable background once per generation job. Rendering a
  /// certificate must remain pixel-compatible, but decoding and enhancing the
  /// same template for every record is unnecessary work.
  static List<int>? preparePdfBackground(
    List<int>? templateBytes, {
    double targetPixelRatio = 1,
    double? canvasWidth,
    double? canvasHeight,
  }) {
    if (templateBytes == null) return null;
    final source = img.decodeImage(Uint8List.fromList(templateBytes));
    if (source == null) return null;
    var scale = targetPixelRatio;
    if (canvasWidth != null && canvasHeight != null) {
      final containScale = math
          .min(canvasWidth / source.width, canvasHeight / source.height)
          .toDouble();
      scale *= containScale;
    }
    if (scale <= 1) return templateBytes;
    return _enhanceBackground(
      templateBytes,
      width: source.width,
      height: source.height,
      scale: scale,
    );
  }

  static Map<String, pw.Font> _decodePdfFonts(
    Map<String, List<int>> fontBytesByFamily,
  ) {
    final fonts = <String, pw.Font>{};
    for (final entry in fontBytesByFamily.entries) {
      try {
        fonts[entry.key] = pw.Font.ttf(
          ByteData.sublistView(Uint8List.fromList(entry.value)),
        );
      } on Object {
        // The requested family will safely resolve to the fallback font below.
      }
    }
    return fonts;
  }

  static Future<List<int>> renderPdf({
    required Map<String, dynamic> values,
    required List<Map<String, Object?>> fields,
    required Map<String, dynamic> record,
    required List<int>? templateBytes,
    required Map<String, Object?> template,
    required Map<String, List<int>> fontBytesByFamily,
    Map<String, List<int>> boldFontBytesByFamily = const {},
    List<int>? preparedBackgroundBytes,
  }) async {
    final document = pw.Document(title: 'Certificate');
    // A corrupt/unsupported imported font must never abort certificate
    // generation. Keep the bundled Cairo font as the guaranteed base font and
    // ignore only the invalid family, preserving every existing layout value.
    final fonts = _decodePdfFonts(fontBytesByFamily);
    if (fonts.isEmpty) {
      throw StateError('No usable certificate font is available');
    }
    final boldFonts = _decodePdfFonts(boldFontBytesByFamily);
    final defaultFont = fonts['Cairo'] ?? fonts.values.first;
    final defaultBoldFont = boldFonts['Cairo'] ?? defaultFont;
    final canvasWidth = _number(template['width'], 1000);
    final canvasHeight = _number(template['height'], 700);
    final dpi = _number(template['dpi'], 96);
    final enhancedBackground =
        preparedBackgroundBytes ??
        (templateBytes == null
            ? null
            : preparePdfBackground(
                templateBytes,
                targetPixelRatio: 300 / math.max(1.0, dpi),
                canvasWidth: canvasWidth,
                canvasHeight: canvasHeight,
              ));
    final background = enhancedBackground == null
        ? null
        : pw.MemoryImage(Uint8List.fromList(enhancedBackground));
    // Use the designer's logical canvas as the output page. The background is
    // contained within it, while fields keep their exact saved coordinates,
    // sizes, padding, and margins instead of being reprojected onto the image.
    final pageWidth = canvasWidth / dpi * 72;
    final pageHeight = canvasHeight / dpi * 72;
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(pageWidth, pageHeight),
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Stack(
          children: [
            if (background != null)
              pw.Positioned.fill(
                child: pw.Image(background, fit: pw.BoxFit.contain),
              ),
            for (final field in _sortedFields(fields))
              if (_fieldIsVisible(field))
                if (_isQrField(field))
                  _pdfQrField(
                    encodeVerificationQrPayload(record),
                    field,
                    canvasWidth,
                    canvasHeight,
                    pageWidth,
                    pageHeight,
                  )
                else
                  _pdfField(
                    values,
                    field,
                    canvasWidth,
                    canvasHeight,
                    pageWidth,
                    pageHeight,
                    fonts,
                    boldFonts,
                    defaultFont,
                    defaultBoldFont,
                  ),
            if (!fields.any(_isQrField))
              _pdfQrField(
                encodeVerificationQrPayload(record),
                null,
                canvasWidth,
                canvasHeight,
                pageWidth,
                pageHeight,
              ),
          ],
        ),
      ),
    );
    final bytes = await document.save();
    return [...bytes, ...utf8.encode(_embeddedMarker(record))];
  }

  static List<int> renderPng({
    required Map<String, dynamic> values,
    required List<Map<String, Object?>> fields,
    required Map<String, dynamic> record,
    required List<int>? templateBytes,
    required Map<String, Object?> template,
  }) {
    final designWidth = _number(template['width'], 1600);
    final designHeight = _number(template['height'], 1100);
    final logicalWidth = designWidth.round();
    final logicalHeight = designHeight.round();
    final sortedFields = _sortedFields(fields);
    final visibleQrFields = sortedFields
        .where((field) => _fieldIsVisible(field) && _isQrField(field))
        .toList();
    final hasQrField = fields.any(_isQrField);
    final fallbackQrLogicalSize = math
        .max(1.0, math.min(220.0, math.min(designWidth, designHeight) - 32))
        .toDouble();
    final visibleQrSizes = [
      for (final field in visibleQrFields)
        math
            .max(
              1.0,
              math.min(
                    _number(_jsonMap(field['position_json'])['width'], 220),
                    _number(_jsonMap(field['position_json'])['height'], 220),
                  ) -
                  certificateQrFieldPadding,
            )
            .toDouble(),
    ];
    final qrLogicalSize = visibleQrSizes.isEmpty
        ? (hasQrField ? null : fallbackQrLogicalSize)
        : visibleQrSizes.reduce((left, right) => math.min(left, right));
    final qrPayload = encodeVerificationQrPayload(record);
    var scale = 2.0;
    if (qrLogicalSize != null) {
      final qrMatrixWidth = Encoder.encode(
        qrPayload,
        ErrorCorrectionLevel.l,
      ).matrix!.width;
      const quietZoneModules = 8;
      const minimumPixelsPerModule = 3.0;
      final qrRequiredScale =
          (qrMatrixWidth + quietZoneModules) *
          minimumPixelsPerModule /
          qrLogicalSize;
      const maxImageSide = 6000.0;
      final maxPixelRatio = maxImageSide / math.max(designWidth, designHeight);
      if (qrRequiredScale > maxPixelRatio) {
        final minimumFieldSize =
            ((qrMatrixWidth + quietZoneModules) *
                        minimumPixelsPerModule /
                        maxPixelRatio +
                    certificateQrFieldPadding)
                .ceil();
        throw StateError(
          'QR code is too small for a scan-safe PNG export. Increase the QR '
          'field to at least $minimumFieldSize canvas units.',
        );
      }
      scale = math
          .min(math.max(2.0, qrRequiredScale), maxPixelRatio)
          .toDouble();
    }
    var canvas = img.Image(width: logicalWidth, height: logicalHeight);
    img.fill(canvas, color: img.ColorRgb8(250, 247, 240));
    final source = templateBytes == null
        ? null
        : img.decodeImage(Uint8List.fromList(templateBytes));
    if (source != null) {
      // Match the designer's BoxFit.contain behavior. The background is
      // centered inside the logical design canvas instead of being stretched
      // to the source image's raw pixel dimensions.
      final fitScale = math.min(
        logicalWidth / source.width,
        logicalHeight / source.height,
      );
      final fittedWidth = (source.width * fitScale).round();
      final fittedHeight = (source.height * fitScale).round();
      final fitted = img.copyResize(
        source,
        width: fittedWidth,
        height: fittedHeight,
        interpolation: img.Interpolation.cubic,
      );
      img.compositeImage(
        canvas,
        fitted,
        dstX: ((logicalWidth - fittedWidth) / 2).round(),
        dstY: ((logicalHeight - fittedHeight) / 2).round(),
      );
    }
    if (templateBytes == null) {
      img.drawRect(
        canvas,
        x1: 35,
        y1: 35,
        x2: canvas.width - 35,
        y2: canvas.height - 35,
        color: img.ColorRgb8(45, 93, 73),
        thickness: 8,
      );
    }
    // Render every element in the same logical coordinate space used by the
    // designer, then upscale the complete result without changing geometry.
    final targetWidth = (canvas.width * scale).round();
    final targetHeight = (canvas.height * scale).round();
    if (canvas.width != targetWidth || canvas.height != targetHeight) {
      canvas = img.copyResize(
        canvas,
        width: targetWidth,
        height: targetHeight,
        interpolation: img.Interpolation.cubic,
      );
    }
    final logicalScale = canvas.width / logicalWidth;
    for (final field in sortedFields) {
      if (!_fieldIsVisible(field)) continue;
      final position = _jsonMap(field['position_json']);
      final style = _jsonMap(field['style_json']);
      final isQrField = _isQrField(field);
      final logicalFieldWidth = _number(
        position['width'],
        isQrField ? 220 : 420,
      );
      final logicalFieldHeight = _number(
        position['height'],
        isQrField ? 220 : 64,
      );
      final x = (_number(position['x'], 0) * logicalScale).round();
      final y = (_number(position['y'], 0) * logicalScale).round();
      final fieldWidth = (logicalFieldWidth * logicalScale).round();
      final fieldHeight = (logicalFieldHeight * logicalScale).round();
      if (style['card_background_color'] is String) {
        img.fillRect(
          canvas,
          x1: x,
          y1: y,
          x2: x + fieldWidth - 1,
          y2: y + fieldHeight - 1,
          color: _imageColor(style['card_background_color'] as String),
        );
      }
      if (isQrField) {
        final qrFieldSize = math
            .max(
              1.0,
              math.min(logicalFieldWidth, logicalFieldHeight) -
                  certificateQrFieldPadding,
            )
            .toDouble();
        final qrSize = math
            .max(1, (qrFieldSize * logicalScale).round())
            .toInt();
        final qrX =
            (_number(position['x'], 0) +
                (logicalFieldWidth - qrFieldSize) / 2) *
            logicalScale;
        final qrY =
            (_number(position['y'], 0) +
                (logicalFieldHeight - qrFieldSize) / 2) *
            logicalScale;
        _drawQr(
          canvas,
          qrPayload,
          x: qrX.round(),
          y: qrY.round(),
          size: qrSize,
        );
        continue;
      }

      final text = applyCertificateTextCase(
        _fieldText(values, field),
        style['text_case']?.toString() ?? 'none',
      );
      if (text.isEmpty) continue;
      final font = _bitmapFont(_number(style['font_size'], 24) * logicalScale);
      final rawColor = style['color']?.toString() ?? '#20332B';
      final textIsTransparent = RegExp(
        r'^#?00[0-9a-fA-F]{6}$',
      ).hasMatch(rawColor);
      final color = _imageColor(rawColor);
      final maxLines = math
          .max(1, math.min(3, fieldHeight ~/ math.max(1, font.lineHeight)))
          .toInt();
      final textBackground = style['text_background_color'];
      _drawBitmapText(
        canvas: canvas,
        text: text,
        font: font,
        x: x,
        y: y,
        width: fieldWidth,
        height: fieldHeight,
        maxLines: maxLines,
        alignment: style['alignment']?.toString() ?? 'left',
        verticalAlignment: style['vertical_alignment']?.toString() ?? 'center',
        drawText: !textIsTransparent,
        color: color,
        underline: style['underline'] == true,
        strikethrough: style['strikethrough'] == true,
        backgroundColor: textBackground is String
            ? _imageColor(textBackground)
            : null,
      );
    }
    if (!hasQrField) {
      final qrSize = math
          .max(1, (fallbackQrLogicalSize * logicalScale).round())
          .toInt();
      _drawQr(
        canvas,
        qrPayload,
        x: canvas.width - qrSize - (32 * logicalScale).round(),
        y: canvas.height - qrSize - (32 * logicalScale).round(),
        size: qrSize,
      );
    }
    return [...img.encodePng(canvas), ...utf8.encode(_embeddedMarker(record))];
  }

  static List<Map<String, Object?>> _sortedFields(
    List<Map<String, Object?>> fields,
  ) => sortCertificateFieldsByLayerOrder(fields);

  static bool _isQrField(Map<String, Object?> field) =>
      _jsonMap(field['style_json'])['kind'] == 'qr';

  static List<int> _enhanceBackground(
    List<int> sourceBytes, {
    required int width,
    required int height,
    required double scale,
  }) {
    final source = img.decodeImage(Uint8List.fromList(sourceBytes));
    if (source == null || source.width <= 0 || source.height <= 0) {
      return sourceBytes;
    }
    // Avoid allocating very large intermediate bitmaps on Windows. The image
    // remains contained within the design canvas; the cap prevents a 4K/8K
    // template from freezing the UI during generation.
    const maxDimension = 6000;
    final requestedScale = math
        .min(scale, maxDimension / math.max(source.width, source.height))
        .clamp(1.0, scale);
    final targetWidth = (width * requestedScale).round();
    final targetHeight = (height * requestedScale).round();
    final fitScale = math.min(
      targetWidth / source.width,
      targetHeight / source.height,
    );
    final fittedWidth = (source.width * fitScale).round();
    final fittedHeight = (source.height * fitScale).round();
    final fitted = img.copyResize(
      source,
      width: fittedWidth,
      height: fittedHeight,
      interpolation: img.Interpolation.cubic,
    );
    final canvas = img.Image(width: targetWidth, height: targetHeight);
    img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
    img.compositeImage(
      canvas,
      fitted,
      dstX: ((targetWidth - fittedWidth) / 2).round(),
      dstY: ((targetHeight - fittedHeight) / 2).round(),
    );
    return img.encodePng(canvas);
  }

  static pw.Widget _pdfQrField(
    String payload,
    Map<String, Object?>? field,
    double canvasWidth,
    double canvasHeight,
    double pageWidth,
    double pageHeight,
  ) {
    if (field == null) {
      return pw.Positioned(
        right: 12,
        bottom: 12,
        child: _qrWidget(payload, 120),
      );
    }
    final position = _jsonMap(field['position_json']);
    final style = _jsonMap(field['style_json']);
    final x = _number(position['x'], 0) / canvasWidth * pageWidth;
    final y = _number(position['y'], 0) / canvasHeight * pageHeight;
    final width = _number(position['width'], 220) / canvasWidth * pageWidth;
    final height = _number(position['height'], 220) / canvasHeight * pageHeight;
    final qrSize = math
        .max(
          1.0,
          math.min(
            width - certificateQrFieldPadding / canvasWidth * pageWidth,
            height - certificateQrFieldPadding / canvasHeight * pageHeight,
          ),
        )
        .toDouble();
    return pw.Positioned(
      left: x,
      top: y,
      child: pw.SizedBox(
        width: width,
        height: height,
        child: pw.Container(
          color: style['card_background_color'] is String
              ? _pdfColor(style['card_background_color'] as String)
              : null,
          child: pw.Center(child: _qrWidget(payload, qrSize)),
        ),
      ),
    );
  }

  static pw.Widget _qrWidget(String payload, double size) {
    final matrix = Encoder.encode(payload, ErrorCorrectionLevel.l).matrix!;
    final count = matrix.width;
    const quietModules = 4;
    final module = size / (count + quietModules * 2);
    final totalSize = module * (count + quietModules * 2);
    return pw.Container(
      width: totalSize,
      height: totalSize,
      color: PdfColors.white,
      padding: pw.EdgeInsets.all(module * quietModules),
      child: pw.CustomPaint(
        size: PdfPoint(module * count, module * count),
        painter: (canvas, size) {
          canvas.setFillColor(PdfColors.black);
          for (var x = 0; x < count; x++) {
            for (var y = 0; y < count; y++) {
              if (matrix.get(x, y) == 1) {
                canvas.drawRect(
                  x * module,
                  size.y - (y + 1) * module,
                  module,
                  module,
                );
                canvas.fillPath();
              }
            }
          }
        },
      ),
    );
  }

  static void _drawQr(
    img.Image canvas,
    String payload, {
    required int x,
    required int y,
    required int size,
  }) {
    final matrix = Encoder.encode(payload, ErrorCorrectionLevel.l).matrix!;
    const quietModules = 4;
    final module = (size / (matrix.width + quietModules * 2)).floor().clamp(
      1,
      1000,
    );
    final totalSize = (matrix.width + quietModules * 2) * module;
    if (totalSize > canvas.width || totalSize > canvas.height) return;
    final originX = (x + (size - totalSize) / 2).round().clamp(
      0,
      canvas.width - totalSize,
    );
    final originY = (y + (size - totalSize) / 2).round().clamp(
      0,
      canvas.height - totalSize,
    );
    img.fillRect(
      canvas,
      x1: originX,
      y1: originY,
      x2: originX + totalSize - 1,
      y2: originY + totalSize - 1,
      color: img.ColorRgb8(255, 255, 255),
    );
    for (var row = 0; row < matrix.height; row++) {
      for (var col = 0; col < matrix.width; col++) {
        if (matrix.get(col, row) == 1) {
          final left = originX + (quietModules + col) * module;
          final top = originY + (quietModules + row) * module;
          img.fillRect(
            canvas,
            x1: left,
            y1: top,
            x2: left + module - 1,
            y2: top + module - 1,
            color: img.ColorRgb8(0, 0, 0),
          );
        }
      }
    }
  }

  static pw.Widget _pdfField(
    Map<String, dynamic> values,
    Map<String, Object?> field,
    double canvasWidth,
    double canvasHeight,
    double pageWidth,
    double pageHeight,
    Map<String, pw.Font> fonts,
    Map<String, pw.Font> boldFonts,
    pw.Font defaultFont,
    pw.Font defaultBoldFont,
  ) {
    final position = _jsonMap(field['position_json']);
    final style = _jsonMap(field['style_json']);
    final isBold = style['bold'] == true || style['font_weight'] == 'bold';
    final requestedFamily = style['font_family']?.toString().trim();
    final font = requestedFamily == null || requestedFamily.isEmpty
        ? defaultFont
        : fonts[requestedFamily] ?? defaultFont;
    final boldFont = requestedFamily == null || requestedFamily.isEmpty
        ? defaultBoldFont
        : boldFonts[requestedFamily] ??
              (identical(font, defaultFont) ? defaultBoldFont : font);
    final text = applyCertificateTextCase(
      _fieldText(values, field),
      style['text_case']?.toString() ?? 'none',
    );
    final x = _number(position['x'], 0) / canvasWidth * pageWidth;
    final y = _number(position['y'], 0) / canvasHeight * pageHeight;
    final width = _number(position['width'], 420) / canvasWidth * pageWidth;
    final height = _number(position['height'], 64) / canvasHeight * pageHeight;
    final alignment = switch (style['alignment']) {
      'center' => pw.TextAlign.center,
      'right' => pw.TextAlign.right,
      'justify' => pw.TextAlign.justify,
      _ => pw.TextAlign.left,
    };
    final boxAlignment = switch (style['vertical_alignment']) {
      'top' => switch (style['alignment']) {
        'center' => pw.Alignment.topCenter,
        'right' => pw.Alignment.topRight,
        _ => pw.Alignment.topLeft,
      },
      'bottom' => switch (style['alignment']) {
        'center' => pw.Alignment.bottomCenter,
        'right' => pw.Alignment.bottomRight,
        _ => pw.Alignment.bottomLeft,
      },
      _ => switch (style['alignment']) {
        'center' => pw.Alignment.center,
        'right' => pw.Alignment.centerRight,
        _ => pw.Alignment.centerLeft,
      },
    };
    // Keep an explicit designer direction authoritative. When it is left at
    // the default, detect common RTL scripts so multilingual fields lay out
    // naturally without changing their saved geometry.
    final direction = style['direction'] == 'rtl'
        ? pw.TextDirection.rtl
        : _containsRtl(text)
        ? pw.TextDirection.rtl
        : pw.TextDirection.ltr;
    final textStyle = pw.TextStyle(
      color: _pdfColor(style['color'] as String?),
      fontNormal: font,
      fontBold: boldFont,
      fontItalic: font,
      fontBoldItalic: boldFont,
      fontFallback: [
        if (isBold) defaultBoldFont,
        defaultFont,
        ...fonts.values.where((item) => item != font && item != defaultFont),
      ],
      fontSize: _number(style['font_size'], 24) / canvasWidth * pageWidth,
      fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
      fontStyle: style['italic'] == true
          ? pw.FontStyle.italic
          : pw.FontStyle.normal,
      decoration: _pdfTextDecoration(
        style['underline'] == true,
        style['strikethrough'] == true,
      ),
    );
    // The designer uses 10 logical canvas pixels of horizontal padding and at
    // most three clipped lines. Convert the padding from the same canvas scale.
    final fieldPadding = 10 / canvasWidth * pageWidth;
    return pw.Positioned(
      left: x,
      top: y,
      child: pw.SizedBox(
        width: width,
        height: height,
        child: pw.Container(
          color: style['card_background_color'] is String
              ? _pdfColor(style['card_background_color'] as String)
              : null,
          child: pw.Padding(
            padding: pw.EdgeInsets.symmetric(horizontal: fieldPadding),
            child: pw.Align(
              alignment: boxAlignment,
              child: pw.Container(
                color: style['text_background_color'] is String
                    ? _pdfColor(style['text_background_color'] as String)
                    : null,
                child: pw.Directionality(
                  textDirection: direction,
                  child: pw.Text(
                    _pdfText(text),
                    textAlign: alignment,
                    maxLines: 3,
                    overflow: pw.TextOverflow.clip,
                    style: textStyle,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static void _drawBitmapText({
    required img.Image canvas,
    required String text,
    required img.BitmapFont font,
    required int x,
    required int y,
    required int width,
    required int height,
    required int maxLines,
    required String alignment,
    required String verticalAlignment,
    required bool drawText,
    required img.Color color,
    required bool underline,
    required bool strikethrough,
    img.Color? backgroundColor,
  }) {
    final availableWidth = math.max(1, width).toInt();
    final lineHeight = math.max(1, font.lineHeight).toInt();
    final wrappedLines = <String>[];
    final paragraphLastLineIndices = <int>{};
    for (final paragraph in text.split('\n')) {
      final words = paragraph.trim().isEmpty
          ? const <String>[]
          : paragraph.trim().split(RegExp(r'\s+'));
      final lines = <String>[];
      var current = '';
      for (final word in words) {
        final candidate = current.isEmpty ? word : '$current $word';
        if (current.isNotEmpty &&
            _bitmapTextWidth(font, candidate) > availableWidth) {
          lines.add(current);
          current = word;
        } else {
          current = candidate;
        }
      }
      if (current.isNotEmpty || lines.isEmpty) lines.add(current);
      for (var index = 0; index < lines.length; index++) {
        if (wrappedLines.length >= maxLines) break;
        wrappedLines.add(lines[index]);
        if (index == lines.length - 1) {
          paragraphLastLineIndices.add(wrappedLines.length - 1);
        }
      }
      if (wrappedLines.length >= maxLines) break;
    }
    final textHeight = wrappedLines.length * lineHeight;
    final verticalOffset = switch (verticalAlignment) {
      'top' => 0,
      'bottom' => math.max(0, height - textHeight).toInt(),
      _ => math.max(0, (height - textHeight) ~/ 2).toInt(),
    };

    for (var index = 0; index < wrappedLines.length; index++) {
      final line = wrappedLines[index];
      final lineWidth = _bitmapTextWidth(font, line);
      final lineX = switch (alignment) {
        'center' => x + math.max(0, (availableWidth - lineWidth) ~/ 2).toInt(),
        'right' => x + math.max(0, availableWidth - lineWidth).toInt(),
        _ => x,
      };
      final lineY = y + verticalOffset + index * lineHeight;
      final shouldJustify =
          alignment == 'justify' && !paragraphLastLineIndices.contains(index);
      final decorationWidth = shouldJustify && line.contains(' ')
          ? availableWidth
          : lineWidth;
      if (backgroundColor != null && line.isNotEmpty && decorationWidth > 0) {
        final left = math.max(lineX, x);
        final right = math.min(
          lineX + decorationWidth - 1,
          x + availableWidth - 1,
        );
        final top = math.max(lineY, y);
        final bottom = math.min(
          lineY + lineHeight - 1,
          y + math.max(1, height) - 1,
        );
        if (right >= left &&
            bottom >= top &&
            right >= 0 &&
            bottom >= 0 &&
            left < canvas.width &&
            top < canvas.height) {
          img.fillRect(
            canvas,
            x1: left.clamp(0, canvas.width - 1).toInt(),
            y1: top.clamp(0, canvas.height - 1).toInt(),
            x2: right.clamp(0, canvas.width - 1).toInt(),
            y2: bottom.clamp(0, canvas.height - 1).toInt(),
            color: backgroundColor,
          );
        }
      }
      if (drawText && shouldJustify) {
        final lineWords = line
            .split(' ')
            .where((word) => word.isNotEmpty)
            .toList();
        final gaps = lineWords.length - 1;
        if (gaps > 0) {
          final spaceWidth = _bitmapTextWidth(font, ' ');
          final wordsWidth = lineWords.fold<int>(
            0,
            (total, word) => total + _bitmapTextWidth(font, word),
          );
          final extra = math
              .max(0, availableWidth - wordsWidth - spaceWidth * gaps)
              .toInt();
          var cursor = x;
          for (var wordIndex = 0; wordIndex < lineWords.length; wordIndex++) {
            final word = lineWords[wordIndex];
            img.drawString(
              canvas,
              word,
              font: font,
              x: cursor,
              y: lineY,
              color: color,
            );
            cursor += _bitmapTextWidth(font, word);
            if (wordIndex < gaps) {
              cursor += spaceWidth + extra ~/ gaps;
              if (wordIndex < extra % gaps) cursor++;
            }
          }
        } else {
          img.drawString(
            canvas,
            line,
            font: font,
            x: lineX,
            y: lineY,
            color: color,
          );
        }
      } else if (drawText) {
        img.drawString(
          canvas,
          line,
          font: font,
          x: lineX,
          y: lineY,
          color: color,
        );
      }
      if (drawText && underline) {
        final decorationY = lineY + font.base;
        img.drawLine(
          canvas,
          x1: lineX,
          y1: decorationY,
          x2: lineX + decorationWidth,
          y2: decorationY,
          color: color,
        );
      }
      if (drawText && strikethrough) {
        final decorationY = lineY + font.base ~/ 2;
        img.drawLine(
          canvas,
          x1: lineX,
          y1: decorationY,
          x2: lineX + decorationWidth,
          y2: decorationY,
          color: color,
        );
      }
    }
  }

  static int _bitmapTextWidth(img.BitmapFont font, String text) {
    var width = 0;
    var previous = 0;
    var hasPrevious = false;
    for (final codePoint in text.runes) {
      if (hasPrevious) {
        width += font.kernings[previous]?[codePoint] ?? 0;
      }
      width += font.characters[codePoint]?.xAdvance ?? font.base ~/ 2;
      previous = codePoint;
      hasPrevious = true;
    }
    return width;
  }

  static pw.TextDecoration _pdfTextDecoration(
    bool underline,
    bool strikethrough,
  ) {
    if (underline && strikethrough) {
      return pw.TextDecoration.combine([
        pw.TextDecoration.underline,
        pw.TextDecoration.lineThrough,
      ]);
    }
    if (underline) return pw.TextDecoration.underline;
    if (strikethrough) return pw.TextDecoration.lineThrough;
    return pw.TextDecoration.none;
  }

  static bool _fieldIsVisible(Map<String, Object?> field) =>
      _jsonMap(field['style_json'])['visible'] != false;

  static String _fieldText(
    Map<String, dynamic> values,
    Map<String, Object?> field,
  ) {
    final style = _jsonMap(field['style_json']);
    if (style['kind'] == 'static') {
      return style['text']?.toString() ?? '';
    }
    final className = field['class_name'] as String?;
    final source = field['source'] as String?;
    final sourceValue = _valueForKey(values, source);
    if (sourceValue != null && '$sourceValue'.isNotEmpty) {
      return '$sourceValue';
    }
    final classValue = _valueForKey(values, className);
    return classValue == null ? '' : '$classValue';
  }

  static dynamic _valueForKey(Map<String, dynamic> values, String? key) {
    if (key == null) return null;
    final exact = values[key];
    if (exact != null) return exact;
    final normalizedKey = _normalizeKey(key);
    for (final entry in values.entries) {
      if (_normalizeKey(entry.key) == normalizedKey) return entry.value;
    }
    return null;
  }

  static String _normalizeKey(String value) => value
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');

  static Map<String, dynamic> _jsonMap(Object? raw) {
    if (raw is! String || raw.isEmpty) return {};
    final value = jsonDecode(raw);
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  static double _number(Object? value, double fallback) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? fallback;

  static bool _containsRtl(String value) => RegExp(
    r'[\u0590-\u05FF\u0600-\u06FF\u0700-\u074F\u0750-\u077F\u0780-\u07BF\u07C0-\u07FF\u0800-\u083F\u0840-\u085F\u08A0-\u08FF\uFB1D-\uFB4F\uFB50-\uFDFF\uFE70-\uFEFF]',
  ).hasMatch(value);

  /// Keep the original Unicode string. The pdf package and the selected
  /// font handle shaping; pre-shaping into Arabic Presentation Forms can
  /// produce code points (for example U+FEF1) that Cairo does not contain.
  /// Keeping the source text also mirrors Word-style graceful fallback.
  static String _pdfText(String value) => value;

  static PdfColor _pdfColor(String? value) {
    final raw = value?.replaceFirst('#', '');
    if (raw == null || (raw.length != 6 && raw.length != 8)) {
      return PdfColors.black;
    }
    final parsed = int.tryParse(raw, radix: 16);
    if (parsed == null) return PdfColors.black;
    final rgb = raw.length == 8 ? parsed & 0xFFFFFF : parsed;
    final alpha = raw.length == 8 ? ((parsed >> 24) & 0xFF) / 255 : 1.0;
    return PdfColor(
      ((rgb >> 16) & 0xFF) / 255,
      ((rgb >> 8) & 0xFF) / 255,
      (rgb & 0xFF) / 255,
      alpha,
    );
  }

  static img.BitmapFont _bitmapFont(double size) {
    if (size >= 40) return img.arial48;
    if (size >= 28) return img.arial24;
    return img.arial14;
  }

  static img.Color _imageColor(String? value) {
    final hex = (value ?? '#20332B').replaceFirst('#', '');
    final normalized = hex.length == 6 ? hex : '20332B';
    return img.ColorRgb8(
      int.parse(normalized.substring(0, 2), radix: 16),
      int.parse(normalized.substring(2, 4), radix: 16),
      int.parse(normalized.substring(4, 6), radix: 16),
    );
  }

  /// Embeds the Flutter canvas snapshot as a single lossless image on the PDF
  /// page. Text and QR are intentionally not re-laid out by the PDF engine.
  static Future<List<int>> renderPdfFromPng({
    required List<int> imageBytes,
    required Map<String, dynamic> record,
    required Map<String, Object?> template,
  }) async {
    final canvasWidth = _number(template['width'], 1000);
    final canvasHeight = _number(template['height'], 700);
    final dpi = math.max(1.0, _number(template['dpi'], 96));
    final pageWidth = canvasWidth / dpi * 72;
    final pageHeight = canvasHeight / dpi * 72;
    final image = pw.MemoryImage(Uint8List.fromList(imageBytes));
    final document = pw.Document(title: 'Certificate');
    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(pageWidth, pageHeight),
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Stack(
          children: [
            pw.Positioned.fill(child: pw.Image(image, fit: pw.BoxFit.fill)),
          ],
        ),
      ),
    );
    return [...await document.save(), ...utf8.encode(_embeddedMarker(record))];
  }

  static String _embeddedMarker(Map<String, dynamic> record) =>
      'CSTUDIO_RECORD_V1:${base64UrlEncodeNoPadding(utf8.encode(canonicalJson(record)))}';
}
