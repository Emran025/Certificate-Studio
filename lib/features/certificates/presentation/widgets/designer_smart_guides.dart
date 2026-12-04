part of '../screens/certificate_designer_screen.dart';

enum _GuideAxis { horizontal, vertical }

class _DesignerSnapResolution {
  const _DesignerSnapResolution({
    required this.position,
    required this.snappedX,
    required this.snappedY,
    required this.spacingMeasurements,
  });

  final Offset position;
  final bool snappedX;
  final bool snappedY;
  final List<_SpacingMeasurement> spacingMeasurements;
}

class _SpacingMeasurement {
  const _SpacingMeasurement({
    required this.axis,
    required this.start,
    required this.end,
    required this.distance,
  });

  final _GuideAxis axis;
  final Offset start;
  final Offset end;
  final double distance;

  @override
  bool operator ==(Object other) =>
      other is _SpacingMeasurement &&
      axis == other.axis &&
      start == other.start &&
      end == other.end &&
      distance == other.distance;

  @override
  int get hashCode => Object.hash(axis, start, end, distance);
}

String _formatSpacingDistance(double distance) {
  final rounded = distance.roundToDouble();
  return (distance - rounded).abs() < 0.05
      ? rounded.toInt().toString()
      : distance.toStringAsFixed(1);
}

String _spacingSemanticsLabel(
  BuildContext context,
  List<_SpacingMeasurement> measurements,
) {
  final distances = measurements
      .map(
        (measurement) => '${_formatSpacingDistance(measurement.distance)} px',
      )
      .toSet()
      .join(', ');
  return context.l10n.text('Equal spacing guides: {distances}', {
    'distances': distances,
  });
}

class _BalancedGapCandidate {
  const _BalancedGapCandidate({
    required this.axis,
    required this.before,
    required this.moving,
    required this.after,
    required this.firstGap,
    required this.secondGap,
    required this.crossCoordinate,
  });

  final _GuideAxis axis;
  final Rect before;
  final Rect moving;
  final Rect after;
  final double firstGap;
  final double secondGap;
  final double crossCoordinate;

  double get idealOrigin => axis == _GuideAxis.horizontal
      ? before.right + (after.left - before.right - moving.width) / 2
      : before.bottom + (after.top - before.bottom - moving.height) / 2;
  double get difference => (firstGap - secondGap).abs();
  double get totalGap => firstGap + secondGap;
}

/// Resolves position snapping and balanced spacing in canvas coordinates.
class _DesignerSnapEngine {
  const _DesignerSnapEngine._();

  static _DesignerSnapResolution resolve({
    required _DesignerField moving,
    required List<_DesignerField> fields,
    required Size canvasSize,
    required Offset delta,
    required double effectiveZoom,
  }) {
    final others = fields.where((field) => field.id != moving.id).toList();
    final maxX = math.max(0.0, canvasSize.width - moving.width);
    final maxY = math.max(0.0, canvasSize.height - moving.height);
    final rawX = (moving.x + delta.dx).clamp(0.0, maxX).toDouble();
    final rawY = (moving.y + delta.dy).clamp(0.0, maxY).toDouble();
    final tolerance = 8 / math.max(effectiveZoom, 0.0001);

    final anchorX = _nearestAnchorOrigin(
      rawOrigin: rawX,
      extent: moving.width,
      canvasExtent: canvasSize.width,
      others: others,
      horizontal: true,
      tolerance: tolerance,
    );
    final anchorY = _nearestAnchorOrigin(
      rawOrigin: rawY,
      extent: moving.height,
      canvasExtent: canvasSize.height,
      others: others,
      horizontal: false,
      tolerance: tolerance,
    );
    final rawRect = Rect.fromLTWH(rawX, rawY, moving.width, moving.height);
    final spacingX = _nearestBalancedGapOrigin(
      movingRect: rawRect,
      others: others,
      axis: _GuideAxis.horizontal,
      rawOrigin: rawX,
      canvasExtent: canvasSize.width,
      tolerance: tolerance,
    );
    final spacingY = _nearestBalancedGapOrigin(
      movingRect: rawRect,
      others: others,
      axis: _GuideAxis.vertical,
      rawOrigin: rawY,
      canvasExtent: canvasSize.height,
      tolerance: tolerance,
    );

    final nextX = _closestOrigin(rawX, anchorX, spacingX) ?? rawX;
    final nextY = _closestOrigin(rawY, anchorY, spacingY) ?? rawY;
    final nextField = moving.copyWith(x: nextX, y: nextY);
    final spacingTolerance = math.max(1.0, tolerance * 0.2);

    return _DesignerSnapResolution(
      position: Offset(nextX, nextY),
      snappedX: anchorX != null || spacingX != null,
      snappedY: anchorY != null || spacingY != null,
      spacingMeasurements: _equalSpacingMeasurements(
        moving: nextField,
        others: others,
        tolerance: spacingTolerance,
      ),
    );
  }

