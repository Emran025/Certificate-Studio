part of '../screens/certificate_designer_screen.dart';

const _minimumDesignerCanvasFontSize = 8.0;
const _maximumDesignerFontSize = 512.0;

class _PropertiesPanel extends StatelessWidget {
  const _PropertiesPanel({
    required this.field,
    required this.columns,
    required this.fontFamilies,
    required this.defaultFontFamily,
    required this.onChanged,
    required this.onApplyPositionSize,
    required this.onNudge,
    required this.canvasWidth,
    required this.canvasHeight,
    required this.canvasDpi,
    required this.nudgeStep,
    required this.onPickCanvasColor,
    required this.onFontSizeEditingChanged,
    required this.hidden,
    required this.bottomBarMode,
    required this.onDismiss,
  });
  final _DesignerField? field;
  final List<String> columns;
  final List<String> fontFamilies;
  final String defaultFontFamily;
  final ValueChanged<_DesignerField> onChanged;
  final Future<void> Function(_PositionSizeResult result) onApplyPositionSize;
  final ValueChanged<Offset> onNudge;
  final double canvasWidth;
  final double canvasHeight;
  final double canvasDpi;
  final double nudgeStep;
  final Future<String?> Function() onPickCanvasColor;
  final ValueChanged<bool> onFontSizeEditingChanged;
  final bool hidden;
  final bool bottomBarMode;
  final VoidCallback onDismiss;

  double get _minimumDesignerFontSize =>
      certificateCanvasUnitsToPoints(_minimumDesignerCanvasFontSize, canvasDpi);

  Widget _buildDismissButton(BuildContext context) => IconButton(
    key: const ValueKey('designer-properties-panel-toggle'),
    tooltip: context.l10n.text('Hide properties panel'),
    visualDensity: VisualDensity.compact,
    onPressed: onDismiss,
    padding: !bottomBarMode ? null : EdgeInsets.zero,

    icon: bottomBarMode
        ? const Icon(CupertinoIcons.square_split_1x2)
        : Transform.flip(
            flipX: Directionality.of(context) == TextDirection.ltr,
            child: const Icon(CupertinoIcons.sidebar_left),
          ),
  );

