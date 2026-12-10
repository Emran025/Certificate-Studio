/// Converts a typographic point size to the pixel-like units used by the
/// certificate canvas at the template's DPI.
double certificatePointsToCanvasUnits(double points, double dpi) =>
    points * dpi / 72;

/// Converts the certificate canvas's pixel-like font size to typographic points.
double certificateCanvasUnitsToPoints(double canvasUnits, double dpi) =>
    canvasUnits * 72 / dpi;
