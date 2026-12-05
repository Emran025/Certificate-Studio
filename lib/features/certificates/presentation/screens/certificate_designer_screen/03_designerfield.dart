part of '../certificate_designer_screen.dart';

class _DesignerField {
  const _DesignerField({
    required this.id,
    required this.className,
    required this.source,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    required this.fontSize,
    required this.color,
    this.textBackgroundColor,
    this.cardBackgroundColor,
    this.text = '',
    this.alignment = 'left',
    this.verticalAlignment = 'center',
    this.direction = 'ltr',
    this.fontFamily = 'Cairo',
    this.fontId,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strikethrough = false,
    this.textCase = 'none',
    this.qr = false,
    this.layerOrder = 0,
    this.designerVisible = true,
  });
  final String id;
  final String className;
  final String source;
  final double x;
  final double y;
  final double width;
  final double height;
  final double fontSize;
  final String color;
  final String? textBackgroundColor;
  final String? cardBackgroundColor;
  final String text;
  final String alignment;
  final String verticalAlignment;
  final String direction;
  final String fontFamily;
  final String? fontId;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool strikethrough;
  final String textCase;
  final bool qr;
  final int layerOrder;
  final bool designerVisible;
  Alignment get textAlignment => switch (alignment) {
    'center' => Alignment.center,
    'right' => Alignment.centerRight,
    _ => Alignment.centerLeft,
  };
  TextDirection get textDirection =>
      direction == 'rtl' ? TextDirection.rtl : TextDirection.ltr;

  factory _DesignerField.fromRow(Map<String, Object?> row) {
    final position = _decode(row['position_json']);
    final style = _decode(row['style_json']);
    return _DesignerField(
      id: row['id']! as String,
      className: canonicalFieldClassId(row['class_name']! as String),
      source: (row['source'] as String?) ?? '',
      text: (style['text'] as String?) ?? '',
      x: _number(position['x'], 100),
      y: _number(position['y'], 100),
      width: _number(position['width'], 420),
      height: _number(position['height'], 64),
      fontSize: _number(style['font_size'], 28),
      color: (style['color'] as String?) ?? '#20332B',
      textBackgroundColor: style['text_background_color'] as String?,
      cardBackgroundColor: style['card_background_color'] as String?,
      alignment: (style['alignment'] as String?) ?? 'left',
      verticalAlignment: (style['vertical_alignment'] as String?) ?? 'center',
      direction: (style['direction'] as String?) ?? 'ltr',
      fontFamily: (style['font_family'] as String?) ?? 'Cairo',
      fontId: row['font_id'] as String?,
      bold: style['bold'] == true || style['font_weight'] == 'bold',
      italic: style['italic'] == true,
      underline: style['underline'] == true,
      strikethrough: style['strikethrough'] == true,
      textCase: (style['text_case'] as String?) ?? 'none',
      qr: style['kind'] == 'qr',
      layerOrder: style['layer_order'] is num
          ? (style['layer_order'] as num).toInt()
          : 0,
      designerVisible: style['designer_visible'] != false,
    );
  }
  Map<String, Object?> toRow(String projectId, String now) => {
    'id': id,
    'project_id': projectId,
    'font_id': fontId,
    'class_name': canonicalFieldClassId(className),
    'source': source,
    'position_json': jsonEncode({
      'x': x,
      'y': y,
      'width': width,
      'height': height,
    }),
    'style_json': jsonEncode({
      'kind': qr ? 'qr' : (text.isNotEmpty ? 'static' : 'text'),
      'text': text,
      'font_size': fontSize,
      'color': color,
      'text_background_color': textBackgroundColor,
      'card_background_color': cardBackgroundColor,
      'alignment': alignment,
      'vertical_alignment': verticalAlignment,
      'direction': direction,
      'font_family': fontFamily,
      'font_weight': bold ? 'bold' : 'normal',
      'bold': bold,
      'italic': italic,
      'underline': underline,
      'strikethrough': strikethrough,
      'text_case': textCase,
      'layer_order': layerOrder,
      'designer_visible': designerVisible,
    }),
    'created_at': now,
    'updated_at': now,
  };
  _DesignerField copyWith({
    String? className,
    String? source,
    String? text,
    double? x,
    double? y,
    double? width,
    double? height,
    double? fontSize,
    String? color,
    Object? textBackgroundColor = _unset,
    Object? cardBackgroundColor = _unset,
    String? alignment,
    String? verticalAlignment,
    String? direction,
    String? fontFamily,
    Object? fontId = _unset,
    bool? bold,
    bool? italic,
    bool? underline,
    bool? strikethrough,
    String? textCase,
    bool? qr,
    int? layerOrder,
    bool? designerVisible,
  }) => _DesignerField(
    id: id,
    className: className ?? this.className,
    source: source ?? this.source,
    text: text ?? this.text,
    x: x ?? this.x,
    y: y ?? this.y,
    width: width ?? this.width,
    height: height ?? this.height,
    fontSize: fontSize ?? this.fontSize,
    color: color ?? this.color,
    textBackgroundColor: identical(textBackgroundColor, _unset)
        ? this.textBackgroundColor
        : textBackgroundColor as String?,
    cardBackgroundColor: identical(cardBackgroundColor, _unset)
        ? this.cardBackgroundColor
        : cardBackgroundColor as String?,
    alignment: alignment ?? this.alignment,
    verticalAlignment: verticalAlignment ?? this.verticalAlignment,
    direction: direction ?? this.direction,
    fontFamily: fontFamily ?? this.fontFamily,
    fontId: identical(fontId, _unset) ? this.fontId : fontId as String?,
    bold: bold ?? this.bold,
    italic: italic ?? this.italic,
    underline: underline ?? this.underline,
    strikethrough: strikethrough ?? this.strikethrough,
    textCase: textCase ?? this.textCase,
    qr: qr ?? this.qr,
    layerOrder: layerOrder ?? this.layerOrder,
    designerVisible: designerVisible ?? this.designerVisible,
  );
  static Map<String, Object?> _decode(Object? raw) {
    if (raw is! String) return {};
    final value = jsonDecode(raw);
    return value is Map ? Map<String, Object?>.from(value) : {};
  }

  static const Object _unset = Object();

  static double _number(Object? value, double fallback) =>
      value is num ? value.toDouble() : double.tryParse('$value') ?? fallback;
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
