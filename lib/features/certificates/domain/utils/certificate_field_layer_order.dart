import 'dart:convert';

/// Returns certificate fields ordered from back to front.
///
/// Fields with a saved `layer_order` keep that explicit order. Legacy fields
/// without one are appended in a stable `created_at`, then `id` order, matching
/// the designer's one-time normalization when an older project is opened.
List<Map<String, Object?>> sortCertificateFieldsByLayerOrder(
  List<Map<String, Object?>> fields,
) {
  final entries = <_CertificateLayerEntry>[];
  for (var index = 0; index < fields.length; index++) {
    final field = fields[index];
    final style = _decodeStyle(field['style_json']);
    final rawOrder = style['layer_order'];
    entries.add(
      _CertificateLayerEntry(
        field: field,
        style: style,
        index: index,
        layerOrder: rawOrder is num ? rawOrder.toInt() : null,
      ),
    );
  }

  final explicit = entries.where((entry) => entry.layerOrder != null).toList()
    ..sort(_compareLayerEntries);
  final legacy = entries.where((entry) => entry.layerOrder == null).toList()
    ..sort(_compareStableFields);

  final highestExplicitOrder = explicit.isEmpty
      ? -1
      : explicit
            .map((entry) => entry.layerOrder!)
            .reduce((left, right) => left > right ? left : right);
  final normalized = <_CertificateLayerEntry>[
    ...explicit,
    for (var index = 0; index < legacy.length; index++)
      legacy[index].withLayerOrder(highestExplicitOrder + index + 1),
  ]..sort(_compareLayerEntries);

  return [
    for (final entry in normalized)
      <String, Object?>{
        ...entry.field,
        'style_json': jsonEncode({
          ...entry.style,
          'layer_order': entry.layerOrder,
        }),
      },
  ];
}

int _compareLayerEntries(
  _CertificateLayerEntry left,
  _CertificateLayerEntry right,
) {
  final byLayer = left.layerOrder!.compareTo(right.layerOrder!);
  return byLayer != 0 ? byLayer : _compareStableFields(left, right);
}

int _compareStableFields(
  _CertificateLayerEntry left,
  _CertificateLayerEntry right,
) {
  final byCreatedAt = (left.field['created_at']?.toString() ?? '').compareTo(
    right.field['created_at']?.toString() ?? '',
  );
  if (byCreatedAt != 0) return byCreatedAt;

  final byId = (left.field['id']?.toString() ?? '').compareTo(
    right.field['id']?.toString() ?? '',
  );
  return byId != 0 ? byId : left.index.compareTo(right.index);
}

Map<String, Object?> _decodeStyle(Object? raw) {
  if (raw is Map) return Map<String, Object?>.from(raw);
  if (raw is! String || raw.isEmpty) return <String, Object?>{};
  try {
    final decoded = jsonDecode(raw);
    return decoded is Map
        ? Map<String, Object?>.from(decoded)
        : <String, Object?>{};
  } on FormatException {
    return <String, Object?>{};
  }
}

class _CertificateLayerEntry {
  const _CertificateLayerEntry({
    required this.field,
    required this.style,
    required this.index,
    required this.layerOrder,
  });

  final Map<String, Object?> field;
  final Map<String, Object?> style;
  final int index;
  final int? layerOrder;

  _CertificateLayerEntry withLayerOrder(int value) =>
      _CertificateLayerEntry(
        field: field,
        style: style,
        index: index,
        layerOrder: value,
      );
}