  static double? _nearestAnchorOrigin({
    required double rawOrigin,
    required double extent,
    required double canvasExtent,
    required List<_DesignerField> others,
    required bool horizontal,
    required double tolerance,
  }) {
    final targets = <double>[
      0,
      canvasExtent / 2,
      canvasExtent,
      for (final field in others)
        if (horizontal) ...[
          field.x,
          field.x + field.width / 2,
          field.x + field.width,
        ] else ...[
          field.y,
          field.y + field.height / 2,
          field.y + field.height,
        ],
    ];
    final maximum = math.max(0.0, canvasExtent - extent);
    double? nearest;
    var nearestDistance = tolerance;
    for (final target in targets) {
      for (final movingAnchor in <double>[0, extent / 2, extent]) {
        final candidate = target - movingAnchor;
        if (candidate < 0 || candidate > maximum) continue;
        final distance = (candidate - rawOrigin).abs();
        if (nearest == null
            ? distance <= tolerance
            : distance < nearestDistance) {
          nearest = candidate;
          nearestDistance = distance;
        }
      }
    }
    return nearest;
  }

  static double? _nearestBalancedGapOrigin({
    required Rect movingRect,
    required List<_DesignerField> others,
    required _GuideAxis axis,
    required double rawOrigin,
    required double canvasExtent,
    required double tolerance,
  }) {
    final extent = axis == _GuideAxis.horizontal
        ? movingRect.width
        : movingRect.height;
    final maximum = math.max(0.0, canvasExtent - extent);
    double? nearest;
    var nearestDistance = tolerance;
    for (final pair in _balancedGapCandidates(movingRect, others, axis)) {
      final candidate = pair.idealOrigin;
      if (candidate < 0 || candidate > maximum) continue;
      final distance = (candidate - rawOrigin).abs();
      if (nearest == null
          ? distance <= tolerance
          : distance < nearestDistance) {
        nearest = candidate;
        nearestDistance = distance;
      }
    }
    return nearest;
  }

  static double? _closestOrigin(
    double rawOrigin,
    double? anchorOrigin,
    double? balancedOrigin,
  ) {
    if (anchorOrigin == null) return balancedOrigin;
    if (balancedOrigin == null) return anchorOrigin;
    final anchorDistance = (anchorOrigin - rawOrigin).abs();
    final balancedDistance = (balancedOrigin - rawOrigin).abs();
    return balancedDistance < anchorDistance ? balancedOrigin : anchorOrigin;
  }

  static List<_SpacingMeasurement> _equalSpacingMeasurements({
    required _DesignerField moving,
    required List<_DesignerField> others,
    required double tolerance,
  }) {
    final movingRect = Rect.fromLTWH(
      moving.x,
      moving.y,
      moving.width,
      moving.height,
    );
    final measurements = <_SpacingMeasurement>[];
    for (final axis in _GuideAxis.values) {
      _BalancedGapCandidate? best;
      for (final candidate in _balancedGapCandidates(
        movingRect,
        others,
        axis,
      )) {
        if (candidate.difference > tolerance) continue;
        if (best == null ||
            candidate.difference < best.difference ||
            (candidate.difference == best.difference &&
                candidate.totalGap < best.totalGap)) {
          best = candidate;
        }
      }
      if (best != null) measurements.addAll(_measurementsFor(best));
    }
    return measurements;
  }

