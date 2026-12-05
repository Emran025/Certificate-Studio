import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

/// Reads the visible pixel at [position] from the design-only sampling boundary.
/// Transparent artwork is composited over [backdrop] before its color is
/// returned, matching the opaque certificate canvas behind the template.
Future<String?> sampleDesignerColor(
  RenderRepaintBoundary boundary,
  ui.Offset position, {
  ui.Color backdrop = const ui.Color(0xFFFFFFFF),
}) async {
  ui.Image? image;
  try {
    image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final size = boundary.size;
    if (bytes == null ||
        size.isEmpty ||
        image.width == 0 ||
        image.height == 0 ||
        !position.dx.isFinite ||
        !position.dy.isFinite ||
        position.dx < 0 ||
        position.dy < 0 ||
        position.dx >= size.width ||
        position.dy >= size.height) {
      return null;
    }

    final x = (position.dx / size.width * image.width).floor().clamp(
      0,
      image.width - 1,
    );
    final y = (position.dy / size.height * image.height).floor().clamp(
      0,
      image.height - 1,
    );
    final offset = (y * image.width + x) * 4;
    final alpha = bytes.getUint8(offset + 3);
    final backdropArgb = backdrop.toARGB32();
    final red = _compositeChannel(
      bytes.getUint8(offset),
      (backdropArgb >> 16) & 0xFF,
      alpha,
    );
    final green = _compositeChannel(
      bytes.getUint8(offset + 1),
      (backdropArgb >> 8) & 0xFF,
      alpha,
    );
    final blue = _compositeChannel(
      bytes.getUint8(offset + 2),
      backdropArgb & 0xFF,
      alpha,
    );
    final channels = [red, green, blue];
    return '#${channels.map((channel) => channel.toRadixString(16).padLeft(2, '0')).join().toUpperCase()}';
  } on Object {
    return null;
  } finally {
    image?.dispose();
  }
}

int _compositeChannel(int foreground, int background, int alpha) =>
    ((foreground * alpha + background * (255 - alpha)) / 255).round();
