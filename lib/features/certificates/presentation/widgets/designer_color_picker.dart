part of '../screens/certificate_designer_screen.dart';

const _colorPickerMaximumWidth = 340.0;
const _colorPickerMaximumHeight = 480.0;
const _colorSwatchHitTarget = 28.0;

Size _designerColorPickerSize(Size viewport) => Size(
  math.min(
    _colorPickerMaximumWidth,
    math.max(1.0, viewport.width - AppSpacing.sm * 2),
  ),
  math.min(
    _colorPickerMaximumHeight,
    math.max(1.0, viewport.height - AppSpacing.sm * 2),
  ),
);

class DesignerColorPickerPanel extends StatelessWidget {
  const DesignerColorPickerPanel({
    super.key,
    required this.title,
    required this.draftHex,
    required this.recentColors,
    required this.recentColorsCleared,
    required this.hexController,
    required this.hexError,
    required this.canApply,
    required this.canClear,
    this.isTransparent = false,
    this.viewportSize,
    this.onSelectTransparent,
    required this.onSelectColor,
    required this.onHexChanged,
    required this.onClearRecent,
    required this.onMoreColors,
    required this.onPickFromCanvas,
    required this.onApply,
    required this.onCancel,
    required this.onClearColor,
  });

  final String title;
  final String draftHex;
  final List<String> recentColors;
  final bool recentColorsCleared;
  final TextEditingController hexController;
  final String? hexError;
  final bool canApply;
  final bool canClear;
  final bool isTransparent;
  final Size? viewportSize;
  final VoidCallback? onSelectTransparent;
  final ValueChanged<String> onSelectColor;
  final ValueChanged<String> onHexChanged;
  final VoidCallback onClearRecent;
  final VoidCallback onMoreColors;
  final VoidCallback onPickFromCanvas;
  final VoidCallback onApply;
  final VoidCallback onCancel;
  final VoidCallback onClearColor;

  static const _standardColors = <Color>[
    Color(0xFF000000),
    Color(0xFFFFFFFF),
    Color(0xFF5B6573),
    Color(0xFFBFC6CE),
    Color(0xFF5B1D1D),
    Color(0xFFB71C1C),
    Color(0xFFE53935),
    Color(0xFFEF6C00),
    Color(0xFFF97316),
    Color(0xFFF6C445),
    Color(0xFFEAB308),
    Color(0xFF84CC16),
    Color(0xFF2E7D32),
    Color(0xFF16A34A),
    Color(0xFF00A884),
    Color(0xFF14B8A6),
    Color(0xFF06B6D4),
    Color(0xFF1565C0),
    Color(0xFF2563EB),
    Color(0xFF4F46E5),
    Color(0xFF6A1B9A),
    Color(0xFF9333EA),
    Color(0xFFC026D3),
    Color(0xFFEC4899),
  ];