  static List<_BalancedGapCandidate> _balancedGapCandidates(
    Rect moving,
    List<_DesignerField> others,
    _GuideAxis axis,
  ) {
    final rects = [
      for (final field in others)
        (
          field: field,
          rect: Rect.fromLTWH(field.x, field.y, field.width, field.height),
        ),
    ];
    final before = rects.where((item) {
      final beforeEdge = axis == _GuideAxis.horizontal
          ? item.rect.right <= moving.left
          : item.rect.bottom <= moving.top;
      return beforeEdge && _crossAxisOverlap(moving, item.rect, axis) != null;
    });
    final after = rects.where((item) {
      final afterEdge = axis == _GuideAxis.horizontal
          ? item.rect.left >= moving.right
          : item.rect.top >= moving.bottom;
      return afterEdge && _crossAxisOverlap(moving, item.rect, axis) != null;
    });
    final candidates = <_BalancedGapCandidate>[];

    for (final first in before) {
      for (final last in after) {
        if (first.field.id == last.field.id) continue;
        final crossCoordinate = _commonCrossAxisCoordinate(
          moving,
          first.rect,
          last.rect,
          axis,
        );
        if (crossCoordinate == null) continue;
        final beforeEdge = axis == _GuideAxis.horizontal
            ? first.rect.right
            : first.rect.bottom;
        final afterEdge = axis == _GuideAxis.horizontal
            ? last.rect.left
            : last.rect.top;
        final firstGap =
            (axis == _GuideAxis.horizontal ? moving.left : moving.top) -
            beforeEdge;
        final secondGap =
            afterEdge -
            (axis == _GuideAxis.horizontal ? moving.right : moving.bottom);
        if (firstGap < 0 || secondGap < 0) continue;
        candidates.add(
          _BalancedGapCandidate(
            axis: axis,
            before: first.rect,
            moving: moving,
            after: last.rect,
            firstGap: firstGap,
            secondGap: secondGap,
            crossCoordinate: crossCoordinate,
          ),
        );
      }
    }
    return candidates;
  }

  static double? _crossAxisOverlap(Rect moving, Rect other, _GuideAxis axis) {
    final start = axis == _GuideAxis.horizontal
        ? math.max(moving.top, other.top)
        : math.max(moving.left, other.left);
    final end = axis == _GuideAxis.horizontal
        ? math.min(moving.bottom, other.bottom)
        : math.min(moving.right, other.right);
    return end > start ? (start + end) / 2 : null;
  }

  static double? _commonCrossAxisCoordinate(
    Rect moving,
    Rect before,
    Rect after,
    _GuideAxis axis,
  ) {
    final start = axis == _GuideAxis.horizontal
        ? math.max(moving.top, math.max(before.top, after.top))
        : math.max(moving.left, math.max(before.left, after.left));
    final end = axis == _GuideAxis.horizontal
        ? math.min(moving.bottom, math.min(before.bottom, after.bottom))
        : math.min(moving.right, math.min(before.right, after.right));
    return end > start ? (start + end) / 2 : null;
  }

  static List<_SpacingMeasurement> _measurementsFor(
    _BalancedGapCandidate pair,
  ) {
    if (pair.axis == _GuideAxis.horizontal) {
      return [
        _SpacingMeasurement(
          axis: pair.axis,
          start: Offset(pair.before.right, pair.crossCoordinate),
          end: Offset(pair.moving.left, pair.crossCoordinate),
          distance: pair.firstGap,
        ),
        _SpacingMeasurement(
          axis: pair.axis,
          start: Offset(pair.moving.right, pair.crossCoordinate),
          end: Offset(pair.after.left, pair.crossCoordinate),
          distance: pair.secondGap,
        ),
      ];
    }
    return [
      _SpacingMeasurement(
        axis: pair.axis,
        start: Offset(pair.crossCoordinate, pair.before.bottom),
        end: Offset(pair.crossCoordinate, pair.moving.top),
        distance: pair.firstGap,
      ),
      _SpacingMeasurement(
        axis: pair.axis,
        start: Offset(pair.crossCoordinate, pair.moving.bottom),
        end: Offset(pair.crossCoordinate, pair.after.top),
        distance: pair.secondGap,
      ),
    ];
  }
}

class _CanvasGridOverlay extends StatelessWidget {
  const _CanvasGridOverlay({
    required this.visible,
    required this.color,
    required this.effectiveZoom,
  });

  final bool visible;
  final Color color;
  final double effectiveZoom;

  @override
  Widget build(BuildContext context) {
    if (!visible) return const SizedBox.shrink();
    return Positioned.fill(
      child: IgnorePointer(
        child: CustomPaint(
          key: const ValueKey('canvas-grid'),
          painter: _CanvasGridPainter(
            color: color,
            effectiveZoom: effectiveZoom,
          ),
        ),
      ),
    );
  }
}

class _CanvasGridPainter extends CustomPainter {
  const _CanvasGridPainter({required this.color, required this.effectiveZoom});

  static const double cellSize = 50;
  static const int majorLineEvery = 5;

  final Color color;
  final double effectiveZoom;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = math.max(effectiveZoom, 0.0001);
    final minorPaint = Paint()
      ..color = color.withValues(alpha: 0.16)
      ..strokeWidth = 0.8 / scale;
    final majorPaint = Paint()
      ..color = color.withValues(alpha: 0.32)
      ..strokeWidth = 1.2 / scale;
    final columns = (size.width / cellSize).floor();
    final rows = (size.height / cellSize).floor();

