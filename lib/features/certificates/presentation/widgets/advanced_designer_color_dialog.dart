part of '../screens/certificate_designer_screen.dart';

class AdvancedDesignerColorDialog extends StatefulWidget {
  const AdvancedDesignerColorDialog({super.key, required this.initialHex});

  final String initialHex;

  @override
  State<AdvancedDesignerColorDialog> createState() =>
      _AdvancedDesignerColorDialogState();
}

class _AdvancedDesignerColorDialogState
    extends State<AdvancedDesignerColorDialog> {
  late HSVColor _hsv;
  late final TextEditingController _hexController;
  late final List<TextEditingController> _rgbControllers;
  late final FocusNode _hexFocus;
  late final List<FocusNode> _rgbFocusNodes;
  late final FocusNode _saturationValueFocus;
  late final FocusNode _hueFocus;
  String? _inputError;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(_colorFromHex(widget.initialHex));
    _hexController = TextEditingController(text: _hexForColor(_hsv.toColor()));
    final initialRgb = _rgbComponents(_hsv.toColor());
    _rgbControllers = [
      TextEditingController(text: '${initialRgb[0]}'),
      TextEditingController(text: '${initialRgb[1]}'),
      TextEditingController(text: '${initialRgb[2]}'),
    ];
    _hexFocus = FocusNode()..addListener(_handleHexFocusChanged);
    _rgbFocusNodes = List.generate(3, (index) {
      final focusNode = FocusNode();
      focusNode.addListener(() => _handleRgbFocusChanged(index));
      return focusNode;
    });
    _saturationValueFocus = FocusNode();
    _hueFocus = FocusNode();
  }

  Color get _selectedColor => _hsv.toColor();
  bool get _canApply => _inputError == null;

  void _handleHexFocusChanged() {
    if (!_hexFocus.hasFocus && _inputError == null) {
      _replaceControllerText(_hexController, _hexForColor(_selectedColor));
    }
  }

  void _handleRgbFocusChanged(int channel) {
    if (!_rgbFocusNodes[channel].hasFocus && _inputError == null) {
      final value = _rgbComponents(_selectedColor)[channel];
      _replaceControllerText(_rgbControllers[channel], '$value');
    }
  }

  void _updateHsv(HSVColor color) {
    setState(() {
      _hsv = color;
      _inputError = null;
      _syncControllers(force: true);
    });
  }

  void _updateSaturationAndValue(Offset position, Size size) {
    _updateHsv(
      _hsv
          .withSaturation((position.dx / size.width).clamp(0.0, 1.0))
          .withValue((1 - position.dy / size.height).clamp(0.0, 1.0)),
    );
  }

  void _adjustSaturationAndValue({
    double saturationDelta = 0,
    double valueDelta = 0,
  }) {
    _updateHsv(
      _hsv
          .withSaturation((_hsv.saturation + saturationDelta).clamp(0.0, 1.0))
          .withValue((_hsv.value + valueDelta).clamp(0.0, 1.0)),
    );
  }

  void _updateHue(Offset position, Size size) {
    _updateHsv(_hsv.withHue((position.dx / size.width * 360).clamp(0, 360)));
  }

  void _adjustHue(double delta) {
    _updateHsv(_hsv.withHue((_hsv.hue + delta) % 360));
  }

  KeyEventResult _handleSaturationValueKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
        _adjustSaturationAndValue(saturationDelta: -.02);
      case LogicalKeyboardKey.arrowRight:
        _adjustSaturationAndValue(saturationDelta: .02);
      case LogicalKeyboardKey.arrowDown:
        _adjustSaturationAndValue(valueDelta: -.02);
      case LogicalKeyboardKey.arrowUp:
        _adjustSaturationAndValue(valueDelta: .02);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  KeyEventResult _handleHueKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowLeft:
      case LogicalKeyboardKey.arrowDown:
        _adjustHue(-5);
      case LogicalKeyboardKey.arrowRight:
      case LogicalKeyboardKey.arrowUp:
        _adjustHue(5);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _updateFromHex(String value) {
    final hex = normalizeDesignerHex(value);
    if (hex == null) {
      setState(() => _inputError = 'Enter a valid HEX color such as #1A2B3C.');
      return;
    }
    setState(() {
      _hsv = HSVColor.fromColor(_colorFromHex(hex));
      _inputError = null;
      _syncControllers(skipHex: true);
    });
  }

  void _updateRgb(int channel, String raw) {
    final value = int.tryParse(raw);
    if (value == null || value < 0 || value > 255) {
      setState(
        () =>
            _inputError = 'Color channel must be a whole number from 0 to 255.',
      );
      return;
    }
    final channels = _rgbComponents(_selectedColor)..[channel] = value;
    setState(() {
      _hsv = HSVColor.fromColor(
        Color.fromARGB(255, channels[0], channels[1], channels[2]),
      );
      _inputError = null;
      _syncControllers(skipRgb: channel);
    });
  }

  void _syncControllers({
    int? skipRgb,
    bool skipHex = false,
    bool force = false,
  }) {
    if (!skipHex && (force || !_hexFocus.hasFocus)) {
      _replaceControllerText(_hexController, _hexForColor(_selectedColor));
    }
    final values = _rgbComponents(_selectedColor);
    for (var index = 0; index < values.length; index++) {
      if (skipRgb == index || (!force && _rgbFocusNodes[index].hasFocus)) {
        continue;
      }
      _replaceControllerText(_rgbControllers[index], '${values[index]}');
    }
  }

  void _replaceControllerText(TextEditingController controller, String text) {
    if (controller.text == text) return;
    controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  Widget _buildSaturationValueControl(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, 180);
        final saturationPercent = (_hsv.saturation * 100).round();
        final brightnessPercent = (_hsv.value * 100).round();
        final value =
            '${context.l10n.text('Saturation')} $saturationPercent%, '
            '${context.l10n.text('Brightness')} $brightnessPercent%';
        return Semantics(
          key: const ValueKey('advanced-color-sv-semantics'),
          slider: true,
          label: context.l10n.text('Saturation and brightness'),
          value: value,
          increasedValue:
              '${context.l10n.text('Brightness')} '
              '${(brightnessPercent + 5).clamp(0, 100)}%',
          decreasedValue:
              '${context.l10n.text('Brightness')} '
              '${(brightnessPercent - 5).clamp(0, 100)}%',
          onIncrease: () => _adjustSaturationAndValue(valueDelta: .02),
          onDecrease: () => _adjustSaturationAndValue(valueDelta: -.02),
          customSemanticsActions: {
            CustomSemanticsAction(
              label: context.l10n.text('Increase saturation'),
            ): () =>
                _adjustSaturationAndValue(saturationDelta: .02),
            CustomSemanticsAction(
              label: context.l10n.text('Decrease saturation'),
            ): () =>
                _adjustSaturationAndValue(saturationDelta: -.02),
            CustomSemanticsAction(
              label: context.l10n.text('Increase brightness'),
            ): () =>
                _adjustSaturationAndValue(valueDelta: .02),
            CustomSemanticsAction(
              label: context.l10n.text('Decrease brightness'),
            ): () =>
                _adjustSaturationAndValue(valueDelta: -.02),
          },
          child: Focus(
            key: const ValueKey('advanced-color-sv-focus'),
            focusNode: _saturationValueFocus,
            canRequestFocus: true,
            onKeyEvent: _handleSaturationValueKey,
            child: GestureDetector(
              key: const ValueKey('advanced-color-sv-control'),
              behavior: HitTestBehavior.opaque,
              onPanDown: (details) {
                _saturationValueFocus.requestFocus();
                _updateSaturationAndValue(details.localPosition, size);
              },
              onPanUpdate: (details) =>
                  _updateSaturationAndValue(details.localPosition, size),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.input),
                child: CustomPaint(
                  size: size,
                  painter: _DesignerSaturationValuePainter(hue: _hsv.hue),
                  foregroundPainter: _DesignerColorSelectionPainter(
                    x: _hsv.saturation * size.width,
                    y: (1 - _hsv.value) * size.height,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHueControl(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const controlHeight = 44.0;
        const visualHeight = 26.0;
        final controlSize = Size(constraints.maxWidth, controlHeight);
        final visualSize = Size(constraints.maxWidth, visualHeight);
        final degrees = _hsv.hue.round();
        final localizedDegrees = context.l10n.text('degrees');
        return Semantics(
          key: const ValueKey('advanced-color-hue-semantics'),
          slider: true,
          label: context.l10n.text('Hue'),
          value: '$degrees $localizedDegrees',
          increasedValue: '${(degrees + 5) % 360} $localizedDegrees',
          decreasedValue: '${(degrees - 5 + 360) % 360} $localizedDegrees',
          onIncrease: () => _adjustHue(5),
          onDecrease: () => _adjustHue(-5),
          child: Focus(
            key: const ValueKey('advanced-color-hue-focus'),
            focusNode: _hueFocus,
            canRequestFocus: true,
            onKeyEvent: _handleHueKey,
            child: GestureDetector(
              key: const ValueKey('advanced-color-hue-control'),
              behavior: HitTestBehavior.opaque,
              onPanDown: (details) {
                _hueFocus.requestFocus();
                _updateHue(details.localPosition, controlSize);
              },
              onPanUpdate: (details) =>
                  _updateHue(details.localPosition, controlSize),
              child: SizedBox(
                height: controlHeight,
                child: Center(
                  child: SizedBox(
                    height: visualHeight,
                    width: constraints.maxWidth,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: CustomPaint(
                        size: visualSize,
                        painter: const _DesignerHuePainter(),
                        foregroundPainter: _DesignerHueIndicatorPainter(
                          x: (_hsv.hue / 360 * visualSize.width).clamp(
                            0,
                            visualSize.width,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _colorPreview(
    BuildContext context, {
    required String label,
    required Color color,
  }) => Expanded(
    child: Row(
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: context.themeBorder),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.l10n.text(label),
                style: Theme.of(context).textTheme.labelSmall,
              ),
              Text(
                _hexForColor(color),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ],
    ),
  );

  @override
  void dispose() {
    _hexController.dispose();
    _hexFocus.dispose();
    for (final controller in _rgbControllers) {
      controller.dispose();
    }
    for (final focusNode in _rgbFocusNodes) {
      focusNode.dispose();
    }
    _saturationValueFocus.dispose();
    _hueFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedColor;
    return AppDialog(
      title: Text(context.l10n.text('Advanced color')),
      icon: Icons.tune,
      width: 500,
      showCloseButton: true,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(context.l10n.text('Cancel')),
        ),
        FilledButton(
          key: const ValueKey('advanced-color-use'),
          onPressed: _canApply
              ? () => Navigator.of(context).pop(_hexForColor(selected))
              : null,
          child: Text(context.l10n.text('Use color')),
        ),
      ],
      child: SingleChildScrollView(
        child: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSaturationValueControl(context),
              const SizedBox(height: AppSpacing.sm),
              _buildHueControl(context),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  _colorPreview(
                    context,
                    label: 'Original',
                    color: _colorFromHex(widget.initialHex),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  _colorPreview(context, label: 'New color', color: selected),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                key: const ValueKey('advanced-color-hex'),
                controller: _hexController,
                focusNode: _hexFocus,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.characters,
                keyboardType: TextInputType.visiblePassword,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[#0-9a-fA-F]')),
                  LengthLimitingTextInputFormatter(7),
                ],
                decoration: InputDecoration(
                  labelText: context.l10n.text('Color code (HEX)'),
                  errorText: _inputError == null
                      ? null
                      : context.l10n.text(_inputError!),
                ),
                onChanged: _updateFromHex,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  for (var index = 0; index < 3; index++) ...[
                    if (index > 0) const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: TextField(
                        key: ValueKey('advanced-color-rgb-$index'),
                        controller: _rgbControllers[index],
                        focusNode: _rgbFocusNodes[index],
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(3),
                        ],
                        decoration: InputDecoration(
                          labelText: context.l10n.text(
                            ['Red', 'Green', 'Blue'][index],
                          ),
                          isDense: true,
                        ),
                        onChanged: (value) => _updateRgb(index, value),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DesignerSaturationValuePainter extends CustomPainter {
  const _DesignerSaturationValuePainter({required this.hue});

  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final color = HSVColor.fromAHSV(1, hue, 1, 1).toColor();
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Colors.white, color],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _DesignerSaturationValuePainter oldDelegate) =>
      hue != oldDelegate.hue;
}

class _DesignerColorSelectionPainter extends CustomPainter {
  const _DesignerColorSelectionPainter({required this.x, required this.y});

  final double x;
  final double y;

  @override
  void paint(Canvas canvas, Size size) {
    final point = Offset(x.clamp(0, size.width), y.clamp(0, size.height));
    canvas.drawCircle(
      point,
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = Colors.white,
    );
    canvas.drawCircle(
      point,
      8,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black87,
    );
  }

  @override
  bool shouldRepaint(covariant _DesignerColorSelectionPainter oldDelegate) =>
      x != oldDelegate.x || y != oldDelegate.y;
}

class _DesignerHuePainter extends CustomPainter {
  const _DesignerHuePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Colors.red,
            Colors.yellow,
            Colors.green,
            Colors.cyan,
            Colors.blue,
            Colors.purple,
            Colors.red,
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _DesignerHuePainter oldDelegate) => false;
}

class _DesignerHueIndicatorPainter extends CustomPainter {
  const _DesignerHueIndicatorPainter({required this.x});

  final double x;

  @override
  void paint(Canvas canvas, Size size) {
    final position = x.clamp(1.0, size.width - 1.0);
    canvas.drawLine(
      Offset(position, 0),
      Offset(position, size.height),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 3,
    );
    canvas.drawLine(
      Offset(position, 0),
      Offset(position, size.height),
      Paint()
        ..color = Colors.black87
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _DesignerHueIndicatorPainter oldDelegate) =>
      x != oldDelegate.x;
}

Color _colorFromHex(String value) {
  final normalized = normalizeDesignerHex(value);
  if (normalized == null) return const Color(0xFF000000);
  return Color(int.parse('FF${normalized.substring(1)}', radix: 16));
}

List<int> _rgbComponents(Color color) {
  final argb = color.toARGB32();
  return [(argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF];
}

String _hexForColor(Color color) =>
    '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}';
