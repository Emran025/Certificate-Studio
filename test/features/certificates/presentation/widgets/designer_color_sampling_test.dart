import 'dart:ui' as ui;

import 'package:certificate_studio/features/certificates/presentation/utils/designer_color_sampling.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('samples artwork pixels while ignoring sibling canvas overlays', (
    tester,
  ) async {
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 100,
              height: 100,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      key: boundaryKey,
                      child: const ColoredBox(color: Color(0xFF123456)),
                    ),
                  ),
                  const Positioned.fill(
                    child: IgnorePointer(
                      child: ColoredBox(color: Color(0xFFFF0000)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final sampled = await tester.runAsync(
      () => sampleDesignerColor(boundary, const ui.Offset(50, 50)),
    );

    expect(sampled, '#123456');
  });

  testWidgets('composites transparent artwork over the canvas backdrop', (
    tester,
  ) async {
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 40,
              height: 40,
              child: RepaintBoundary(
                key: boundaryKey,
                child: const ColoredBox(color: Color(0x00000000)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final sampled = await tester.runAsync(
      () => sampleDesignerColor(boundary, const ui.Offset(20, 20)),
    );

    expect(sampled, '#FFFFFF');
  });

  testWidgets('rejects sample positions outside the canvas boundary', (
    tester,
  ) async {
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 40,
              height: 40,
              child: RepaintBoundary(
                key: boundaryKey,
                child: const ColoredBox(color: Color(0xFF123456)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final outside = await tester.runAsync(
      () => sampleDesignerColor(boundary, const ui.Offset(-1, 20)),
    );
    final rightEdge = await tester.runAsync(
      () => sampleDesignerColor(boundary, const ui.Offset(40, 20)),
    );

    expect(outside, isNull);
    expect(rightEdge, isNull);
  });
}