    for (var index = 0; index <= columns; index++) {
      final x = index * cellSize;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        index % majorLineEvery == 0 ? majorPaint : minorPaint,
      );
    }
    for (var index = 0; index <= rows; index++) {
      final y = index * cellSize;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        index % majorLineEvery == 0 ? majorPaint : minorPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CanvasGridPainter oldDelegate) =>
      color != oldDelegate.color || effectiveZoom != oldDelegate.effectiveZoom;
}

class _SpacingIndicatorsOverlay extends StatelessWidget {
  const _SpacingIndicatorsOverlay({
    required this.measurements,
    required this.accentColor,
    required this.labelColor,
    required this.surfaceColor,
    required this.effectiveZoom,
    required this.textDirection,
    required this.semanticsLabel,
  });

  final List<_SpacingMeasurement> measurements;
  final Color accentColor;
  final Color labelColor;
  final Color surfaceColor;
  final double effectiveZoom;
  final TextDirection textDirection;
  final String semanticsLabel;

  @override
  Widget build(BuildContext context) => Positioned.fill(
    child: IgnorePointer(
      child: Semantics(
        container: true,
        label: semanticsLabel,
        child: CustomPaint(
          key: const ValueKey('spacing-guides'),
          painter: _SpacingIndicatorsPainter(
            measurements: measurements,
            accentColor: accentColor,
            labelColor: labelColor,
            surfaceColor: surfaceColor,
            effectiveZoom: effectiveZoom,
            textDirection: textDirection,
          ),
        ),
      ),
    ),
  );
}

class _SpacingIndicatorsPainter extends CustomPainter {
  const _SpacingIndicatorsPainter({
    required this.measurements,
    required this.accentColor,
    required this.labelColor,
    required this.surfaceColor,
    required this.effectiveZoom,
    required this.textDirection,
  });

  final List<_SpacingMeasurement> measurements;
  final Color accentColor;
  final Color labelColor;
  final Color surfaceColor;
  final double effectiveZoom;
  final TextDirection textDirection;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.max(effectiveZoom, 0.0001);
    final linePaint = Paint()
      ..color = accentColor
      ..strokeWidth = 1.4 / scale
      ..strokeCap = StrokeCap.square;
    final capLength = 4 / scale;
    for (final measurement in measurements) {
      canvas.drawLine(measurement.start, measurement.end, linePaint);
      _drawEndTick(
        canvas,
        measurement.start,
        measurement.axis,
        capLength,
        linePaint,
      );
      _drawEndTick(
        canvas,
        measurement.end,
        measurement.axis,
        capLength,
        linePaint,
      );
      _drawLabel(canvas, measurement, scale);
    }
  }

  void _drawEndTick(
    Canvas canvas,
    Offset point,
    _GuideAxis axis,
    double capLength,
    Paint paint,
  ) {
    final start = axis == _GuideAxis.horizontal
        ? point.translate(0, -capLength)
        : point.translate(-capLength, 0);
    final end = axis == _GuideAxis.horizontal
        ? point.translate(0, capLength)
        : point.translate(capLength, 0);
    canvas.drawLine(start, end, paint);
  }

  void _drawLabel(
    Canvas canvas,
    _SpacingMeasurement measurement,
    double scale,
  ) {
    final distance = measurement.distance;
    final value = _formatSpacingDistance(distance);
    final textPainter = TextPainter(
      text: TextSpan(
        text: '$value px',
        style: TextStyle(
          color: labelColor,
          fontSize: 12 / scale,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: textDirection,
    )..layout();
    final midpoint = Offset(
      (measurement.start.dx + measurement.end.dx) / 2,
      (measurement.start.dy + measurement.end.dy) / 2,
    );
    final padding = 4 / scale;
    final labelRect = Rect.fromCenter(
      center: midpoint,
      width: textPainter.width + padding * 2,
      height: textPainter.height + padding,
    );
    final radius = Radius.circular(4 / scale);
    canvas.drawRRect(
      RRect.fromRectAndRadius(labelRect, radius),
      Paint()..color = surfaceColor.withValues(alpha: 0.96),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(labelRect, radius),
      Paint()
        ..color = accentColor.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8 / scale,
    );
    textPainter.paint(
      canvas,
      Offset(labelRect.left + padding, labelRect.top + padding / 2),
    );
    textPainter.dispose();
  }

  @override
  bool shouldRepaint(covariant _SpacingIndicatorsPainter oldDelegate) =>
      !listEquals(measurements, oldDelegate.measurements) ||
      accentColor != oldDelegate.accentColor ||
      labelColor != oldDelegate.labelColor ||
      surfaceColor != oldDelegate.surfaceColor ||
      effectiveZoom != oldDelegate.effectiveZoom ||
      textDirection != oldDelegate.textDirection;
}
