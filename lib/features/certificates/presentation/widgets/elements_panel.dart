part of '../screens/certificate_designer_screen.dart';

class _ElementsPanel extends StatelessWidget {
  const _ElementsPanel({
    required this.columns,
    required this.fields,
    required this.selectedId,
    required this.onAdd,
    required this.onAddStaticText,
    required this.onAddQr,
    required this.onSelect,
    required this.onToggleVisible,
    required this.onMoveLayer,
    required this.onDelete,
    required this.hidden,
    required this.drawerMode,
    required this.onDismiss,
  });

  static const _layerActionConstraints = BoxConstraints.tightFor(
    width: AppSpacing.lg + AppSpacing.xxs,
    height: AppSpacing.lg + AppSpacing.xs,
  );

  final List<String> columns;
  final List<_DesignerField> fields;
  final String? selectedId;
  final VoidCallback onAdd;
  final VoidCallback onAddStaticText;
  final VoidCallback onAddQr;
  final ValueChanged<String> onSelect;
  final ValueChanged<String> onToggleVisible;
  final void Function(String, int) onMoveLayer;
  final ValueChanged<String> onDelete;
  final bool hidden;
  final bool drawerMode;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    if (hidden) return const SizedBox.shrink();
    return _buildContent(context);
  }

  Widget _buildContent(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(
      color: context.themeSurface,
      border: Border(right: BorderSide(color: context.themeBorder)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.l10n.text('Elements'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              key: const ValueKey('designer-elements-panel-toggle'),
              tooltip: context.l10n.text(
                drawerMode ? 'Close elements drawer' : 'Hide elements panel',
              ),
              visualDensity: VisualDensity.compact,
              onPressed: onDismiss,
              icon: drawerMode
                  ? const Icon(Icons.close)
                  : Transform.flip(
                      flipX: Directionality.of(context) == TextDirection.rtl,
                      child: const Icon(CupertinoIcons.sidebar_left),
                    ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: columns.isEmpty ? null : onAdd,
            icon: const Icon(Icons.add),
            label: Text(context.l10n.text('Data field')),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: onAddStaticText,
            icon: const Icon(Icons.title),
            label: Text(context.l10n.text('Static text')),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: onAddQr,
            icon: const Icon(Icons.qr_code_2),
            label: Text(context.l10n.text('QR code')),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          context.l10n.text('Layers'),
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: AppSpacing.xs),
        if (fields.isEmpty)
          Text(
            context.l10n.text(
              'Add a field from imported data to start designing.',
            ),
          ),
        Expanded(
          child: ListView(
            children: [
              for (final field in fields.reversed)
                Material(
                  color: Colors.transparent,
                  child: ListTile(
                    selected: field.id == selectedId,
                    selectedColor: context.themePrimary,
                    selectedTileColor: context.themeSelection,
                    dense: true,
                    visualDensity: VisualDensity.compact,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xs,
                    ),
                    minLeadingWidth: AppSpacing.lg,
                    horizontalTitleGap: AppSpacing.xxs,
                    minVerticalPadding: AppSpacing.xxs,
                    leading: IconButton(
                      tooltip: context.l10n.text(
                        field.designerVisible
                            ? 'Hide in designer'
                            : 'Show in designer',
                      ),
                      padding: EdgeInsets.zero,
                      constraints: _layerActionConstraints,
                      visualDensity: VisualDensity.compact,
                      onPressed: () => onToggleVisible(field.id),
                      icon: Icon(
                        field.designerVisible
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: AppSpacing.md,
                      ),
                    ),
                    title: Text(
                      field.qr
                          ? context.l10n.text('Verification QR')
                          : field.text.isNotEmpty
                          ? field.text
                          : field.source,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    subtitle: Text(
                      '${field.width.round()} × ${field.height.round()}',
                      maxLines: 1,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: context.l10n.text('Move forward'),
                          padding: EdgeInsets.zero,
                          constraints: _layerActionConstraints,
                          visualDensity: VisualDensity.compact,
                          onPressed: field.layerOrder < fields.length - 1
                              ? () => onMoveLayer(field.id, 1)
                              : null,
                          icon: const Icon(Icons.keyboard_arrow_up),
                        ),
                        IconButton(
                          tooltip: context.l10n.text('Move backward'),
                          padding: EdgeInsets.zero,
                          constraints: _layerActionConstraints,
                          visualDensity: VisualDensity.compact,
                          onPressed: field.layerOrder > 0
                              ? () => onMoveLayer(field.id, -1)
                              : null,
                          icon: const Icon(Icons.keyboard_arrow_down),
                        ),
                        IconButton(
                          tooltip: context.l10n.text('Delete field'),
                          padding: EdgeInsets.zero,
                          constraints: _layerActionConstraints,
                          visualDensity: VisualDensity.compact,
                          onPressed: () => onDelete(field.id),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                    onTap: () => onSelect(field.id),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
