part of '../screens/certificate_designer_screen.dart';

String _formatDesignerNumber(double value) {
  final rounded = value.roundToDouble();
  return value == rounded ? value.round().toString() : value.toString();
}

class _PositionSizeResult {
  const _PositionSizeResult(this.field, this.nudgeStep);

  final _DesignerField field;
  final double nudgeStep;
}

/// Draft-only geometry editor; it returns a field only after Apply is pressed.
class _PositionSizeDialog extends StatefulWidget {
  const _PositionSizeDialog({
    required this.field,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.nudgeStep,
  });

  final _DesignerField field;
  final double canvasWidth;
  final double canvasHeight;
  final double nudgeStep;

  @override
  State<_PositionSizeDialog> createState() => _PositionSizeDialogState();
}

class _PositionSizeDialogState extends State<_PositionSizeDialog> {
  late final TextEditingController _xController;
  late final TextEditingController _yController;
  late final TextEditingController _widthController;
  late final TextEditingController _heightController;
  late final TextEditingController _nudgeStepController;
  late double _aspectRatio;
  late bool _keepAspectRatio;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final field = widget.field;
    _xController = TextEditingController(text: _formatDesignerNumber(field.x));
    _yController = TextEditingController(text: _formatDesignerNumber(field.y));
    _widthController = TextEditingController(
      text: _formatDesignerNumber(field.width),
    );
    _heightController = TextEditingController(
      text: _formatDesignerNumber(field.height),
    );
    _nudgeStepController = TextEditingController(
      text: _formatDesignerNumber(widget.nudgeStep),
    );
    _aspectRatio = field.qr || field.height <= 0
        ? 1.0
        : field.width / field.height;
    _keepAspectRatio = field.qr;
  }

  @override
  void dispose() {
    _xController.dispose();
    _yController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _nudgeStepController.dispose();
    super.dispose();
  }

  void _handleWidthChanged(String text) {
    final width = _parseFinite(text);
    if (width == null || width <= 0) return;
    setState(() => _validationError = null);
    if (_keepAspectRatio) {
      _replaceControllerText(_heightController, width / _aspectRatio);
    }
  }

  void _handleHeightChanged(String text) {
    final height = _parseFinite(text);
    if (height == null || height <= 0) return;
    setState(() => _validationError = null);
    if (_keepAspectRatio) {
      _replaceControllerText(_widthController, height * _aspectRatio);
    }
  }

  void _toggleAspectRatio() {
    final width = _parseFinite(_widthController.text);
    final height = _parseFinite(_heightController.text);
    if (!_keepAspectRatio &&
        width != null &&
        height != null &&
        width > 0 &&
        height > 0) {
      _aspectRatio = width / height;
    }
    setState(() {
      _keepAspectRatio = !_keepAspectRatio;
      _validationError = null;
    });
  }

  void _replaceControllerText(TextEditingController controller, double value) {
    final text = _formatDesignerNumber(value);
    if (controller.text == text) return;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _nudge(Offset direction) {
    final step = _parseFinite(_nudgeStepController.text);
    if (step == null || step < 0) {
      setState(
        () => _validationError = context.l10n.text('Enter a valid nudge step.'),
      );
      return;
    }
    final width = _parseFinite(_widthController.text) ?? widget.field.width;
    final height = _parseFinite(_heightController.text) ?? widget.field.height;
    final x = _parseFinite(_xController.text) ?? widget.field.x;
    final y = _parseFinite(_yController.text) ?? widget.field.y;
    final maxX = math.max(0.0, widget.canvasWidth - width);
    final maxY = math.max(0.0, widget.canvasHeight - height);
    _replaceControllerText(
      _xController,
      (x + direction.dx * step).clamp(0.0, maxX).toDouble(),
    );
    _replaceControllerText(
      _yController,
      (y + direction.dy * step).clamp(0.0, maxY).toDouble(),
    );
    setState(() => _validationError = null);
  }

  void _apply() {
    final x = _parseFinite(_xController.text);
    final y = _parseFinite(_yController.text);
    final width = _parseFinite(_widthController.text);
    final height = _parseFinite(_heightController.text);
    final step = _parseFinite(_nudgeStepController.text);
    if (step == null || step < 0) {
      setState(
        () => _validationError = context.l10n.text('Enter a valid nudge step.'),
      );
      return;
    }
    if (x == null ||
        y == null ||
        width == null ||
        height == null ||
        width <= 0 ||
        height <= 0) {
      setState(
        () => _validationError = context.l10n.text(
          'Enter valid coordinates and positive dimensions.',
        ),
      );
      return;
    }

    final maxWidth = math.max(1.0, widget.canvasWidth);
    final maxHeight = math.max(1.0, widget.canvasHeight);
    final finalWidth = widget.field.qr
        ? math.min(math.min(width, height), math.min(maxWidth, maxHeight))
              .toDouble()
        : width.clamp(1.0, maxWidth).toDouble();
    final finalHeight = widget.field.qr
        ? finalWidth
        : height.clamp(1.0, maxHeight).toDouble();
    final clampedX = x
        .clamp(0.0, math.max(0.0, widget.canvasWidth - finalWidth))
        .toDouble();
    final clampedY = y
        .clamp(0.0, math.max(0.0, widget.canvasHeight - finalHeight))
        .toDouble();

    Navigator.of(context).pop(
      _PositionSizeResult(
        widget.field.copyWith(
          x: clampedX,
          y: clampedY,
          width: finalWidth,
          height: finalHeight,
        ),
        step,
      ),
    );
  }

  Widget _numberField({
    required String key,
    required String label,
    required TextEditingController controller,
    ValueChanged<String>? onChanged,
  }) => TextField(
    key: ValueKey(key),
    controller: controller,
    keyboardType: const TextInputType.numberWithOptions(
      decimal: true,
      signed: true,
    ),
    textInputAction: TextInputAction.next,
    decoration: InputDecoration(
      labelText: context.l10n.text(label),
      isDense: true,
    ),
    onChanged: onChanged,
  );

  Widget _nudgeButton({
    required String label,
    required Offset direction,
    required IconData icon,
  }) => IconButton(
    tooltip: context.l10n.text(label),
    visualDensity: VisualDensity.compact,
    onPressed: () => _nudge(direction),
    icon: Icon(icon),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final ratioTooltip = widget.field.qr
        ? 'Aspect ratio locked for QR'
        : _keepAspectRatio
        ? 'Unlock aspect ratio'
        : 'Lock aspect ratio';

    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      title: Text(l10n.text('Position and size')),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: _numberField(
                      key: '${widget.field.id}-geometry-x',
                      label: 'X',
                      controller: _xController,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: _numberField(
                      key: '${widget.field.id}-geometry-y',
                      label: 'Y',
                      controller: _yController,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  Expanded(
                    child: _numberField(
                      key: '${widget.field.id}-geometry-width',
                      label: 'Width',
                      controller: _widthController,
                      onChanged: _handleWidthChanged,
                    ),
                  ),
                  Tooltip(
                    message: l10n.text(ratioTooltip),
                    child: IconButton(
                      key: const ValueKey('designer-aspect-ratio'),
                      onPressed: widget.field.qr ? null : _toggleAspectRatio,
                      icon: Icon(
                        _keepAspectRatio ? Icons.link : Icons.link_off,
                      ),
                    ),
                  ),
                  Expanded(
                    child: _numberField(
                      key: '${widget.field.id}-geometry-height',
                      label: 'Height',
                      controller: _heightController,
                      onChanged: _handleHeightChanged,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _nudgeButton(
                    label: 'Nudge left',
                    direction: const Offset(-1, 0),
                    icon: Icons.chevron_left,
                  ),
                  _nudgeButton(
                    label: 'Nudge up',
                    direction: const Offset(0, -1),
                    icon: Icons.keyboard_arrow_up,
                  ),
                  Expanded(
                    child: _numberField(
                      key: '${widget.field.id}-geometry-nudge-step',
                      label: 'Nudge step',
                      controller: _nudgeStepController,
                    ),
                  ),
                  _nudgeButton(
                    label: 'Nudge down',
                    direction: const Offset(0, 1),
                    icon: Icons.keyboard_arrow_down,
                  ),
                  _nudgeButton(
                    label: 'Nudge right',
                    direction: const Offset(1, 0),
                    icon: Icons.chevron_right,
                  ),
                ],
              ),
              if (_validationError != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    _validationError!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.text('Cancel')),
        ),
        FilledButton(
          key: const ValueKey('designer-geometry-apply'),
          onPressed: _apply,
          child: Text(l10n.text('Apply')),
        ),
      ],
    );
  }
}

double? _parseFinite(String text) {
  final value = double.tryParse(text.trim());
  return value != null && value.isFinite ? value : null;
}
