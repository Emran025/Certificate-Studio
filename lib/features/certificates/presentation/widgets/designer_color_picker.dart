part of '../screens/certificate_designer_screen.dart';

const _colorPickerViewportInset = 12.0;
const _colorPickerMaximumWidth = 380.0;
const _colorPickerMaximumHeight = 580.0;

Size _designerColorPickerSize(Size viewport) => Size(
  math.min(
    _colorPickerMaximumWidth,
    math.max(1.0, viewport.width - _colorPickerViewportInset * 2),
  ),
  math.min(
    _colorPickerMaximumHeight,
    math.max(1.0, viewport.height - _colorPickerViewportInset * 2),
  ),
);

class DesignerColorPickerPanel extends StatelessWidget {
  const DesignerColorPickerPanel({
    super.key,
    required this.draftHex,
    required this.automaticHex,
    required this.automaticUsesFallback,
    required this.recentColors,
    required this.recentColorsCleared,
    required this.hexController,
    required this.hexError,
    required this.canApply,
    this.viewportSize,
    required this.onAutomatic,
    required this.onSelectColor,
    required this.onHexChanged,
    required this.onClearRecent,
    required this.onMoreColors,
    required this.onPickFromCanvas,
    required this.onApply,
    required this.onCancel,
  });

  final String draftHex;
  final String automaticHex;
  final bool automaticUsesFallback;
  final List<String> recentColors;
  final bool recentColorsCleared;
  final TextEditingController hexController;
  final String? hexError;
  final bool canApply;
  final Size? viewportSize;
  final VoidCallback onAutomatic;
  final ValueChanged<String> onSelectColor;
  final ValueChanged<String> onHexChanged;
  final VoidCallback onClearRecent;
  final VoidCallback onMoreColors;
  final VoidCallback onPickFromCanvas;
  final VoidCallback onApply;
  final VoidCallback onCancel;

  static const _standardColors = <Color>[
    Color(0xFF000000),
    Color(0xFFFFFFFF),
    Color(0xFF5B6573),
    Color(0xFFBFC6CE),
    Color(0xFF7A1F1F),
    Color(0xFFE53935),
    Color(0xFFEF6C00),
    Color(0xFFF6C445),
    Color(0xFF2E7D32),
    Color(0xFF00A884),
    Color(0xFF1565C0),
    Color(0xFF6A1B9A),
  ];

  static const _paletteHues = <double>[
    0,
    25,
    45,
    60,
    95,
    125,
    155,
    180,
    200,
    220,
    240,
    265,
    285,
    310,
    335,
  ];
  static const _paletteValues = <double>[.98, .84, .70, .56, .42, .28];

  static List<Color> get _spectrumColors => [
    for (final hue in _paletteHues)
      for (final brightness in _paletteValues)
        HSVColor.fromAHSV(1, hue, .82, brightness).toColor(),
  ];

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final pickerSize = _designerColorPickerSize(viewportSize ?? screen);
    final theme = Theme.of(context);