  Widget _buildHeader(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        Icon(Icons.tune_rounded, size: 18, color: context.themeMutedText),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            l10n.text('Field properties'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        _buildDismissButton(context),
      ],
    );
  }

  Future<void> _openPositionSizeDialog(
    BuildContext context,
    _DesignerField selected,
  ) async {
    final result = await showDialog<_PositionSizeResult>(
      context: context,
      builder: (_) => _PositionSizeDialog(
        field: selected,
        canvasWidth: canvasWidth,
        canvasHeight: canvasHeight,
        nudgeStep: nudgeStep,
      ),
    );
    if (result != null) await onApplyPositionSize(result);
  }

  void _changeFontSize(_DesignerField selected, double delta) {
    final nextPoints =
        (certificateCanvasUnitsToPoints(selected.fontSize, canvasDpi) + delta)
            .clamp(_minimumDesignerFontSize, _maximumDesignerFontSize)
            .toDouble();
    final nextCanvasUnits = certificatePointsToCanvasUnits(
      nextPoints,
      canvasDpi,
    );
    if (nextCanvasUnits != selected.fontSize) {
      onChanged(selected.copyWith(fontSize: nextCanvasUnits));
    }
  }

  Widget _buildMoreFormattingActions(
    BuildContext context,
    _DesignerField selected,
  ) {
    final l10n = context.l10n;
    const compactActionConstraints = BoxConstraints.tightFor(
      width: 34,
      height: 36,
    );
    const compactButtonStyle = ButtonStyle(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 34,
          height: 36,
          child: PopupMenuButton<String>(
            key: const ValueKey('designer-text-case'),
            tooltip: l10n.text('Change case'),
            padding: EdgeInsets.zero,
            iconSize: 20,
            style: compactButtonStyle,
            initialValue: selected.textCase,
            onSelected: (value) =>
                onChanged(selected.copyWith(textCase: value)),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'none',
                child: Text(l10n.text('Normal case')),
              ),
              PopupMenuItem(
                value: 'upper',
                child: Text(l10n.text('Uppercase')),
              ),
              PopupMenuItem(
                value: 'lower',
                child: Text(l10n.text('Lowercase')),
              ),
              PopupMenuItem(
                value: 'title',
                child: Text(l10n.text('Title case')),
              ),
            ],
            icon: const Icon(Icons.text_fields),
          ),
        ),
        IconButton(
          key: const ValueKey('designer-clear-formatting'),
          tooltip: l10n.text('Clear formatting'),
          padding: EdgeInsets.zero,
          constraints: compactActionConstraints,
          style: compactButtonStyle,
          visualDensity: VisualDensity.compact,
          onPressed: () => onChanged(
            selected.copyWith(
              fontFamily: defaultFontFamily,
              fontSize: 28,
              color: '#20332B',
              alignment: 'left',
              verticalAlignment: 'center',
              direction: 'ltr',
              bold: false,
              italic: false,
              underline: false,
              strikethrough: false,
              textCase: 'none',
              textBackgroundColor: null,
            ),
          ),
          icon: const Icon(Icons.format_clear, size: 20),
        ),
        IconButton(
          key: const ValueKey('designer-clear-card-formatting'),
          tooltip: l10n.text('Clear card formatting'),
          padding: EdgeInsets.zero,
          constraints: compactActionConstraints,
          style: compactButtonStyle,
          visualDensity: VisualDensity.compact,
          onPressed: () =>
              onChanged(selected.copyWith(cardBackgroundColor: null)),
          icon: const Icon(Icons.layers_clear_outlined, size: 20),
        ),
      ],
    );
  }

  Widget _buildStaticTextField(BuildContext context, _DesignerField selected) =>
      Tooltip(
        message: context.l10n.text('Static text'),
        child: TextFormField(
          key: ValueKey('${selected.id}-text'),
          initialValue: selected.text,
          maxLines: bottomBarMode ? 1 : 2,
          decoration: InputDecoration(
            hintText: context.l10n.text('Static text'),
            prefixIcon: const Icon(Icons.text_fields_rounded),
            prefixIconConstraints: const BoxConstraints(minWidth: 40),
            isDense: true,
          ),
          onChanged: (value) => onChanged(selected.copyWith(text: value)),
        ),
      );

  Widget _buildPositionControls(
    BuildContext context,
    _DesignerField selected, {
    required bool spread,
  }) {
    final l10n = context.l10n;
    return Row(
      mainAxisSize: spread ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: spread
          ? MainAxisAlignment.spaceBetween
          : MainAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: l10n.text('Nudge left'),
              visualDensity: VisualDensity.compact,
              onPressed: () => onNudge(const Offset(-1, 0)),
              icon: const Icon(Icons.chevron_left),
            ),
            IconButton(
              tooltip: l10n.text('Nudge up'),
              visualDensity: VisualDensity.compact,
              onPressed: () => onNudge(const Offset(0, -1)),
              icon: const Icon(Icons.keyboard_arrow_up),
            ),
            IconButton(
              tooltip: l10n.text('Nudge down'),
              visualDensity: VisualDensity.compact,
              onPressed: () => onNudge(const Offset(0, 1)),
              icon: const Icon(Icons.keyboard_arrow_down),
            ),
            IconButton(
              tooltip: l10n.text('Nudge right'),
              visualDensity: VisualDensity.compact,
              onPressed: () => onNudge(const Offset(1, 0)),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        IconButton(
          key: const ValueKey('designer-position-size'),
          tooltip: l10n.text('Edit position and size'),
          visualDensity: VisualDensity.compact,
          onPressed: () => _openPositionSizeDialog(context, selected),
          icon: const Icon(Icons.crop_free_rounded),
        ),
      ],
    );
  }

  Widget _buildCardBackgroundColorInput(
    BuildContext context,
    _DesignerField selected,
  ) => _ColorInput(
    key: const ValueKey('designer-card-background-color-input'),
    value: selected.cardBackgroundColor,
    tooltip: context.l10n.text('Card background color'),
    onChanged: (color) =>
        onChanged(selected.copyWith(cardBackgroundColor: color)),
    onPickCanvasColor: onPickCanvasColor,
  );

  Widget _buildFontAndColorControls(
    BuildContext context,
    _DesignerField selected, {
    required bool expandFontField,
  }) {
    final fontOptions = {
      ...fontFamilies,
      if (selected.fontFamily.isNotEmpty) selected.fontFamily,
    }.toList();
    final fontField = Tooltip(
      message: context.l10n.text('Font family'),
      child: DropdownButtonFormField<String>(
        key: ValueKey('${selected.id}-font-family-${selected.fontFamily}'),
        initialValue: fontOptions.contains(selected.fontFamily)
            ? selected.fontFamily
            : null,
        isExpanded: true,
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.text_fields_rounded),
          prefixIconConstraints: BoxConstraints(minWidth: 40),
          isDense: true,
        ),
        items: [
          for (final family in fontOptions)
            DropdownMenuItem(
              value: family,
              child: Text(family, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: (value) {
          if (value != null) {
            onChanged(selected.copyWith(fontFamily: value));
          }
        },
      ),
    );
    return Row(
      mainAxisSize: expandFontField ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (expandFontField)
          Expanded(child: fontField)
        else
          SizedBox(width: 150, child: fontField),
        const SizedBox(width: AppSpacing.xs),
        _ColorInput(
          key: const ValueKey('designer-color-input'),
          value: selected.color == '#00000000' ? null : selected.color,
          tooltip: context.l10n.text('Text color'),
          onChanged: (color) =>
              onChanged(selected.copyWith(color: color ?? '#00000000')),
          onPickCanvasColor: onPickCanvasColor,
        ),
      ],
    );
  }

  Widget _buildFontSizeControls(
    BuildContext context,
    _DesignerField selected, {
    required bool expandInput,
  }) {
    final l10n = context.l10n;
    final input = Tooltip(
      message: l10n.text('Font size (pt)'),
      child: _NumberInput(
        key: ValueKey('${selected.id}-font-size'),
        label: null,
        prefixIcon: const Icon(Icons.format_size_rounded),
        suffixText: 'pt',
        isDense: true,
        value: certificateCanvasUnitsToPoints(selected.fontSize, canvasDpi),
        minValue: _minimumDesignerFontSize,
        maxValue: _maximumDesignerFontSize,
        updateOnValidInput: true,
        onEditingChanged: onFontSizeEditingChanged,
        onChanged: (value) => onChanged(
          selected.copyWith(
            fontSize: certificatePointsToCanvasUnits(value, canvasDpi),
          ),
        ),
      ),
    );
    return Row(
      mainAxisSize: expandInput ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (expandInput)
          Expanded(child: input)
        else
          SizedBox(width: 96, child: input),
        IconButton(
          key: const ValueKey('designer-font-size-decrease'),
          tooltip: l10n.text('Decrease font size'),
          visualDensity: VisualDensity.compact,
          onPressed:
              certificateCanvasUnitsToPoints(selected.fontSize, canvasDpi) <=
                  _minimumDesignerFontSize
              ? null
              : () => _changeFontSize(selected, -1),
          icon: const Icon(Icons.text_decrease),
        ),
        IconButton(
          key: const ValueKey('designer-font-size-increase'),
          tooltip: l10n.text('Increase font size'),
          visualDensity: VisualDensity.compact,
          onPressed:
              certificateCanvasUnitsToPoints(selected.fontSize, canvasDpi) >=
                  _maximumDesignerFontSize
              ? null
              : () => _changeFontSize(selected, 1),
          icon: const Icon(Icons.text_increase),
        ),
      ],
    );
  }

  static const _toggleConstraints = BoxConstraints(minWidth: 38, minHeight: 40);

  Widget _buildAlignmentAndDirectionControls(
    BuildContext context,
    _DesignerField selected,
  ) {
    final l10n = context.l10n;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ToggleButtons(
          isSelected: [
            selected.alignment == 'left',
            selected.alignment == 'center',
            selected.alignment == 'right',
            selected.alignment == 'justify',
          ],
          constraints: _toggleConstraints,
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderColor: context.themeBorder,
          selectedBorderColor: context.themePrimary,
          fillColor: context.themeSelection,
          selectedColor: context.themePrimary,
          onPressed: (index) => onChanged(
            selected.copyWith(
              alignment: const ['left', 'center', 'right', 'justify'][index],
            ),
          ),
          children: [
            Tooltip(
              message: l10n.text('Left'),
              child: const Icon(Icons.format_align_left, size: 18),
            ),
            Tooltip(
              message: l10n.text('Center'),
              child: const Icon(Icons.format_align_center, size: 18),
            ),
            Tooltip(
              message: l10n.text('Right'),
              child: const Icon(Icons.format_align_right, size: 18),
            ),
            Tooltip(
              message: l10n.text('Justify'),
              child: const Icon(Icons.format_align_justify, size: 18),
            ),
          ],
        ),
        const SizedBox(width: AppSpacing.xxs),
        ToggleButtons(
          isSelected: [
            selected.direction != 'rtl',
            selected.direction == 'rtl',
          ],
          constraints: _toggleConstraints,
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderColor: context.themeBorder,
          selectedBorderColor: context.themePrimary,
          fillColor: context.themeSelection,
          selectedColor: context.themePrimary,
          onPressed: (index) => onChanged(
            selected.copyWith(direction: index == 0 ? 'ltr' : 'rtl'),
          ),
          children: [
            Tooltip(
              message: l10n.text('LTR'),
              child: const Icon(Icons.format_textdirection_l_to_r, size: 18),
            ),
            Tooltip(
              message: l10n.text('RTL'),
              child: const Icon(Icons.format_textdirection_r_to_l, size: 18),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildVerticalAlignmentAndMoreControls(
    BuildContext context,
    _DesignerField selected, {
    required bool expandTrailing,
  }) {
    final l10n = context.l10n;
    final moreActions = _buildMoreFormattingActions(context, selected);
    return Row(
      mainAxisSize: expandTrailing ? MainAxisSize.max : MainAxisSize.min,
      children: [
        ToggleButtons(
          key: const ValueKey('designer-vertical-alignment'),
          isSelected: [
            selected.verticalAlignment == 'top',
            selected.verticalAlignment == 'center',
            selected.verticalAlignment == 'bottom',
          ],
          constraints: _toggleConstraints,
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderColor: context.themeBorder,
          selectedBorderColor: context.themePrimary,
          fillColor: context.themeSelection,
          selectedColor: context.themePrimary,
          onPressed: (index) => onChanged(
            selected.copyWith(
              verticalAlignment: const ['top', 'center', 'bottom'][index],
            ),
          ),
          children: [
            Tooltip(
              message: l10n.text('Align text top'),
              child: const Icon(Icons.vertical_align_top),
            ),
            Tooltip(
              message: l10n.text('Align text center vertically'),
              child: const Icon(Icons.vertical_align_center),
            ),
            Tooltip(
              message: l10n.text('Align text bottom'),
              child: const Icon(Icons.vertical_align_bottom),
            ),
          ],
        ),
        if (expandTrailing)
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: moreActions,
            ),
          )
        else ...[
          const SizedBox(width: AppSpacing.xxs),
          moreActions,
        ],
      ],
    );
  }

  Widget _buildStyleAndBackgroundControls(
    BuildContext context,
    _DesignerField selected,
  ) {
    final l10n = context.l10n;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ToggleButtons(
          isSelected: [
            selected.bold,
            selected.italic,
            selected.underline,
            selected.strikethrough,
          ],
          constraints: _toggleConstraints,
          borderRadius: BorderRadius.circular(AppRadius.input),
          borderColor: context.themeBorder,
          selectedBorderColor: context.themePrimary,
          fillColor: context.themeSelection,
          selectedColor: context.themePrimary,
          onPressed: (index) {
            switch (index) {
              case 0:
                onChanged(selected.copyWith(bold: !selected.bold));
                break;
              case 1:
                onChanged(selected.copyWith(italic: !selected.italic));
                break;
              case 2:
                onChanged(selected.copyWith(underline: !selected.underline));
                break;
              case 3:
                onChanged(
                  selected.copyWith(strikethrough: !selected.strikethrough),
                );
                break;
            }
          },
          children: [
            Tooltip(
              message: l10n.text('Bold'),
              child: const Icon(Icons.format_bold, size: 18),
            ),
            Tooltip(
              message: l10n.text('Italic'),
              child: const Icon(Icons.format_italic, size: 18),
            ),
            Tooltip(
              message: l10n.text('Underline'),
              child: const Icon(Icons.format_underlined, size: 18),
            ),
            Tooltip(
              message: l10n.text('Strikethrough'),
              child: const Icon(Icons.format_strikethrough, size: 18),
            ),
          ],
        ),
        const SizedBox(width: AppSpacing.xs),
        _ColorInput(
          key: const ValueKey('designer-text-background-color-input'),
          value: selected.textBackgroundColor,
          tooltip: l10n.text('Text background color'),
          onChanged: (color) =>
              onChanged(selected.copyWith(textBackgroundColor: color)),
          onPickCanvasColor: onPickCanvasColor,
        ),
        const SizedBox(width: AppSpacing.xxs),
        _buildCardBackgroundColorInput(context, selected),
      ],
    );
  }

  Widget _buildBottomBar(BuildContext context, _DesignerField? selected) {
    final l10n = context.l10n;
    final divider = Container(
      width: 1,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      color: context.themeBorder,
    );
    late final Widget content;
    if (selected == null) {
      content = Row(
        children: [
          Icon(Icons.tune_rounded, size: 18, color: context.themeMutedText),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              l10n.text('Select a field to edit its properties.'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: context.themeMutedText),
            ),
          ),
          _buildDismissButton(context),
        ],
      );
    } else {
      final groups = <Widget>[
        if (!selected.qr && selected.text.isNotEmpty)
          SizedBox(width: 170, child: _buildStaticTextField(context, selected)),
        _buildPositionControls(context, selected, spread: false),
        if (selected.qr) _buildCardBackgroundColorInput(context, selected),
        if (!selected.qr) ...[
          _buildFontAndColorControls(context, selected, expandFontField: false),
          _buildFontSizeControls(context, selected, expandInput: false),
          _buildAlignmentAndDirectionControls(context, selected),
          _buildVerticalAlignmentAndMoreControls(
            context,
            selected,
            expandTrailing: false,
          ),
          _buildStyleAndBackgroundControls(context, selected),
        ],
      ];
      content = Row(
        children: [
          Expanded(
            child: ScrollConfiguration(
              behavior: ScrollConfiguration.of(context).copyWith(
                dragDevices: const {
                  PointerDeviceKind.touch,
                  PointerDeviceKind.mouse,
                  PointerDeviceKind.trackpad,
                  PointerDeviceKind.stylus,
                },
              ),
              child: SingleChildScrollView(
                key: const ValueKey('designer-properties-bottom-bar-scroll'),
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < groups.length; i++) ...[
                      if (i > 0) divider,
                      groups[i],
                    ],
                  ],
                ),
              ),
            ),
          ),
          divider,
          _buildDismissButton(context),
        ],
      );
    }
    return DecoratedBox(
      key: const ValueKey('designer-properties-bottom-bar'),
      decoration: BoxDecoration(
        color: context.themeSurface,
        border: Border(top: BorderSide(color: context.themeBorder)),
      ),
      child: SafeArea(
        top: false,
        left: false,
        right: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xs),
          child: content,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selected = field;
    final l10n = context.l10n;
    if (hidden) return const SizedBox.shrink();
    if (bottomBarMode) return _buildBottomBar(context, selected);
    if (selected == null) {
      return Container(
        padding: const EdgeInsets.all(AppSpacing.sm),
        decoration: BoxDecoration(
          color: context.themeSurface,
          border: BorderDirectional(
            start: BorderSide(color: context.themeBorder),
          ),
        ),
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: Center(
                child: Text(
                  l10n.text('Select a field to edit its properties.'),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: context.themeSurface,
        border: BorderDirectional(
          start: BorderSide(color: context.themeBorder),
        ),
      ),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          _buildHeader(context),
          const SizedBox(height: AppSpacing.xs),
          if (!selected.qr && selected.text.isNotEmpty) ...[
            _buildStaticTextField(context, selected),
            const SizedBox(height: AppSpacing.xs),
          ],
          _buildPositionControls(context, selected, spread: true),
          if (selected.qr) ...[
            const SizedBox(height: AppSpacing.xs),
            Row(children: [_buildCardBackgroundColorInput(context, selected)]),
          ],
          if (!selected.qr) ...[
            const SizedBox(height: AppSpacing.xs),
            _buildFontAndColorControls(
              context,
              selected,
              expandFontField: true,
            ),
            const SizedBox(height: AppSpacing.xs),
            _buildFontSizeControls(context, selected, expandInput: true),
            const SizedBox(height: AppSpacing.xs),
            _buildAlignmentAndDirectionControls(context, selected),
            const SizedBox(height: AppSpacing.xs),
            _buildVerticalAlignmentAndMoreControls(
              context,
              selected,
              expandTrailing: true,
            ),
            const SizedBox(height: AppSpacing.xs),
            _buildStyleAndBackgroundControls(context, selected),
          ],
        ],
      ),
    );
  }
}