  static const _paletteHues = <double>[
    0,
    20,
    40,
    60,
    80,
    100,
    120,
    140,
    160,
    180,
    200,
    220,
    240,
    260,
    280,
    300,
    320,
    340,
  ];
  static const _paletteValues = <double>[.98, .86, .74, .62, .50, .38, .26];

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
                    AppSpacing.xxs,
                    AppSpacing.xxs,
                    AppSpacing.xxs,
                    AppSpacing.xxs,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildColorControls(context),
                      const SizedBox(height: AppSpacing.xxs),
                      _buildRecentColors(context, theme),
                      const SizedBox(height: AppSpacing.xxs),
                      _sectionLabel(context, 'Standard colors'),
                      const SizedBox(height: AppSpacing.xxs),
                      Wrap(
                        key: const ValueKey('designer-color-standard-palette'),
                        spacing: AppSpacing.xxs,
                        runSpacing: AppSpacing.xxs,
                        children: [
                          if (canClear)
                            _transparentSwatch(
                              context,
                              key: const ValueKey(
                                'designer-color-transparent-standard',
                              ),
                            ),
                          for (final color in _standardColors)
                            _colorSwatch(
                              context,
                              _hexForColor(color),
                              size: 28,
                              selected:
                                  !isTransparent &&
                                  _hexForColor(color) == draftHex,
                              onTap: () => onSelectColor(_hexForColor(color)),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      _sectionLabel(context, 'Color palette'),
                      const SizedBox(height: AppSpacing.xxs),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns =
                              ((constraints.maxWidth + AppSpacing.xxs) /
                                      (_colorSwatchHitTarget + AppSpacing.xxs))
                                  .floor()
                                  .clamp(1, 10)
                                  .toInt();
                          return GridView.count(
                            key: const ValueKey('designer-color-palette'),
                            crossAxisCount: columns,
                            childAspectRatio: 1,
                            mainAxisSpacing: AppSpacing.xxs,
                            crossAxisSpacing: AppSpacing.xxs,
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            children: [
                              if (canClear)
                                Center(
                                  child: _transparentSwatch(
                                    context,
                                    key: const ValueKey(
                                      'designer-color-transparent-palette',
                                    ),
                                  ),
                                ),
                              for (final color in _spectrumColors)
                                Center(
                                  child: _colorSwatch(
                                    context,
                                    _hexForColor(color),
                                    size: 28,
                                    selected:
                                        !isTransparent &&
                                        _hexForColor(color) == draftHex,
                                    onTap: () =>
                                        onSelectColor(_hexForColor(color)),
                                  ),
                                ),
                            ],
                          );
                        },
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

  Widget _buildColorControls(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final actionSize = constraints.maxWidth < 240 ? 40.0 : 36.0;

      return Row(
        key: const ValueKey('designer-color-controls'),
        children: [
          Expanded(
            // width: fieldWidth,
            // height: actionSize + 4,
            child: _buildColorCode(context, controlSize: actionSize),
          ),
          const SizedBox(width: AppSpacing.xxs),
          _iconAction(
            context,
            key: const ValueKey('designer-color-more'),
            icon: Icons.tune,
            label: 'More colors',
            controlSize: actionSize,
            onPressed: onMoreColors,
          ),
          const SizedBox(width: AppSpacing.xxs),
          _iconAction(
            context,
            key: const ValueKey('designer-color-eyedropper'),
            icon: Icons.colorize,
            label: 'Pick from design',
            controlSize: actionSize,
            onPressed: onPickFromCanvas,
          ),
        ],
      );
    },
  );

  Widget _buildColorCode(BuildContext context, {required double controlSize}) =>
      Semantics(
        label: context.l10n.text('Color code (HEX)'),
        child: TextField(
          key: const ValueKey('designer-color-hex'),
          controller: hexController,
          autocorrect: false,
          enableSuggestions: false,
          textCapitalization: TextCapitalization.characters,
          keyboardType: TextInputType.visiblePassword,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(fontSize: 12.5),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[#0-9a-fA-F]')),
            LengthLimitingTextInputFormatter(7),
          ],
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xxs,
              vertical: AppSpacing.xxs,
            ),
            hintText: '#RRGGBB',
            prefixIconConstraints: BoxConstraints.tightFor(
              width: 24,
              height: controlSize,
            ),
            prefixIcon: Padding(
              padding: const EdgeInsetsDirectional.only(
                start: AppSpacing.xxs,
                end: AppSpacing.xxs,
              ),
              child: Semantics(
                label: '${context.l10n.text('Select color')} $draftHex',
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: _colorFromHex(draftHex),
                    shape: BoxShape.circle,
                    border: Border.all(color: context.themeBorder),
                  ),
                ),
              ),
            ),
            errorText: hexError == null ? null : context.l10n.text(hexError!),
          ),
          onChanged: onHexChanged,
        ),
      );

  Widget _iconAction(
    BuildContext context, {
    required Key key,
    required IconData icon,
    required String label,
    required double controlSize,
    required VoidCallback onPressed,
  }) => IconButton(
    key: key,
    tooltip: context.l10n.text(label),
    visualDensity: VisualDensity.compact,
    constraints: BoxConstraints.tightFor(
      width: controlSize,
      height: controlSize,
    ),
    padding: EdgeInsets.zero,
    onPressed: onPressed,
    icon: Icon(icon, size: 18),
  );

  Widget _buildRecentColors(BuildContext context, ThemeData theme) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(child: _sectionLabel(context, 'Recent colors')),
          if (recentColors.isNotEmpty)
            IconButton(
              tooltip: context.l10n.text('Clear recent colors'),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 32, height: 32),
              padding: EdgeInsets.zero,
              onPressed: onClearRecent,
              icon: const Icon(Icons.delete_outline, size: 18),
            ),
        ],
      ),
      if (recentColors.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xxs),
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
          padding: const EdgeInsets.only(top: AppSpacing.xxs),
          child: Wrap(
            spacing: AppSpacing.xxs,
            runSpacing: AppSpacing.xxs,
            children: [
              for (final hex in recentColors)
                if (hex == RecentDesignerColorStore.transparentColor)
                  _transparentSwatch(
                    context,
                    key: const ValueKey('designer-color-transparent-recent'),
                  )
                else
                  _colorSwatch(
                    context,
                    hex,
                    size: 28,
                    selected: !isTransparent && hex == draftHex,
                    onTap: () => onSelectColor(hex),
                  ),
            ],
          ),
        ),
    ],
  );

  Widget _buildHeader(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.sm,
      AppSpacing.xxs,
      AppSpacing.xxs,
      AppSpacing.xxs,
    ),
    child: Row(
      children: [
        Icon(Icons.palette_outlined, color: context.themePrimary, size: 18),
        const SizedBox(width: AppSpacing.xxs),
        Expanded(
          child: Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          tooltip: context.l10n.text('Cancel'),
          visualDensity: VisualDensity.compact,
          constraints: const BoxConstraints.tightFor(width: 36, height: 36),
          padding: EdgeInsets.zero,
          onPressed: onCancel,
          icon: const Icon(Icons.close, size: 18),
        ),
      ],
    ),
  );

  Widget _buildActions(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.sm,
      AppSpacing.xxs,
      AppSpacing.sm,
      AppSpacing.xs,
    ),
    child: Row(
      children: [
        Expanded(
          child: OutlinedButton(
            key: const ValueKey('designer-color-cancel'),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 38),
              visualDensity: VisualDensity.compact,
            ),
            onPressed: onCancel,
            child: Text(context.l10n.text('Cancel')),
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: FilledButton(
            key: const ValueKey('designer-color-apply'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 38),
              visualDensity: VisualDensity.compact,
            ),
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
    ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
  );

  Widget _transparentSwatch(BuildContext context, {required Key key}) =>
      Semantics(
        button: true,
        selected: isTransparent,
        label: context.l10n.text('Transparent'),
        child: Tooltip(
          message: context.l10n.text('Transparent'),
          child: InkWell(
            key: key,
            onTap: onSelectTransparent ?? onClearColor,
            customBorder: const CircleBorder(),
            child: SizedBox.square(
              dimension: _colorSwatchHitTarget,
              child: Center(
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isTransparent
                          ? context.themePrimary
                          : context.themeBorder,
                      width: isTransparent ? 2 : 1,
                    ),
                    color: context.themeSurface,
                  ),
                  child: Icon(
                    Icons.format_color_reset_outlined,
                    size: 16,
                    color: context.themeMutedText,
                  ),
                ),
              ),
            ),
          ),
        ),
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
            dimension: _colorSwatchHitTarget,
            child: Center(
              child: Container(
                width: size,
                height: size,
                padding: const EdgeInsets.all(AppSpacing.xxs / 2),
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