    return Material(
      key: const ValueKey('designer-color-picker'),
      elevation: 14,
      color: context.themeSurface,
      shadowColor: Colors.black.withValues(alpha: .22),
      borderRadius: BorderRadius.circular(AppRadius.card),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: pickerSize.width,
          maxHeight: pickerSize.height,
        ),
        child: SizedBox(
          width: pickerSize.width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildHeader(context),
              Flexible(
                fit: FlexFit.loose,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.xs,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionLabel(context, 'Automatic'),
                      const SizedBox(height: AppSpacing.xs),
                      _automaticChoice(context),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: _sectionLabel(context, 'Recent colors'),
                          ),
                          if (recentColors.isNotEmpty)
                            IconButton(
                              tooltip: context.l10n.text('Clear recent colors'),
                              visualDensity: VisualDensity.compact,
                              onPressed: onClearRecent,
                              icon: const Icon(Icons.delete_outline, size: 18),
                            ),
                        ],
                      ),
                      if (recentColors.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            context.l10n.text(
                              recentColorsCleared
                                  ? 'Recent colors will be cleared when you apply.'
                                  : 'No recent colors yet.',
                            ),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: context.themeMutedText,
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [
                              for (final hex in recentColors)
                                _colorSwatch(
                                  context,
                                  hex,
                                  size: 34,
                                  selected: hex == draftHex,
                                  onTap: () => onSelectColor(hex),
                                ),
                            ],
                          ),
                        ),
                      const SizedBox(height: AppSpacing.md),
                      _sectionLabel(context, 'Standard colors'),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: [
                          for (final color in _standardColors)
                            _colorSwatch(
                              context,
                              _hexForColor(color),
                              size: 32,
                              selected: _hexForColor(color) == draftHex,
                              onTap: () => onSelectColor(_hexForColor(color)),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _sectionLabel(context, 'Color palette'),
                      const SizedBox(height: AppSpacing.xs),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          const spacing = AppSpacing.xs;
                          const minimumTarget = 44.0;
                          final columns =
                              ((constraints.maxWidth + spacing) /
                                      (minimumTarget + spacing))
                                  .floor()
                                  .clamp(1, 6)
                                  .toInt();
                          return GridView.count(
                            key: const ValueKey('designer-color-palette'),
                            crossAxisCount: columns,
                            childAspectRatio: 1,
                            mainAxisSpacing: spacing,
                            crossAxisSpacing: spacing,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            children: [
                              for (final color in _spectrumColors)
                                Center(
                                  child: _colorSwatch(
                                    context,
                                    _hexForColor(color),
                                    size: 34,
                                    selected: _hexForColor(color) == draftHex,
                                    onTap: () =>
                                        onSelectColor(_hexForColor(color)),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        key: const ValueKey('designer-color-hex'),
                        controller: hexController,
                        autocorrect: false,
                        enableSuggestions: false,
                        textCapitalization: TextCapitalization.characters,
                        keyboardType: TextInputType.visiblePassword,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[#0-9a-fA-F]'),
                          ),
                          LengthLimitingTextInputFormatter(7),
                        ],
                        decoration: InputDecoration(
                          labelText: context.l10n.text('Color code (HEX)'),
                          prefixIcon: Padding(
                            padding: const EdgeInsets.all(AppSpacing.sm),
                            child: Container(
                              decoration: BoxDecoration(
                                color: _colorFromHex(draftHex),
                                shape: BoxShape.circle,
                                border: Border.all(color: context.themeBorder),
                              ),
                            ),
                          ),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 48,
                            minHeight: 48,
                          ),
                          errorText: hexError == null
                              ? null
                              : context.l10n.text(hexError!),
                        ),
                        onChanged: onHexChanged,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Wrap(
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          TextButton.icon(
                            key: const ValueKey('designer-color-more'),
                            onPressed: onMoreColors,
                            icon: const Icon(Icons.tune, size: 18),
                            label: Text(context.l10n.text('More colors')),
                          ),
                          TextButton.icon(
                            key: const ValueKey('designer-color-eyedropper'),
                            onPressed: onPickFromCanvas,
                            icon: const Icon(Icons.colorize, size: 18),
                            label: Text(context.l10n.text('Pick from design')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              _buildActions(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.sm,
      AppSpacing.xs,
      AppSpacing.xs,
    ),
    child: Row(
      children: [
        Icon(Icons.palette_outlined, color: context.themePrimary, size: 20),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            context.l10n.text('Text color'),
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          tooltip: context.l10n.text('Cancel'),
          visualDensity: VisualDensity.compact,
          onPressed: onCancel,
          icon: const Icon(Icons.close, size: 20),
        ),
      ],
    ),
  );

  Widget _automaticChoice(BuildContext context) {
    final detail = automaticUsesFallback
        ? 'No recent colors yet — keeps current color'
        : 'Uses most recent color';
    final selected = draftHex == automaticHex;
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${context.l10n.text('Automatic')}. '
          '${context.l10n.text(detail)}. $automaticHex',
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.input),
        child: InkWell(
          key: const ValueKey('designer-color-automatic'),
          borderRadius: BorderRadius.circular(AppRadius.input),
          onTap: onAutomatic,
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              border: Border.all(
                color: selected ? context.themePrimary : context.themeBorder,
                width: selected ? 2 : 1,
              ),
              borderRadius: BorderRadius.circular(AppRadius.input),
            ),
            child: Row(
              children: [
                IgnorePointer(
                  child: ExcludeSemantics(
                    child: _colorSwatch(
                      context,
                      automaticHex,
                      size: 34,
                      selected: selected,
                      onTap: onAutomatic,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.text('Automatic'),
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      Text(
                        '${context.l10n.text(detail)} · $automaticHex',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: context.themeMutedText,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.history, color: context.themeMutedText, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildActions(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.xs,
      AppSpacing.md,
      AppSpacing.md,
    ),
    child: Row(
      children: [
        Expanded(
          child: OutlinedButton(
            key: const ValueKey('designer-color-cancel'),
            onPressed: onCancel,
            child: Text(context.l10n.text('Cancel')),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: FilledButton(
            key: const ValueKey('designer-color-apply'),
            onPressed: canApply ? onApply : null,
            child: Text(context.l10n.text('Apply')),
          ),
        ),
      ],
    ),
  );

  Widget _sectionLabel(BuildContext context, String value) => Text(
    context.l10n.text(value),
    style: Theme.of(
      context,
    ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
  );

  Widget _colorSwatch(
    BuildContext context,
    String hex, {
    required double size,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final color = _colorFromHex(hex);
    return Semantics(
      button: true,
      selected: selected,
      label: '${context.l10n.text('Select color')} $hex',
      child: Tooltip(
        message: hex,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          focusColor: context.themePrimary.withValues(alpha: .16),
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: Container(
                width: size,
                height: size,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? context.themePrimary
                        : context.themeBorder,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: color.computeLuminance() > .78
                          ? Colors.black26
                          : Colors.transparent,
                    ),
                  ),
                  child: selected
                      ? Icon(
                          Icons.check,
                          size: size * .45,
                          color: color.computeLuminance() > .52
                              ? Colors.black87
                              : Colors.white,
                        )
                      : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
