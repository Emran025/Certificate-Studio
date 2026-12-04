part of '../screens/certificate_designer_screen.dart';

const _minimumDesignerFontSize = 8.0;
const _maximumDesignerFontSize = 512.0;

class _PropertiesPanel extends StatelessWidget {
  const _PropertiesPanel({
    required this.field,
    required this.columns,
    required this.fontFamilies,
    required this.onChanged,
    required this.onPickCanvasColor,
    required this.colorPickRestoreHex,
    required this.colorPickRestoreRequest,
    required this.onColorPickRestored,
    required this.onDelete,
    required this.onFontSizeEditingChanged,
  });
  final _DesignerField? field;
  final List<String> columns;
  final List<String> fontFamilies;
  final ValueChanged<_DesignerField> onChanged;
  final Future<String?> Function(String draftHex) onPickCanvasColor;
  final String? colorPickRestoreHex;
  final int colorPickRestoreRequest;
  final ValueChanged<int> onColorPickRestored;
  final VoidCallback onDelete;
  final ValueChanged<bool> onFontSizeEditingChanged;
  @override
  Widget build(BuildContext context) {
    final selected = field;
    if (selected == null) {
      return Center(
        child: Text(
          context.l10n.text('Select a field to edit its properties.'),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: context.themeSurface,
        border: Border(left: BorderSide(color: context.themeBorder)),
      ),
      child: ListView(
        children: [
          Text(
            'Field properties',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          if (!selected.qr && selected.text.isEmpty)
            DropdownButtonFormField<String>(
              initialValue: columns.contains(selected.source)
                  ? selected.source
                  : null,
              decoration: InputDecoration(
                labelText: context.l10n.text('Data source field'),
              ),
              items: [
                for (final column in columns)
                  DropdownMenuItem(value: column, child: Text(column)),
              ],
              onChanged: (value) {
                if (value != null) {
                  onChanged(
                    selected.copyWith(
                      source: value,
                      className: canonicalFieldClassId(value),
                    ),
                  );
                }
              },
            ),
          if (!selected.qr && selected.text.isNotEmpty)
            TextFormField(
              key: ValueKey('${selected.id}-text'),
              initialValue: selected.text,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: context.l10n.text('Static text'),
              ),
              onChanged: (value) => onChanged(selected.copyWith(text: value)),
            ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            context.l10n.text('Position and size'),
            style: Theme.of(context).textTheme.labelLarge,
          ),
          Row(
            children: [
              Expanded(
                child: _NumberInput(
                  key: ValueKey('${selected.id}-x'),
                  label: 'X',
                  value: selected.x,
                  onChanged: (value) => onChanged(selected.copyWith(x: value)),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _NumberInput(
                  key: ValueKey('${selected.id}-y'),
                  label: 'Y',
                  value: selected.y,
                  onChanged: (value) => onChanged(selected.copyWith(y: value)),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: _NumberInput(
                  key: ValueKey('${selected.id}-width'),
                  label: context.l10n.text('Width'),
                  value: selected.width,
                  onChanged: (value) => onChanged(
                    selected.copyWith(
                      width: value,
                      height: selected.qr ? value : selected.height,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _NumberInput(
                  key: ValueKey('${selected.id}-height'),
                  label: context.l10n.text('Height'),
                  value: selected.height,
                  onChanged: (value) => onChanged(
                    selected.copyWith(
                      width: selected.qr ? value : selected.width,
                      height: value,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (!selected.qr) ...[
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: selected.fontFamily,
              decoration: InputDecoration(
                labelText: context.l10n.text('Font family'),
              ),
              isExpanded: true,
              items: [
                for (final family in fontFamilies)
                  DropdownMenuItem(value: family, child: Text(family)),
              ],
              onChanged: (value) {
                if (value != null) {
                  onChanged(selected.copyWith(fontFamily: value));
                }
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            _NumberInput(
              key: ValueKey('${selected.id}-font-size'),
              label: context.l10n.text('Font size'),
              value: selected.fontSize,
              minValue: _minimumDesignerFontSize,
              maxValue: _maximumDesignerFontSize,
              updateOnValidInput: true,
              onEditingChanged: onFontSizeEditingChanged,
              onChanged: (value) =>
                  onChanged(selected.copyWith(fontSize: value)),
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: selected.alignment,
              decoration: InputDecoration(
                labelText: context.l10n.text('Text alignment'),
              ),
              items: [
                DropdownMenuItem(
                  value: 'left',
                  child: Text(context.l10n.text('Left')),
                ),
                DropdownMenuItem(
                  value: 'center',
                  child: Text(context.l10n.text('Center')),
                ),
                DropdownMenuItem(
                  value: 'right',
                  child: Text(context.l10n.text('Right')),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  onChanged(selected.copyWith(alignment: value));
                }
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            DropdownButtonFormField<String>(
              initialValue: selected.direction,
              decoration: InputDecoration(
                labelText: context.l10n.text('Text direction'),
              ),
              items: [
                DropdownMenuItem(
                  value: 'ltr',
                  child: Text(context.l10n.text('LTR')),
                ),
                DropdownMenuItem(
                  value: 'rtl',
                  child: Text(context.l10n.text('RTL')),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  onChanged(selected.copyWith(direction: value));
                }
              },
            ),
            const SizedBox(height: AppSpacing.xs),
            Material(
              color: Colors.transparent,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.l10n.text('Bold')),
                value: selected.bold,
                onChanged: (value) => onChanged(selected.copyWith(bold: value)),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Material(
              color: Colors.transparent,
              child: SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(context.l10n.text('Italic')),
                value: selected.italic,
                onChanged: (value) =>
                    onChanged(selected.copyWith(italic: value)),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _ColorInput(
              key: const ValueKey('designer-color-input'),
              value: selected.color,
              onChanged: (color) => onChanged(selected.copyWith(color: color)),
              onPickCanvasColor: onPickCanvasColor,
              colorPickRestoreHex: colorPickRestoreHex,
              colorPickRestoreRequest: colorPickRestoreRequest,
              onColorPickRestored: onColorPickRestored,
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: onDelete,
            icon: const Icon(Icons.delete_outline),
            label: Text(context.l10n.text('Delete field')),
          ),
        ],
      ),
    );
  }
}

class _ColorInput extends StatefulWidget {
  const _ColorInput({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onPickCanvasColor,
    required this.colorPickRestoreHex,
    required this.colorPickRestoreRequest,
    required this.onColorPickRestored,
  });

  final String value;
  final ValueChanged<String> onChanged;
  final Future<String?> Function(String draftHex) onPickCanvasColor;
  final String? colorPickRestoreHex;
  final int colorPickRestoreRequest;
  final ValueChanged<int> onColorPickRestored;

  @override
  State<_ColorInput> createState() => _ColorInputState();
}

class _ColorInputState extends State<_ColorInput> {
  final _store = RecentDesignerColorStore();
  final _anchorKey = GlobalKey();
  late final TextEditingController _hexController;
  List<String> _recentColors = const [];
  List<String> _savedRecentColors = const [];
  bool _recentColorsCleared = false;
  String _draftHex = '#000000';
  String? _hexError;
  OverlayEntry? _pickerEntry;
  bool _pickerOpen = false;
  bool _isApplying = false;

  String get _currentHex => normalizeDesignerHex(widget.value) ?? '#000000';
  String get _automaticHex =>
      _recentColors.isEmpty ? _currentHex : _recentColors.first;

  @override
  void initState() {
    super.initState();
    _draftHex = _currentHex;
    _hexController = TextEditingController(text: _draftHex);
    if (widget.colorPickRestoreHex != null) {
      _scheduleColorPickRestore(
        widget.colorPickRestoreHex!,
        widget.colorPickRestoreRequest,
      );
    }
    unawaited(_loadRecentColors());
  }

  @override
  void didUpdateWidget(covariant _ColorInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && !_pickerOpen) {
      _draftHex = _currentHex;
      _replaceHexText(_draftHex);
      _hexError = null;
    }
    if (oldWidget.colorPickRestoreRequest != widget.colorPickRestoreRequest &&
        widget.colorPickRestoreHex != null) {
      _scheduleColorPickRestore(
        widget.colorPickRestoreHex!,
        widget.colorPickRestoreRequest,
      );
    }
  }

  @override
  void dispose() {
    _removePickerEntry();
    _hexController.dispose();
    super.dispose();
  }

  Future<void> _loadRecentColors() async {
    List<String> colors;
    try {
      colors = await _store.read();
    } catch (_) {
      colors = const [];
    }
    if (!mounted) return;
    setState(() {
      _savedRecentColors = colors;
      if (!_recentColorsCleared) _recentColors = colors;
    });
    _refreshPickerEntry();
  }

  void _replaceHexText(String value) {
    if (_hexController.text == value) return;
    _hexController.value = TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }

  void _setDraft(String value) {
    final normalized = normalizeDesignerHex(value);
    if (normalized == null) return;
    setState(() {
      _draftHex = normalized;
      _hexError = null;
      _replaceHexText(normalized);
    });
    _refreshPickerEntry();
  }

  void _handleHexChanged(String value) {
    final normalized = normalizeDesignerHex(value);
    setState(() {
      if (normalized == null) {
        _hexError = 'Enter a valid HEX color such as #1A2B3C.';
      } else {
        _draftHex = normalized;
        _hexError = null;
      }
    });
    _refreshPickerEntry();
  }

  void _showPicker({bool resetDraft = true}) {
    if (_pickerOpen || _isApplying) return;
    final anchorContext = _anchorKey.currentContext;
    final overlay = Overlay.of(context, rootOverlay: true);
    final anchorObject = anchorContext?.findRenderObject();
    final overlayObject = overlay.context.findRenderObject();
    if (anchorObject is! RenderBox || overlayObject is! RenderBox) return;

    if (resetDraft) {
      _draftHex = _currentHex;
      _hexError = null;
      _replaceHexText(_draftHex);
    }
    _pickerOpen = true;
    _pickerEntry = OverlayEntry(
      builder: (overlayContext) {
        final media = MediaQuery.of(overlayContext);
        final screen = overlayObject.size;
        final viewport = Size(
          screen.width,
          math.max(1.0, screen.height - media.viewInsets.bottom),
        );
        final anchor =
            anchorObject.localToGlobal(Offset.zero, ancestor: overlayObject) &
            anchorObject.size;
        final pickerSize = _designerColorPickerSize(viewport);
        final width = pickerSize.width;
        final maxHeight = pickerSize.height;
        var left = anchor.left;
        if (left + width > viewport.width - 12) left = anchor.right - width;
        left = left.clamp(12.0, math.max(12.0, viewport.width - width - 12));
        var top = anchor.bottom + 8;
        if (top + maxHeight > viewport.height - 12) {
          top = anchor.top - maxHeight - 8;
        }
        top = top.clamp(12.0, math.max(12.0, viewport.height - maxHeight - 12));

        return Focus(
          autofocus: true,
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent &&
                event.logicalKey == LogicalKeyboardKey.escape) {
              _cancelPicker();
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _cancelPicker,
                  child: const ColoredBox(color: Colors.transparent),
                ),
              ),
              Positioned(
                left: left,
                top: top,
                width: width,
                child: DesignerColorPickerPanel(
                  draftHex: _draftHex,
                  automaticHex: _automaticHex,
                  automaticUsesFallback: _recentColors.isEmpty,
                  recentColors: _recentColors,
                  recentColorsCleared: _recentColorsCleared,
                  hexController: _hexController,
                  hexError: _hexError,
                  viewportSize: viewport,
                  canApply:
                      !_isApplying &&
                      _hexError == null &&
                      normalizeDesignerHex(_hexController.text) != null,
                  onAutomatic: () => _setDraft(_automaticHex),
                  onSelectColor: _setDraft,
                  onHexChanged: _handleHexChanged,
                  onClearRecent: _clearRecentColors,
                  onMoreColors: _openAdvancedPicker,
                  onPickFromCanvas: _beginCanvasColorPick,
                  onApply: _applyDraft,
                  onCancel: _cancelPicker,
                ),
              ),
            ],
          ),
        );
      },
    );
    overlay.insert(_pickerEntry!);
  }

  void _refreshPickerEntry() => _pickerEntry?.markNeedsBuild();

  void _removePickerEntry() {
    final entry = _pickerEntry;
    _pickerEntry = null;
    _pickerOpen = false;
    entry?.remove();
    entry?.dispose();
  }

  void _cancelPicker() {
    if (_recentColorsCleared) {
      setState(() {
        _recentColors = _savedRecentColors;
        _recentColorsCleared = false;
      });
    }
    _removePickerEntry();
  }

  void _clearRecentColors() {
    setState(() {
      _recentColors = const [];
      _recentColorsCleared = true;
    });
    _refreshPickerEntry();
  }

  Future<void> _openAdvancedPicker() async {
    final selected = await showDialog<String>(
      context: context,
      builder: (context) => AdvancedDesignerColorDialog(initialHex: _draftHex),
    );
    if (selected != null && mounted) _setDraft(selected);
  }

  Future<void> _beginCanvasColorPick() async {
    if (_isApplying) return;
    final previousDraft = _draftHex;
    final restoreRequest = widget.colorPickRestoreRequest;
    _removePickerEntry();
    final selected = await widget.onPickCanvasColor(previousDraft);
    if (!mounted) return;
    if (widget.colorPickRestoreRequest != restoreRequest) return;
    if (selected != null) _setDraft(selected);
    _showPicker(resetDraft: false);
    if (selected == null) _setDraft(previousDraft);
  }

  void _scheduleColorPickRestore(String color, int request) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final normalized = normalizeDesignerHex(color);
      if (normalized == null) return;
      _setDraft(normalized);
      _showPicker(resetDraft: false);
      widget.onColorPickRestored(request);
    });
  }

  Future<void> _applyDraft() async {
    if (_isApplying) return;
    final value = normalizeDesignerHex(_hexController.text);
    if (value == null || _hexError != null) return;
    setState(() => _isApplying = true);
    widget.onChanged(value);
    _removePickerEntry();
    List<String>? colors;
    try {
      colors = await _store.add(value, clearPrevious: _recentColorsCleared);
    } catch (_) {
      // Applying the color should not fail because local history could not save.
    }
    if (!mounted) return;
    setState(() {
      if (colors != null) _savedRecentColors = colors;
      _recentColors = colors ?? _savedRecentColors;
      _recentColorsCleared = false;
      _isApplying = false;
    });
    if (colors == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.text(
              'Color applied, but recent colors could not be saved.',
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: InkWell(
          key: _anchorKey,
          onTap: _isApplying ? null : _showPicker,
          borderRadius: BorderRadius.circular(AppRadius.input),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: context.l10n.text('Text color'),
              suffixIcon: const Icon(Icons.arrow_drop_down),
            ),
            child: Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: _colorFromHex(_currentHex),
                    shape: BoxShape.circle,
                    border: Border.all(color: context.themeBorder),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(_currentHex),
              ],
            ),
          ),
        ),
      ),
      IconButton(
        tooltip: context.l10n.text('Pick color from design'),
        onPressed: _isApplying ? null : _beginCanvasColorPick,
        icon: const Icon(Icons.colorize),
      ),
    ],
  );
}

class _NumberInput extends StatefulWidget {
  const _NumberInput({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.minValue,
    this.maxValue,
    this.updateOnValidInput = false,
    this.onEditingChanged,
  });
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final double? minValue;
  final double? maxValue;
  final bool updateOnValidInput;
  final ValueChanged<bool>? onEditingChanged;
  @override
  State<_NumberInput> createState() => _NumberInputState();
}

class _NumberInputState extends State<_NumberInput> {
  late final TextEditingController _controller = TextEditingController(
    text: _formatValue(widget.value),
  );
  late final FocusNode _focusNode = FocusNode();
  double? _pendingValue;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
  }

  void _handleFocusChange() {
    if (!_focusNode.hasFocus) {
      _commit();
      widget.onEditingChanged?.call(false);
    } else {
      widget.onEditingChanged?.call(true);
    }
  }

  static String _formatValue(double value) => value == value.roundToDouble()
      ? value.round().toString()
      : value.toString();

  void _commit() {
    final candidate = _pendingValue ?? double.tryParse(_controller.text.trim());
    if (candidate == null) {
      _controller.value = TextEditingValue(
        text: _formatValue(widget.value),
        selection: TextSelection.collapsed(
          offset: _formatValue(widget.value).length,
        ),
      );
      return;
    }
    final value = _constrain(candidate);
    _pendingValue = null;
    widget.onChanged(value);
    final text = _formatValue(value);
    if (_controller.text != text) {
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  double _constrain(double value) {
    final minimum = widget.minValue;
    if (minimum != null && value < minimum) value = minimum;
    final maximum = widget.maxValue;
    if (maximum != null && value > maximum) value = maximum;
    return value;
  }

  @override
  void didUpdateWidget(covariant _NumberInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The parent rebuilds after every valid keystroke. Never replace the
    // controller text while the user is editing, otherwise deleting a value
    // or inserting a digit moves the caret and restores the previous value.
    if (oldWidget.value != widget.value && !_focusNode.hasFocus) {
      final text = _formatValue(widget.value);
      _controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    focusNode: _focusNode,
    decoration: InputDecoration(labelText: widget.label),
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    textInputAction: TextInputAction.done,
    onChanged: (text) {
      final value = double.tryParse(text.trim());
      _pendingValue = value;
      if (widget.updateOnValidInput && value != null) {
        widget.onChanged(_constrain(value));
      }
    },
    onEditingComplete: _commit,
  );
}