class _ColorInput extends StatefulWidget {
  const _ColorInput({
    super.key,
    required this.value,
    required this.tooltip,
    required this.onChanged,
    required this.onPickCanvasColor,
  });

  final String? value;
  final String tooltip;
  final ValueChanged<String?> onChanged;
  final Future<String?> Function() onPickCanvasColor;

  @override
  State<_ColorInput> createState() => _ColorInputState();
}

class _ColorInputState extends State<_ColorInput> with WidgetsBindingObserver {
  final _store = RecentDesignerColorStore();
  final _anchorKey = GlobalKey();
  final _pickerFocusNode = FocusNode();
  FocusNode? _focusBeforePicker;
  late final TextEditingController _hexController;
  List<String> _recentColors = const [];
  List<String> _savedRecentColors = const [];
  bool _recentColorsCleared = false;
  bool _draftIsTransparent = false;
  String _draftHex = '#000000';
  String? _hexError;
  OverlayEntry? _pickerEntry;
  bool _pickerOpen = false;
  bool _isApplying = false;

  String get _currentHex => widget.value == null
      ? '#000000'
      : normalizeDesignerHex(widget.value!) ?? '#000000';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _draftHex = _currentHex;
    _draftIsTransparent = widget.value == null;
    _hexController = TextEditingController(text: _draftHex);
    unawaited(_loadRecentColors());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.of(context);
    if (_pickerOpen) _refreshPickerEntry();
  }

  @override
  void didChangeMetrics() {
    if (_pickerOpen) _refreshPickerEntry();
  }

  @override
  void didUpdateWidget(covariant _ColorInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value && !_pickerOpen) {
      _draftHex = _currentHex;
      _draftIsTransparent = widget.value == null;
      _hexError = null;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _removePickerEntry(restoreFocus: false);
    _pickerFocusNode.dispose();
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
      _draftIsTransparent = false;
      _hexError = null;
      _replaceHexText(normalized);
    });
    _refreshPickerEntry();
  }

  void _handleHexChanged(String value) {
    final normalized = normalizeDesignerHex(value);
    setState(() {
      _draftIsTransparent = false;
      if (normalized == null) {
        _hexError = 'Enter a valid HEX color such as #1A2B3C.';
      } else {
        _draftHex = normalized;
        _draftIsTransparent = false;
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
      _draftIsTransparent = widget.value == null;
      _hexError = null;
      _replaceHexText(_draftHex);
    }
    _focusBeforePicker = FocusManager.instance.primaryFocus;
    _pickerOpen = true;
    _pickerEntry = OverlayEntry(
      builder: (overlayContext) {
        // Ancestor MediaQueries may remove viewInsets after Scaffold resizes
        // its body, even though this floating overlay still spans the full view.
        // Read the raw FlutterView metrics so keyboard geometry is not lost.
        final view = View.of(overlayContext);
        final viewInsets = MediaQueryData.fromView(view).viewInsets;
        final screen = overlayObject.size;
        final viewport = Size(
          screen.width,
          math.max(1.0, screen.height - viewInsets.bottom),
        );
        final anchor =
            anchorObject.localToGlobal(Offset.zero, ancestor: overlayObject) &
            anchorObject.size;
        final pickerSize = _designerColorPickerSize(viewport);
        final width = pickerSize.width;
        final maxHeight = pickerSize.height;
        var left = anchor.left;
        if (left + width > viewport.width - AppSpacing.sm) {
          left = anchor.right - width;
        }
        left = left.clamp(
          AppSpacing.sm,
          math.max(AppSpacing.sm, viewport.width - width - AppSpacing.sm),
        );
        var top = anchor.bottom + AppSpacing.xs;
        if (top + maxHeight > viewport.height - AppSpacing.sm) {
          top = anchor.top - maxHeight - AppSpacing.xs;
        }
        top = top.clamp(
          AppSpacing.sm,
          math.max(AppSpacing.sm, viewport.height - maxHeight - AppSpacing.sm),
        );

        return Focus(
          focusNode: _pickerFocusNode,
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
                  title: widget.tooltip,
                  draftHex: _draftHex,
                  recentColors: _recentColors,
                  recentColorsCleared: _recentColorsCleared,
                  hexController: _hexController,
                  hexError: _hexError,
                  viewportSize: viewport,
                  canClear: true,
                  isTransparent: _draftIsTransparent,
                  onSelectTransparent: _selectTransparent,
                  canApply:
                      !_isApplying &&
                      _hexError == null &&
                      normalizeDesignerHex(_hexController.text) != null,
                  onSelectColor: _setDraft,
                  onHexChanged: _handleHexChanged,
                  onClearRecent: _clearRecentColors,
                  onMoreColors: _openAdvancedPicker,
                  onPickFromCanvas: _beginCanvasColorPick,
                  onApply: _applyDraft,
                  onCancel: _cancelPicker,
                  onClearColor: _clearColor,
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

  void _removePickerEntry({bool restoreFocus = true}) {
    final entry = _pickerEntry;
    final focusToRestore = _focusBeforePicker;
    _pickerEntry = null;
    _focusBeforePicker = null;
    _pickerOpen = false;
    _pickerFocusNode.unfocus();
    entry?.remove();
    entry?.dispose();
    if (restoreFocus &&
        focusToRestore != null &&
        focusToRestore.context != null &&
        focusToRestore.canRequestFocus) {
      focusToRestore.requestFocus();
    }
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

  void _clearColor() {
    if (_isApplying) return;
    widget.onChanged(null);
    _cancelPicker();
  }

  void _selectTransparent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pickerOpen) return;
      setState(() {
        _draftIsTransparent = true;
        _hexError = null;
      });
      _pickerEntry?.markNeedsBuild();
    });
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
    _removePickerEntry();
    final selected = await widget.onPickCanvasColor();
    if (!mounted) return;
    if (selected != null) _setDraft(selected);
    _showPicker(resetDraft: false);
    if (selected == null) _setDraft(previousDraft);
  }

  Future<void> _applyDraft() async {
    if (_isApplying) return;
    final isTransparent = _draftIsTransparent;
    final value = isTransparent
        ? null
        : normalizeDesignerHex(_hexController.text);
    if (!isTransparent && (value == null || _hexError != null)) return;
    setState(() => _isApplying = true);
    widget.onChanged(value);
    _removePickerEntry();
    List<String>? colors;
    try {
      colors = await _store.add(
        isTransparent ? RecentDesignerColorStore.transparentColor : value!,
        clearPrevious: _recentColorsCleared,
      );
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
  Widget build(BuildContext context) => Semantics(
    value: widget.value == null
        ? context.l10n.text('Transparent')
        : _currentHex,
    child: IconButton(
      key: _anchorKey,
      tooltip: widget.value == null
          ? context.l10n.text('Transparent')
          : widget.tooltip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 34, height: 34),
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      visualDensity: VisualDensity.compact,
      onPressed: _isApplying ? null : _showPicker,
      icon: Container(
        width: 26,
        height: 26,
        decoration: BoxDecoration(
          color: widget.value == null
              ? context.themeSurface
              : _colorFromHex(_currentHex),
          shape: BoxShape.circle,
          border: Border.all(color: context.themeBorder),
        ),
        child: widget.value == null
            ? Icon(
                Icons.format_color_reset_outlined,
                size: 16,
                color: context.themeMutedText,
              )
            : null,
      ),
    ),
  );
}

class _NumberInput extends StatefulWidget {
  const _NumberInput({
    super.key,
    this.label,
    required this.value,
    required this.onChanged,
    this.prefixIcon,
    this.suffixText,
    this.isDense = false,
    this.minValue,
    this.maxValue,
    this.updateOnValidInput = false,
    this.onEditingChanged,
  });
  final String? label;
  final double value;
  final ValueChanged<double> onChanged;
  final Widget? prefixIcon;
  final String? suffixText;
  final bool isDense;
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
    decoration: InputDecoration(
      labelText: widget.label,
      prefixIcon: widget.prefixIcon,
      suffixText: widget.suffixText,
      prefixIconConstraints: widget.prefixIcon == null
          ? null
          : const BoxConstraints(minWidth: 36, minHeight: 40),
      isDense: widget.isDense,
      contentPadding: widget.isDense
          ? const EdgeInsets.symmetric(horizontal: AppSpacing.xs)
          : null,
    ),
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
