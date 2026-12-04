part of '../screens/certificate_designer_screen.dart';

class _Canvas extends StatelessWidget {
  const _Canvas({
    required this.fields,
    required this.selectedId,
    required this.previewData,
    required this.templatePath,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.zoom,
    required this.gridEnabled,
    required this.transformationController,
    required this.alignmentGuideCenter,
    required this.alignmentGuidesSnapped,
    required this.spacingMeasurements,
    required this.fontFamilies,
    required this.onSelect,
    required this.onMove,
    required this.onDragStart,
    required this.onDragEnd,
    required this.onResize,
    this.fieldRenderer = const FlutterCertificateCanvasFieldRenderer(),
  });
  final List<_DesignerField> fields;
  final String? selectedId;
  final Map<String, dynamic> previewData;
  final String templatePath;
  final double canvasWidth;
  final double canvasHeight;
  final double zoom;
  final bool gridEnabled;
  final TransformationController transformationController;
  final Offset? alignmentGuideCenter;
  final bool alignmentGuidesSnapped;
  final List<_SpacingMeasurement> spacingMeasurements;
  final List<String> fontFamilies;
  final ValueChanged<String> onSelect;
  final void Function(String, Offset) onMove;
  final ValueChanged<String> onDragStart;
  final VoidCallback onDragEnd;
  final void Function(
    String,
    Offset, {
    required bool fromLeft,
    required bool fromTop,
  })
  onResize;
  final CertificateCanvasFieldRenderer fieldRenderer;

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    transformationController: transformationController,
    constrained: false,
    minScale: .4,
    maxScale: 2.2,
    boundaryMargin: const EdgeInsets.all(160),
    child: Transform.scale(
      scale: zoom,
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: canvasWidth,
        height: canvasHeight,
        child: Stack(
          children: [
            Positioned.fill(
              child: templateFileExists(templatePath)
                  ? templateCanvasPreview(templatePath)
                  : Container(
                      color: Colors.white,
                      child: Center(
                        child: Text(
                          context.l10n.text('Template image unavailable'),
                        ),
                      ),
                    ),
            ),
            AnimatedBuilder(
              animation: transformationController,
              builder: (context, _) => _CanvasGridOverlay(
                visible: gridEnabled,
                color: context.themePrimary,
                effectiveZoom:
                    zoom * transformationController.value.getMaxScaleOnAxis(),
              ),
            ),
            for (final field in fields)
              _CanvasField(
                field: field,
                selected: field.id == selectedId,
                snapHighlighted:
                    field.id == selectedId && alignmentGuidesSnapped,
                previewText: field.qr
                    ? 'QR'
                    : certificateCanvasText(
                        values: previewData,
                        source: field.source,
                        staticText: field.text,
                      ),
                fontFamilies: fontFamilies,
                fieldRenderer: fieldRenderer,
                onSelect: () => onSelect(field.id),
                onMove: (delta) => onMove(field.id, delta),
                onDragStart: () => onDragStart(field.id),
                onDragEnd: onDragEnd,
                onResize: (delta, fromLeft, fromTop) => onResize(
                  field.id,
                  delta,
                  fromLeft: fromLeft,
                  fromTop: fromTop,
                ),
              ),
            if (spacingMeasurements.isNotEmpty)
              AnimatedBuilder(
                animation: transformationController,
                builder: (context, _) => _SpacingIndicatorsOverlay(
                  measurements: spacingMeasurements,
                  semanticsLabel: _spacingSemanticsLabel(
                    context,
                    spacingMeasurements,
                  ),
                  accentColor: context.themePrimary,
                  labelColor: context.themeMutedText,
                  surfaceColor: context.themeSurface,
                  effectiveZoom:
                      zoom * transformationController.value.getMaxScaleOnAxis(),
                  textDirection: Directionality.of(context),
                ),
              ),
            if (alignmentGuideCenter != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: Semantics(
                    container: true,
                    liveRegion: alignmentGuidesSnapped,
                    label: context.l10n.text(
                      alignmentGuidesSnapped
                          ? 'Field snapped to alignment guides'
                          : 'Alignment guides visible',
                    ),
                    child: CustomPaint(
                      key: const ValueKey('alignment-guides'),
                      painter: _AlignmentGuidesPainter(
                        center: alignmentGuideCenter!,
                        color: alignmentGuidesSnapped
                            ? context.themeError
                            : context.themePrimary,
                        snapped: alignmentGuidesSnapped,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _CanvasField extends StatelessWidget {
  const _CanvasField({
    required this.field,
    required this.selected,
    required this.snapHighlighted,
    required this.previewText,
    required this.fontFamilies,
    required this.fieldRenderer,
    required this.onSelect,
    required this.onMove,
    required this.onDragStart,
    required this.onDragEnd,
    required this.onResize,
  });
  final _DesignerField field;
  final bool selected;
  final bool snapHighlighted;
  final String previewText;
  final List<String> fontFamilies;
  final CertificateCanvasFieldRenderer fieldRenderer;
  final VoidCallback onSelect;
  final ValueChanged<Offset> onMove;
  final VoidCallback onDragStart;
  final VoidCallback onDragEnd;
  final void Function(Offset, bool, bool) onResize;
  @override
  Widget build(BuildContext context) => Positioned(
    left: field.x,
    top: field.y,
    width: field.width,
    height: field.height,
    child: GestureDetector(
      dragStartBehavior: DragStartBehavior.down,
      onTap: onSelect,
      onPanStart: (_) {
        onSelect();
        onDragStart();
      },
      onPanUpdate: (details) => onMove(details.delta),
      onPanEnd: (_) => onDragEnd(),
      onPanCancel: onDragEnd,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          fieldRenderer.render(
            CertificateCanvasField(
              text: previewText,
              fontFamily: field.fontFamily,
              fontFamilies: fontFamilies,
              fontSize: field.fontSize,
              color: field.color,
              alignment: field.alignment,
              direction: field.textDirection,
              bold: field.bold,
              italic: field.italic,
              qr: field.qr,
              qrPayload: 'certificate-studio-preview-verification',
              qrSize: math
                  .max(1.0, math.min(field.width, field.height) - 20)
                  .toDouble(),
              selected: selected,
              selectionColor: snapHighlighted
                  ? context.themeError
                  : context.themeSelection,
              selectionBorderColor: snapHighlighted
                  ? context.themeError
                  : context.themePrimary,
            ),
          ),
          if (selected) ...[
            _ResizeHandle(
              alignment: Alignment.topLeft,
              onDrag: (delta) => onResize(delta, true, true),
            ),
            _ResizeHandle(
              alignment: Alignment.topRight,
              onDrag: (delta) => onResize(delta, false, true),
            ),
            _ResizeHandle(
              alignment: Alignment.bottomLeft,
              onDrag: (delta) => onResize(delta, true, false),
            ),
            _ResizeHandle(
              alignment: Alignment.bottomRight,
              onDrag: (delta) => onResize(delta, false, false),
            ),
          ],
        ],
      ),
    ),
  );
}

class _AlignmentGuidesPainter extends CustomPainter {
  const _AlignmentGuidesPainter({
    required this.center,
    required this.color,
    required this.snapped,
  });

  final Offset center;
  final Color color;
  final bool snapped;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: snapped ? 0.95 : 0.45)
      ..strokeWidth = snapped ? 1.5 : 1
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(center.dx, 0),
      Offset(center.dx, size.height),
      paint,
    );
    canvas.drawLine(Offset(0, center.dy), Offset(size.width, center.dy), paint);
  }

  @override
  bool shouldRepaint(covariant _AlignmentGuidesPainter oldDelegate) =>
      center != oldDelegate.center ||
      color != oldDelegate.color ||
      snapped != oldDelegate.snapped;
}

class _ResizeHandle extends StatelessWidget {
  const _ResizeHandle({required this.alignment, required this.onDrag});
  final Alignment alignment;
  final ValueChanged<Offset> onDrag;
  @override
  Widget build(BuildContext context) => Align(
    alignment: alignment,
    child: GestureDetector(
      dragStartBehavior: DragStartBehavior.down,
      onPanUpdate: (details) => onDrag(details.delta),
      child: Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: context.themePrimary,
          border: Border.all(color: Colors.white, width: 2),
          shape: BoxShape.circle,
        ),
      ),
    ),
  );
}
